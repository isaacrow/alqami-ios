@preconcurrency import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Teaches the Museum Lens to recognise one real object (a curator's tool): ARKit records the object's 3D feature
/// points inside a box and saves them as an `.arobject`. From then on the Lens finds that object from any side and
/// anchors its card to it.
struct TeachObjectView: View {
    let artifact: Artifact
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ScanLibrary.self) private var library
    @State private var model = TeachObjectModel()

    var body: some View {
        ZStack {
            TeachContainer(model: model)
                .ignoresSafeArea()
                .onTapGesture(coordinateSpace: .local) { point in model.placeBox(at: point) }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(artifact.title.text(settings.language)).font(.headline)
                    Text(instruction).font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                if model.step != .placing {
                    HStack {
                        Text(settings.t("العرض", "Width"))
                        Slider(value: $model.width, in: 0.05...1.5)
                        Text("\(Int(model.width * 100)) cm").monospacedDigit()
                    }
                    HStack {
                        Text(settings.t("الارتفاع", "Height"))
                        Slider(value: $model.height, in: 0.05...2)
                        Text("\(Int(model.height * 100)) cm").monospacedDigit()
                    }
                    HStack {
                        Text(settings.t("نقاط مرصودة: \(model.points)", "Points seen: \(model.points)")).font(.caption)
                        Spacer()
                        Button(settings.t("حفظ", "Save")) {
                            Task {
                                if await model.save(as: artifact.id) {
                                    library.refreshTaught()
                                    dismiss()
                                }
                            }
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(model.points < 200 || model.step == .saving)
                    }
                }
                if let error = model.error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
            .glassPanel()
            .padding(Theme.Spacing.l)
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private var instruction: String {
        switch model.step {
        case .placing: settings.t("ضع القطعة على طاولة واضغط عليها لوضع الصندوق.", "Put the object on a table and tap it to drop the box.")
        case .scanning: settings.t("اضبط الصندوق، ثم تجوّل حول القطعة ببطء من كل الجهات.", "Fit the box, then walk slowly around the object from every side.")
        case .saving: settings.t("حفظ…", "Saving…")
        }
    }
}

@Observable
final class TeachObjectModel {
    enum Step: Equatable { case placing, scanning, saving }

    private(set) var step: Step = .placing
    var width: Float = 0.3 { didSet { resizeBox() } }
    var height: Float = 0.3 { didSet { resizeBox() } }
    /// Feature points ARKit sees inside the box right now; more means a better reference.
    private(set) var points = 0
    private(set) var error: String?

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private let box = ModelEntity()
    @ObservationIgnored private var update: (any Cancellable)?
    @ObservationIgnored private var lastCount = Date.distantPast

    func start(in view: ARView) {
        self.view = view
        guard ARObjectScanningConfiguration.isSupported else {
            error = "This device can't scan objects."
            return
        }
        let config = ARObjectScanningConfiguration()
        config.planeDetection = [.horizontal]
        view.session.run(config)
        view.debugOptions.insert(.showFeaturePoints)
        update = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.countPoints() }
    }

    func stop() {
        update?.cancel()
        view?.session.pause()
    }

    func placeBox(at point: CGPoint) {
        guard let view, step == .placing,
              let hit = view.raycast(from: point, allowing: .existingPlaneGeometry, alignment: .horizontal).first
                ?? view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        let anchor = AnchorEntity(world: hit.worldTransform)
        anchor.addChild(box)
        view.scene.addAnchor(anchor)
        self.anchor = anchor
        resizeBox()
        step = .scanning
    }

    private func resizeBox() {
        let material = UnlitMaterial(color: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 0.22))
        box.model = ModelComponent(mesh: .generateBox(width: width, height: height, depth: width), materials: [material])
        box.position = [0, height / 2, 0]
    }

    private func countPoints() {
        guard step == .scanning, Date.now.timeIntervalSince(lastCount) > 0.5,
              let anchor, let cloud = view?.session.currentFrame?.rawFeaturePoints else { return }
        lastCount = .now
        let inverse = anchor.transformMatrix(relativeTo: nil).inverse
        let half = SIMD3(width / 2, height, width / 2)
        let inside = cloud.points.filter { point in
            let local = inverse * SIMD4(point, 1)
            return abs(local.x) <= half.x && local.y >= 0 && local.y <= half.y && abs(local.z) <= half.z
        }.count
        points = max(points, inside)
    }

    /// Records the object and saves it where the Lens looks for taught objects.
    func save(as artifactID: String) async -> Bool {
        guard let view, let anchor else { return false }
        step = .saving
        do {
            let object = try await view.session.createReferenceObject(
                transform: anchor.transformMatrix(relativeTo: nil),
                center: SIMD3(0, height / 2, 0),
                extent: SIMD3(width, height, width))
            let url = ScanLibrary.referenceObjectURL(for: artifactID)
            try? FileManager.default.removeItem(at: url)
            try object.export(to: url, previewImage: nil)
            stop()
            return true
        } catch {
            self.error = error.localizedDescription
            step = .scanning
            return false
        }
    }
}

private struct TeachContainer: UIViewRepresentable {
    let model: TeachObjectModel

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
    }
}
