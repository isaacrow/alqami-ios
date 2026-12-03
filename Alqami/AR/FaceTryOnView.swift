import ARKit
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Try it on: the front camera finds your face (ARKit face tracking, TrueDepth), and a piece of the collection rests
/// on your head, hangs at your chin or floats beside you as you turn. Take a selfie with it.
struct FaceTryOnView: View {
    enum Spot: String, CaseIterable, Identifiable {
        case crown, chin, beside
        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @State private var model = FaceTryOnModel()
    @State private var spot: Spot = .crown
    @State private var chosen: Artifact?

    private var pieces: [Artifact] { Array(artifacts.artifacts.filter { artifacts.hasModel($0) }.prefix(40)) }

    var body: some View {
        ZStack {
            if FaceTryOnModel.supported {
                FaceContainer(model: model).ignoresSafeArea()
            } else {
                Text(settings.t("يحتاج كاميرا TrueDepth الأمامية (iPhone X أو أحدث).", "Needs the TrueDepth front camera (iPhone X or later)."))
                    .padding().glassPanel()
            }
        }
        .overlay(alignment: .top) {
            VStack(spacing: Theme.Spacing.s) {
                HStack(alignment: .top) {
                    Text(settings.t("جرّبها عليك", "Try it on")).font(.headline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassPanel()
                    GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
                }
                Picker(settings.t("أين", "Where"), selection: $spot) {
                    Text(settings.t("على الرأس", "On your head")).tag(Spot.crown)
                    Text(settings.t("عند الذقن", "At your chin")).tag(Spot.chin)
                    Text(settings.t("بجانبك", "Beside you")).tag(Spot.beside)
                }
                .pickerStyle(.segmented)
                .glassPanel()
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Theme.Spacing.s) {
                        ForEach(pieces) { artifact in
                            Button {
                                chosen = artifact
                            } label: {
                                Text(artifact.title.text(settings.language))
                                    .font(.caption).lineLimit(1)
                                    .padding(.horizontal, 12).padding(.vertical, 8)
                                    .background(chosen?.id == artifact.id ? Color.white : Color.black.opacity(0.5), in: Capsule())
                                    .foregroundStyle(chosen?.id == artifact.id ? Color.black : Color.white)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.l)
                }
                GlassIconButton(systemImage: "camera.fill", label: settings.t("التقط صورة", "Take a photo")) { model.photo() }
            }
            .padding(.bottom, Theme.Spacing.l)
        }
        .onChange(of: chosen) { load() }
        .onChange(of: spot) { model.place(at: spot) }
        .onAppear { if chosen == nil { chosen = pieces.first } }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private func load() {
        guard let chosen else { return }
        Task {
            guard let url = try? await artifacts.localModel(for: chosen), let entity = try? await Entity(contentsOf: url) else { return }
            model.wear(entity, at: spot)
        }
    }
}

@Observable
final class FaceTryOnModel {
    static var supported: Bool { ARFaceTrackingConfiguration.isSupported }

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private let face = AnchorEntity(.face)
    @ObservationIgnored private var holder: Entity?

    func start(in view: ARView) {
        self.view = view
        guard Self.supported else { return }
        let config = ARFaceTrackingConfiguration()
        config.isLightEstimationEnabled = true
        config.maximumNumberOfTrackedFaces = 1
        view.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        view.scene.addAnchor(face)
    }

    func stop() { view?.session.pause() }

    func wear(_ model: Entity, at spot: FaceTryOnView.Spot) {
        holder?.removeFromParent()
        let holder = RealityToolkit.holder(for: model, sizing: .fit(spot == .beside ? 0.14 : 0.17))
        face.addChild(holder)
        self.holder = holder
        place(at: spot)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// The face anchor's origin is behind the nose: +y up, +z out of the face towards the camera.
    func place(at spot: FaceTryOnView.Spot) {
        guard let holder else { return }
        let target: SIMD3<Float> = switch spot {
        case .crown: [0, 0.11, -0.02]
        case .chin: [0, -0.2, 0.03]
        case .beside: [0.17, 0.02, 0]
        }
        holder.move(to: Transform(translation: target), relativeTo: face, duration: 0.3, timingFunction: .easeOut)
    }

    func photo() {
        view?.snapshot(saveToHDR: false) { image in
            guard let image else { return }
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

private struct FaceContainer: UIViewRepresentable {
    let model: FaceTryOnModel

    func makeUIView(context: Context) -> ARView {
        // A plain AR view of its own: the front camera draws natively, with no fallback picture over it.
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        ARPresence.shared.opened()
        RealityTouch.install(on: view)
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
        uiView.scene.anchors.removeAll()
        RealityTouch.uninstall(from: uiView)
        ARPresence.shared.closed()
    }
}
