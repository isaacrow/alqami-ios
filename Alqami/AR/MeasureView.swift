import ARKit
import Combine
import Observation
import RealityKit
import Spatial
import SwiftUI
import UIKit

/// Measure (like Apple's Measure app, for the museum): tap one end of something real, a case, a manuscript, a jar
/// behind glass, then the other; the distance stays drawn in the room in centimetres. LiDAR iPhones measure the real
/// surface; others measure on the planes the camera finds. Compare with the size in the object's record.
struct MeasureView: View {
    var recordSize: String? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = MeasureModel()

    var body: some View {
        ZStack {
            MeasureContainer(model: model)
                .arSurface()
                .onTapGesture { model.tap() }
            // The crosshair: where the next point goes.
            Image(systemName: "plus")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.white)
                .shadow(radius: 3)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("قِس", "Measure")).font(.headline)
                    Text(model.pending
                         ? settings.t("الآن ضع الصليب على الطرف الآخر واضغط.", "Now put the cross on the other end and tap.")
                         : settings.t("ضع الصليب على طرف القطعة واضغط.", "Put the cross on one end and tap."))
                        .font(.caption)
                    if let recordSize {
                        Text(settings.t("في سجل المتحف: \(recordSize)", "In the museum's record: \(recordSize)"))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                if let last = model.last {
                    Text(Self.format(last, arabic: settings.language == .ar))
                        .font(.system(size: 44, weight: .bold).monospacedDigit())
                        .glassPanel()
                }
                HStack(spacing: Theme.Spacing.m) {
                    if model.count > 0 {
                        GlassIconButton(systemImage: "arrow.uturn.backward", label: settings.t("تراجع", "Undo")) { model.undo() }
                        GlassIconButton(systemImage: "trash", label: settings.t("امسح الكل", "Clear all")) { model.clear() }
                    }
                }
            }
            .padding(Theme.Spacing.l)
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    static func format(_ meters: Float, arabic: Bool) -> String {
        let cm = meters * 100
        return cm >= 100 ? String(format: arabic ? "%.2f م" : "%.2f m", meters) : String(format: arabic ? "%.1f سم" : "%.1f cm", cm)
    }
}

@Observable
final class MeasureModel {
    private(set) var pending = false
    private(set) var last: Float?
    private(set) var count = 0

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var start: SIMD3<Float>?
    @ObservationIgnored private var startDot: Entity?
    @ObservationIgnored private var lines: [AnchorEntity] = []
    @ObservationIgnored private var language: AppLanguage = .ar

    func start(in view: ARView, language: AppLanguage) {
        self.view = view
        self.language = language
        let config = RealityToolkit.worldTracking(for: view)
        config.planeDetection = [.horizontal, .vertical]
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) { config.sceneReconstruction = .mesh }
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
    }

    func stop() { view?.session.pause() }

    /// Where the crosshair meets the real world: the LiDAR mesh or a found plane, else an estimated plane.
    private func point() -> SIMD3<Float>? {
        guard let view else { return nil }
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        let hit = view.raycast(from: center, allowing: .existingPlaneGeometry, alignment: .any).first
            ?? view.raycast(from: center, allowing: .estimatedPlane, alignment: .any).first
        guard let hit else { return nil }
        return SIMD3(hit.worldTransform.columns.3.x, hit.worldTransform.columns.3.y, hit.worldTransform.columns.3.z)
    }

    func tap() {
        guard let view, let here = point() else { return }
        if let start {
            // The second end: draw the line and its length.
            // Spatial's Point3D: double-precision geometry for the length.
            let distance = Float(Point3D(x: Double(start.x), y: Double(start.y), z: Double(start.z))
                .distance(to: Point3D(x: Double(here.x), y: Double(here.y), z: Double(here.z))))
            let anchor = AnchorEntity(world: .zero)
            anchor.addChild(Self.dot(at: start))
            anchor.addChild(Self.dot(at: here))
            let line = ModelEntity(mesh: .generateBox(width: 0.0025, height: 0.0025, depth: distance), materials: [UnlitMaterial(color: .white)])
            line.position = (start + here) / 2
            line.look(at: here, from: line.position, relativeTo: nil)
            anchor.addChild(line)
            let label = RealityToolkit.label(MeasureView.format(distance, arabic: language == .ar))
            label.position = (start + here) / 2 + SIMD3(0, 0.03, 0)
            label.look(at: view.cameraTransform.translation, from: label.position, relativeTo: nil)
            label.orientation *= simd_quatf(angle: .pi, axis: [0, 1, 0])
            anchor.addChild(label)
            view.scene.addAnchor(anchor)
            lines.append(anchor)
            startDot?.removeFromParent()
            startDot = nil
            self.start = nil
            pending = false
            last = distance
            count = lines.count
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            AccessibilityPrefs.describe(ar: "الطول \(MeasureView.format(distance, arabic: true))", en: "Length \(MeasureView.format(distance, arabic: false))")
        } else {
            start = here
            let anchor = AnchorEntity(world: .zero)
            anchor.addChild(Self.dot(at: here))
            view.scene.addAnchor(anchor)
            startDot = anchor
            pending = true
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    func undo() {
        lines.popLast()?.removeFromParent()
        count = lines.count
        last = nil
    }

    func clear() {
        lines.forEach { $0.removeFromParent() }
        lines = []
        startDot?.removeFromParent()
        startDot = nil
        start = nil
        pending = false
        last = nil
        count = 0
    }

    private static func dot(at position: SIMD3<Float>) -> Entity {
        let dot = ModelEntity(mesh: .generateSphere(radius: 0.005), materials: [UnlitMaterial(color: .white)])
        dot.position = position
        return dot
    }
}

private struct MeasureContainer: UIViewRepresentable {
    let model: MeasureModel
    @Environment(AppSettings.self) private var settings

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        model.start(in: view, language: settings.language)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
