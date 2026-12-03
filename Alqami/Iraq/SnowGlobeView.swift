import ARKit
import CoreMotion
import Observation
import RealityKit
import SwiftUI
import UIKit

/// A monument in a glass globe on your table: tap a surface to set it down, then shake the iPhone and golden sand
/// swirls around the tiny monument and slowly settles. A souvenir to photograph.
struct SnowGlobeView: View {
    let monument: Monument
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(MonumentStore.self) private var store
    @State private var model = SnowGlobeModel()

    var body: some View {
        GlobeContainer(model: model)
            .arSurface()
            .onTapGesture(coordinateSpace: .local) { point in
                Task { await model.place(at: point, monument: monument, store: store) }
            }
            .overlay(alignment: .top) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(monument.name(settings.language)).font(.headline)
                        Text(model.placed ? settings.t("هزّ الهاتف لترى الرمال الذهبية تدور.", "Shake the phone to swirl the golden sand.")
                                          : settings.t("اضغط على طاولة لتضع الكرة الزجاجية.", "Tap a table to set the glass globe down."))
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassPanel()
                    GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
                }
                .padding(.horizontal, Theme.Spacing.l)
            }
            .overlay(alignment: .bottom) {
                if model.placed {
                    Button(settings.t("هزّها", "Shake it"), systemImage: "sparkles") { model.swirl(strength: 1) }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                        .controlSize(.large)
                        .padding(Theme.Spacing.l)
                }
            }
            .onDisappear { model.stop() }
            .statusBarHidden()
    }
}

@Observable
final class SnowGlobeModel {
    private(set) var placed = false
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var sand: Entity?
    @ObservationIgnored private let motion = CMMotionManager()

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        let sun = AnchorEntity(world: .zero)
        sun.addChild(RealityToolkit.makeSun(hour: 16))
        view.scene.addAnchor(sun)
        // A shake (more than 2 g) swirls the sand.
        guard motion.isAccelerometerAvailable else { return }
        motion.accelerometerUpdateInterval = 1.0 / 30
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let a = data?.acceleration else { return }
            let g = sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
            if g > 2 { self?.swirl(strength: min(1, (g - 2) / 2 + 0.5)) }
        }
    }

    func stop() {
        motion.stopAccelerometerUpdates()
        view?.session.pause()
    }

    func place(at point: CGPoint, monument: Monument, store: MonumentStore) async {
        guard !placed, let view, let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first,
              let url = try? await store.localModel(monument), let model = try? await Entity(contentsOf: url) else { return }
        let anchor = AnchorEntity(world: hit.worldTransform)
        let radius: Float = 0.12

        // The base: dark wood with a gold band.
        var wood = PhysicallyBasedMaterial()
        wood.baseColor = .init(tint: UIColor(red: 0.25, green: 0.15, blue: 0.08, alpha: 1))
        wood.roughness = 0.5
        let base = ModelEntity(mesh: .generateCylinder(height: 0.05, radius: radius * 0.85), materials: [wood])
        base.position.y = 0.025
        anchor.addChild(base)
        var gold = PhysicallyBasedMaterial()
        gold.baseColor = .init(tint: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))
        gold.metallic = 1.0
        gold.roughness = 0.25
        let band = ModelEntity(mesh: .generateCylinder(height: 0.008, radius: radius * 0.87), materials: [gold])
        band.position.y = 0.045
        anchor.addChild(band)

        // The tiny monument.
        let tiny = RealityToolkit.holder(for: model, sizing: .fit(Double(radius) * 1.1))
        tiny.position.y = 0.05
        anchor.addChild(tiny)

        // The glass.
        var glass = PhysicallyBasedMaterial()
        glass.baseColor = .init(tint: UIColor(white: 1, alpha: 1))
        glass.roughness = 0.02
        glass.metallic = 0.1
        glass.blending = .transparent(opacity: 0.18)
        glass.faceCulling = .none
        let globe = ModelEntity(mesh: .generateSphere(radius: radius), materials: [glass])
        globe.position.y = 0.05 + radius * 0.9
        anchor.addChild(globe)

        // The sand, resting until shaken.
        let sand = Entity()
        sand.position = globe.position
        anchor.addChild(sand)
        self.sand = sand
        RealityToolkit.castShadows(anchor)
        view.scene.addAnchor(anchor)
        placed = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        swirl(strength: 0.6)
    }

    /// Gold sand whirls inside the globe and settles over a few seconds.
    func swirl(strength: Double) {
        guard let sand, sand.components[ParticleEmitterComponent.self]?.isEmitting != true else { return }
        var particles = ParticleEmitterComponent()
        particles.emitterShape = .sphere
        particles.emitterShapeSize = [0.09, 0.09, 0.09]
        particles.birthLocation = .volume
        particles.speed = Float(0.05 * strength)
        particles.speedVariation = 0.03
        particles.mainEmitter.birthRate = Float(900 * strength)
        particles.mainEmitter.lifeSpan = 4
        particles.mainEmitter.size = 0.0025
        particles.mainEmitter.acceleration = [0, -0.02, 0] // drifts down
        particles.mainEmitter.color = .constant(.single(UIColor(red: 1, green: 0.84, blue: 0.5, alpha: 1)))
        particles.mainEmitter.blendMode = .additive
        particles.isEmitting = true
        sand.components.set(particles)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            sand.components[ParticleEmitterComponent.self]?.isEmitting = false
        }
    }
}

private struct GlobeContainer: UIViewRepresentable {
    let model: SnowGlobeModel

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        // Hold it, slide it, twist it, pinch it.
        RealityTouch.allowMoving(in: view)
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
