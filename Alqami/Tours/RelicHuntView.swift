import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// "Relic hunt": six pieces of the collection hide around you, floating and turning in gold light, some high, some
/// low, some behind you. A gold arrow points to the nearest; tap a relic to catch it (a burst of gold, and its card is
/// yours). Catch them all against the clock. Room-scale AR for families.
struct RelicHuntView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var model = RelicHuntModel()

    var body: some View {
        ZStack {
            HuntContainer(model: model)
                .arSurface()
                .onTapGesture(coordinateSpace: .local) { point in model.tap(at: point, settings: settings) }
            if model.status == .hunting, let angle = model.arrowAngle {
                Image(systemName: "location.north.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(Theme.gold)
                    .shadow(color: .black.opacity(0.5), radius: 6)
                    .rotationEffect(.radians(angle))
                    .animation(.smooth(duration: 0.15), value: angle)
                    .allowsHitTesting(false)
                    .offset(y: 120)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("صيد الكنوز", "Relic hunt")).font(.headline)
                    Text(statusText).font(.caption).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                if let caught = model.lastCaught {
                    Text(settings.t("وجدت: \(caught)", "Found: \(caught)"))
                        .font(.subheadline.weight(.semibold)).glassPanel()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                if model.status != .ready {
                    HStack(spacing: Theme.Spacing.l) {
                        Label("\(model.found) / \(RelicHuntModel.count)", systemImage: "sparkles")
                        Label(Duration.seconds(model.elapsed).formatted(.time(pattern: .minuteSecond)), systemImage: "stopwatch")
                    }
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(Theme.gold)
                    .glassPanel()
                }
                if model.status == .ready || model.status == .won {
                    Button(model.status == .won ? settings.t("صيد جديد", "Hunt again") : settings.t("ابدأ الصيد", "Start the hunt"),
                           systemImage: "sparkle.magnifyingglass") {
                        Task { await model.start(store: store) }
                    }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
                    .controlSize(.large)
                }
            }
            .padding(Theme.Spacing.l)
            .animation(.smooth, value: model.lastCaught)
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private var statusText: String {
        switch model.status {
        case .ready: return settings.t("ست قطع ستختبئ حولك. استدر وابحث!", "Six pieces will hide around you. Turn around and look!")
        case .hiding: return settings.t("تختبئ القطع…", "The relics are hiding…")
        case .hunting: return settings.t("اتبع السهم الذهبي واضغط على القطعة لتمسكها.", "Follow the gold arrow and tap a relic to catch it.")
        case .won: return settings.t("وجدتها كلها! أُضيفت إلى بطاقاتك.", "You found them all! They're in your cards.")
        }
    }
}

@Observable
final class RelicHuntModel {
    enum Status: Equatable { case ready, hiding, hunting, won }
    static let count = 6

    private(set) var status: Status = .ready
    private(set) var found = 0
    private(set) var elapsed: Double = 0
    private(set) var arrowAngle: Double?
    private(set) var lastCaught: String?

    private struct Relic {
        let artifact: Artifact
        let entity: Entity
        var caught = false
    }

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private var relics: [Relic] = []
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private var startedAt = Date()

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        let sun = AnchorEntity(world: .zero)
        sun.addChild(RealityToolkit.makeSun(hour: 12))
        view.scene.addAnchor(sun)
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in self?.tick(Float(event.deltaTime)) }
    }

    func stop() {
        updates?.cancel()
        view?.session.pause()
    }

    /// Hides six relics in a ring around the visitor, at different heights and distances.
    func start(store: ArtifactStore) async {
        guard let view else { return }
        anchor?.removeFromParent()
        relics = []
        found = 0
        lastCaught = nil
        status = .hiding
        let here = view.cameraTransform.translation
        let anchor = AnchorEntity(world: SIMD3(here.x, here.y - 1.4, here.z)) // roughly the floor under the visitor
        view.scene.addAnchor(anchor)
        self.anchor = anchor
        let picks = store.artifacts.shuffled().prefix(Self.count * 2)
        for artifact in picks where relics.count < Self.count {
            guard let url = try? await store.localModel(for: artifact), let model = try? await Entity(contentsOf: url) else { continue }
            let holder = RealityToolkit.holder(for: model, sizing: .fit(0.28))
            holder.generateCollisionShapes(recursive: true)
            let index = relics.count
            let angle = Float(index) / Float(Self.count) * 2 * .pi + Float.random(in: -0.3...0.3)
            let distance = Float.random(in: 1.4...2.8)
            let height = [0.25, 0.9, 1.6][index % 3] + Float.random(in: -0.1...0.1)
            let spot = Entity()
            spot.position = [sin(angle) * distance, height, -cos(angle) * distance]
            spot.addChild(holder)
            spot.addChild(Self.glow())
            anchor.addChild(spot)
            relics.append(Relic(artifact: artifact, entity: spot))
        }
        startedAt = Date()
        elapsed = 0
        status = relics.isEmpty ? .ready : .hunting
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AccessibilityPrefs.describe(ar: "اختبأت ست قطع حولك. اتبع السهم.", en: "Six relics are hiding around you. Follow the arrow.")
    }

    func tap(at point: CGPoint, settings: AppSettings) {
        guard status == .hunting, let view, let hit = view.entity(at: point) else { return }
        guard let index = relics.firstIndex(where: { !$0.caught && Self.contains($0.entity, hit) }) else { return }
        relics[index].caught = true
        let relic = relics[index]
        found += 1
        lastCaught = relic.artifact.title.text(settings.language)
        settings.collect(relic.artifact.id)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        burst(at: relic.entity)
        var gone = relic.entity.transform
        gone.scale = SIMD3(repeating: 0.01)
        relic.entity.move(to: gone, relativeTo: relic.entity.parent, duration: 0.4, timingFunction: .easeIn)
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            relic.entity.removeFromParent()
        }
        if found == relics.count {
            status = .won
            arrowAngle = nil
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private static func contains(_ root: Entity, _ entity: Entity) -> Bool {
        var current: Entity? = entity
        while let node = current {
            if node === root { return true }
            current = node.parent
        }
        return false
    }

    /// Relics turn and bob; the arrow points to the nearest one still hiding.
    private func tick(_ delta: Float) {
        guard status == .hunting, let view else { return }
        elapsed = Date().timeIntervalSince(startedAt)
        let time = Float(elapsed)
        for (index, relic) in relics.enumerated() where !relic.caught {
            if !AccessibilityPrefs.comfort {
                relic.entity.orientation = simd_quatf(angle: delta * 0.8, axis: [0, 1, 0]) * relic.entity.orientation
                relic.entity.children.first?.position.y = sin(time * 1.6 + Float(index)) * 0.04
            }
        }
        let camera = view.cameraTransform
        let inverse = camera.matrix.inverse
        let nearest = relics.filter { !$0.caught }.min {
            simd_distance($0.entity.position(relativeTo: nil), camera.translation) < simd_distance($1.entity.position(relativeTo: nil), camera.translation)
        }
        if let nearest {
            let world = nearest.entity.position(relativeTo: nil)
            let local = inverse * SIMD4(world.x, world.y, world.z, 1)
            arrowAngle = Double(atan2(local.x, -local.z))
        }
    }

    private func burst(at entity: Entity) {
        var particles = ParticleEmitterComponent.Presets.magic
        particles.mainEmitter.color = .constant(.single(UIColor(red: 1, green: 0.8, blue: 0.4, alpha: 1)))
        particles.mainEmitter.birthRate = 3_000
        particles.speed = 0.6
        let emitter = Entity()
        emitter.components.set(particles)
        emitter.position = entity.position(relativeTo: nil)
        anchor?.addChild(emitter)
        emitter.setPosition(entity.position(relativeTo: nil), relativeTo: nil)
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            emitter.components[ParticleEmitterComponent.self]?.isEmitting = false
            try? await Task.sleep(for: .seconds(2))
            emitter.removeFromParent()
        }
    }

    /// A soft gold halo of drifting sparks around a hidden relic.
    private static func glow() -> Entity {
        var particles = ParticleEmitterComponent()
        particles.emitterShape = .sphere
        particles.emitterShapeSize = [0.18, 0.18, 0.18]
        particles.birthLocation = .surface
        particles.speed = 0.02
        particles.mainEmitter.birthRate = 40
        particles.mainEmitter.lifeSpan = 1.6
        particles.mainEmitter.size = 0.008
        particles.mainEmitter.color = .constant(.single(UIColor(red: 1, green: 0.85, blue: 0.5, alpha: 0.9)))
        particles.mainEmitter.blendMode = .additive
        let entity = Entity()
        entity.components.set(particles)
        entity.position.y = 0.12
        return entity
    }
}

private struct HuntContainer: UIViewRepresentable {
    let model: RelicHuntModel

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
