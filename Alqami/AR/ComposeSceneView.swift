import ARKit
import Observation
import RealityKit
import SwiftUI
import UIKit

/// "Compose your own scene" (after Tate's Landscapes Reimagined): choose pieces from the collection and set them out
/// in your room the way you like: move them with a finger, turn them with two, pinch to resize, then take a photo of
/// your arrangement. Every piece keeps its name, so the photo still says what's in it.
struct ComposeSceneView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var model = ComposeModel()
    @State private var choosing = false
    @State private var query = ""

    var body: some View {
        ZStack {
            ComposeContainer(model: model).arSurface()
            if model.flash { Color.white.ignoresSafeArea().allowsHitTesting(false) }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("ركّب مشهدك", "Compose your scene")).font(.headline)
                    Text(model.pieces.isEmpty
                         ? settings.t("أضف قطعاً من المجموعة وضعها حيث تشاء.", "Add pieces from the collection and set them where you like.")
                         : settings.t("اسحب لتحريك القطعة، أدر بإصبعين، واقرص لتغيير الحجم.", "Drag to move a piece, twist with two fingers, pinch to resize."))
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: Theme.Spacing.m) {
                Button { choosing = true } label: {
                    Label(settings.t("أضف قطعة", "Add a piece"), systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
                .controlSize(.large)
                if !model.pieces.isEmpty {
                    GlassIconButton(systemImage: "arrow.uturn.backward", label: settings.t("أزل الأخيرة", "Remove the last")) { model.removeLast() }
                    GlassIconButton(systemImage: "camera", label: settings.t("التقط صورة", "Take photo")) { model.photo() }
                }
            }
            .padding(Theme.Spacing.l)
        }
        .sheet(isPresented: $choosing) {
            NavigationStack {
                List(store.search(query, category: nil, favorites: nil).prefix(80)) { artifact in
                    Button {
                        choosing = false
                        Task { await model.add(artifact, store: store) }
                    } label: {
                        VStack(alignment: .leading) {
                            Text(artifact.title.text(settings.language)).lineLimit(2)
                            Text(artifact.period.text(settings.language)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .searchable(text: $query, prompt: settings.t("ابحث في المقتنيات", "Search the collection"))
                .navigationTitle(settings.t("اختر قطعة", "Choose a piece"))
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium, .large])
        }
        .animation(.easeOut(duration: 0.2), value: model.flash)
        .onDisappear { model.stop() }
        .statusBarHidden()
    }
}

@Observable
final class ComposeModel {
    private(set) var pieces: [Entity] = []
    private(set) var flash = false
    @ObservationIgnored private weak var view: ARView?

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        let sun = AnchorEntity(world: .zero)
        sun.addChild(RealityToolkit.makeSun(hour: 15))
        view.scene.addAnchor(sun)
    }

    func stop() { view?.session.pause() }

    /// On the floor in the middle of the screen (or a metre ahead), at real size up to a metre and a half.
    func add(_ artifact: Artifact, store: ArtifactStore) async {
        guard let view, let url = try? await store.localModel(for: artifact), let model = try? await Entity(contentsOf: url) else { return }
        let sizing: RealityToolkit.Sizing = artifact.realSizeMeters.map { .largest(min($0, 1.5)) } ?? .fit(0.4)
        let holder = RealityToolkit.holder(for: model, sizing: sizing)
        holder.generateCollisionShapes(recursive: true)
        RealityToolkit.castShadows(holder)
        RealityToolkit.addContactShadow(to: holder)
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        let anchor: AnchorEntity
        if let hit = view.raycast(from: center, allowing: .estimatedPlane, alignment: .horizontal).first {
            anchor = AnchorEntity(world: hit.worldTransform)
        } else {
            let camera = view.cameraTransform
            let back = camera.matrix.columns.2
            var spot = camera.translation - SIMD3(back.x, 0, back.z) * 1.0
            spot.y -= 1.2
            anchor = AnchorEntity(world: spot)
        }
        // Slightly to the side of the last one, so pieces don't land inside each other.
        holder.position.x = Float(pieces.count % 3 - 1) * 0.15
        anchor.addChild(holder)
        view.scene.addAnchor(anchor)
        view.installGestures([.translation, .rotation, .scale], for: holder)
        pieces.append(anchor)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func removeLast() {
        pieces.popLast()?.removeFromParent()
    }

    func photo() {
        let camera = CameraPicture.shared.image
        view?.snapshot(saveToHDR: false) { shot in
            guard let shot else { return }
            let size = shot.size
            let composed = UIGraphicsImageRenderer(size: size).image { _ in
                if let camera {
                    let scale = max(size.width / camera.size.width, size.height / camera.size.height)
                    let drawn = CGSize(width: camera.size.width * scale, height: camera.size.height * scale)
                    camera.draw(in: CGRect(x: (size.width - drawn.width) / 2, y: (size.height - drawn.height) / 2, width: drawn.width, height: drawn.height))
                }
                shot.draw(in: CGRect(origin: .zero, size: size))
            }
            UIImageWriteToSavedPhotosAlbum(composed, nil, nil, nil)
        }
        flash = true
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            flash = false
        }
    }
}

private struct ComposeContainer: UIViewRepresentable {
    let model: ComposeModel

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
