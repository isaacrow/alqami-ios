import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// "Rebuild the jar": a clay jar stands on your floor, breaks, and its shards scatter with real physics (RealityKit).
/// Tap a shard (or pinch) to pick it up; it floats in front of the phone. Carry it to the jar's faint outline and tap
/// again: near its place it snaps in, anywhere else it falls back to the floor. Like conservators mending pottery.
struct JarPuzzleView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var model = JarPuzzleModel()

    var body: some View {
        ZStack {
            JarContainer(model: model)
                .arSurface()
                .onTapGesture(coordinateSpace: .local) { point in model.tap(at: point) }
            HandIndicator(hand: model.hands.hand)
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.objectTitle ?? settings.t("أعد بناء الجرة", "Rebuild the jar")).font(.headline).lineLimit(2)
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
                if model.status == .playing || model.status == .done {
                    Text(settings.t("\(model.placed) من \(JarPuzzleModel.shardCount)", "\(model.placed) of \(JarPuzzleModel.shardCount)"))
                        .font(.title.weight(.bold).monospacedDigit())
                        .foregroundStyle(Theme.gold)
                        .glassPanel()
                }
                if model.status == .done {
                    Button(settings.t("اكسرها من جديد", "Break it again"), systemImage: "arrow.clockwise") { model.breakJar() }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                        .controlSize(.large)
                }
            }
            .padding(Theme.Spacing.l)
        }
        .animation(.smooth, value: model.status)
        .onAppear {
            model.store = store
            model.language = settings.language
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private var statusText: String {
        switch model.status {
        case .aim: return settings.t("وجّه الكاميرا نحو الأرض واضغط لتضع الجرة.", "Point at the floor and tap to set the jar down.")
        case .standing: return settings.t("…", "…")
        case .playing:
            return model.holding
                ? settings.t("احمل الشظية إلى مكانها في الجرة واضغط.", "Carry the shard to its place in the jar and tap.")
                : settings.t("اضغط على شظية لتلتقطها، أو اقرص في الهواء.", "Tap a shard to pick it up, or pinch in the air.")
        case .done: return settings.t("أصلحت الجرة كما يفعل المرمّمون!", "You mended the jar, as conservators do!")
        }
    }
}

@Observable
final class JarPuzzleModel {
    enum Status: Equatable { case aim, standing, playing, done }

    static let shardCount = 8
    private(set) var status: Status = .aim
    private(set) var placed = 0
    private(set) var holding = false
    /// The real object being mended, when it is one.
    private(set) var objectTitle: String?
    @ObservationIgnored var store: ArtifactStore?
    @ObservationIgnored var language: AppLanguage = .ar
    let hands = HandGestures()

    private struct Shard {
        let entity: ModelEntity
        /// The shard's middle, in the jar's space, where it belongs.
        let center: SIMD3<Float>
        var placed = false
    }

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private let jar = Entity()
    @ObservationIgnored private var shards: [Shard] = []
    @ObservationIgnored private var held: Int?
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private let handDelegate = HandSessionDelegate()

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        handDelegate.onHand = { [weak self] reading in self?.hands.handle(reading) }
        HandEverywhere.showOnly(in: view) // this screen's own pinch controls move things
        handDelegate.attach(to: view.session)
        hands.onTap = { [weak self] in
            guard let self, let view = self.view else { return }
            self.tap(at: CGPoint(x: view.bounds.midX, y: view.bounds.midY))
        }
        let sun = AnchorEntity(world: .zero)
        sun.addChild(RealityToolkit.makeSun(hour: 13))
        view.scene.addAnchor(sun)
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.carry() }
    }

    func stop() {
        updates?.cancel()
        view?.session.pause()
    }

    // MARK: Taps

    func tap(at point: CGPoint) {
        guard let view else { return }
        switch status {
        case .aim:
            guard let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
            setUp(at: hit.worldTransform)
        case .playing:
            if held != nil { drop() } else if let index = shardIndex(at: point) { pick(index) }
        case .standing, .done:
            break
        }
    }

    private func shardIndex(at point: CGPoint) -> Int? {
        guard let view, let hit = view.entity(at: point) else { return nil }
        return shards.firstIndex { !$0.placed && $0.entity === hit }
    }

    // MARK: The jar

    private func setUp(at transform: simd_float4x4) {
        guard let view else { return }
        let anchor = AnchorEntity(world: transform)
        view.scene.addAnchor(anchor)
        self.anchor = anchor

        // The floor the shards land on.
        let floor = ModelEntity(mesh: .generateBox(width: 4, height: 0.02, depth: 4), materials: [OcclusionMaterial()])
        floor.position.y = -0.01
        floor.components.set(CollisionComponent(shapes: [.generateBox(width: 4, height: 0.02, depth: 4)]))
        floor.components.set(PhysicsBodyComponent(massProperties: .default, material: .generate(friction: 0.9, restitution: 0.1), mode: .static))
        anchor.addChild(floor)

        anchor.addChild(jar)
        status = .standing
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        Task {
            // A real vessel from the collection, broken along its own surface; else the drawn jar.
            if await !setUpRealObject() {
                jar.addChild(Self.ghost())
                shards = Self.makeShards()
                for shard in shards { jar.addChild(shard.entity) }
            }
            try? await Task.sleep(for: .seconds(1.2))
            breakJar()
        }
    }

    /// Jars, pots, bowls and vessels that have a 3D model.
    private func setUpRealObject() async -> Bool {
        guard let store else { return false }
        let words = ["jar", "vessel", "vase", "bowl", "pot", "jug", "ewer", "cup", "جرة", "إناء", "قدر", "وعاء", "إبريق", "كأس"]
        let vessels = store.artifacts.filter { artifact in
            store.lensReady.contains(artifact.id)
                && words.contains { artifact.title.en.lowercased().contains($0) || artifact.title.ar.contains($0) }
        }
        guard let artifact = vessels.randomElement(),
              let url = try? await store.localModel(for: artifact), let model = try? await Entity(contentsOf: url) else { return false }
        let holder = RealityToolkit.holder(for: model, sizing: .fit(0.36))
        jar.addChild(holder)
        let pieces = ModelShatter.shards(of: holder, sectors: 4, bands: 2)
        guard pieces.count >= 4 else {
            holder.removeFromParent()
            return false
        }
        // The whole object stays as a faint gold ghost showing where each shard goes.
        var ghost = UnlitMaterial(color: UIColor(red: 0.95, green: 0.78, blue: 0.4, alpha: 1))
        ghost.blending = .transparent(opacity: 0.16)
        Self.paint(holder, with: ghost)
        holder.components.remove(CollisionComponent.self)
        shards = pieces.map { piece in
            let entity = piece.entity
            if let bounds = entity.model?.mesh.bounds {
                entity.components.set(CollisionComponent(shapes: [ShapeResource.generateBox(size: pointwiseMax(bounds.extents, SIMD3<Float>(repeating: 0.02)))
                    .offsetBy(translation: bounds.center)]))
            }
            entity.components.set(InputTargetComponent())
            RealityToolkit.castShadows(entity)
            jar.addChild(entity)
            return Shard(entity: entity, center: piece.center)
        }
        objectTitle = artifact.title.text(language)
        return true
    }

    private static func paint(_ entity: Entity, with material: UnlitMaterial) {
        if var model = entity.components[ModelComponent.self] {
            model.materials = model.materials.map { _ in material }
            entity.components.set(model)
        }
        for child in entity.children { paint(child, with: material) }
    }

    /// The jar falls apart: every shard becomes a physics body with a little push outwards.
    func breakJar() {
        placed = 0
        held = nil
        holding = false
        for index in shards.indices {
            let shard = shards[index]
            shards[index].placed = false
            shard.entity.transform = Transform()
            var body = PhysicsBodyComponent(massProperties: .init(mass: 0.2), material: .generate(friction: 0.8, restitution: 0.25), mode: .dynamic)
            body.isAffectedByGravity = true
            shard.entity.components.set(body)
            var push = shard.center
            push.y = 0
            let outward = simd_length(push) > 0.001 ? normalize(push) : [0, 0, 1]
            shard.entity.components.set(PhysicsMotionComponent(linearVelocity: outward * 0.9 + [0, 0.6, 0],
                                                               angularVelocity: SIMD3(Float.random(in: -4...4), Float.random(in: -4...4), Float.random(in: -4...4))))
        }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        status = .playing
        AccessibilityPrefs.describe(ar: "انكسرت الجرة إلى ثماني شظايا. التقطها وأعدها.", en: "The jar broke into eight shards. Pick them up and put them back.")
    }

    private func pick(_ index: Int) {
        held = index
        holding = true
        shards[index].entity.components[PhysicsBodyComponent.self]?.mode = .kinematic
        shards[index].entity.components.remove(PhysicsMotionComponent.self)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// Near its place it snaps in; anywhere else it falls.
    private func drop() {
        guard let index = held else { return }
        let shard = shards[index]
        let here = shard.entity.convert(position: shard.center, to: jar)
        held = nil
        holding = false
        if simd_distance(here, shard.center) < 0.14 {
            shard.entity.components.remove(PhysicsBodyComponent.self)
            shard.entity.move(to: Transform(), relativeTo: jar, duration: 0.35, timingFunction: .easeOut)
            shards[index].placed = true
            placed += 1
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            if placed == Self.shardCount {
                status = .done
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                AccessibilityPrefs.describe(ar: "أصلحت الجرة.", en: "You mended the jar.")
            }
        } else {
            shard.entity.components[PhysicsBodyComponent.self]?.mode = .dynamic
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }

    /// The held shard floats 40 cm in front of the phone, turned the way it sits in the jar.
    private func carry() {
        guard let view, let index = held else { return }
        let shard = shards[index]
        let camera = view.cameraTransform
        let back = camera.matrix.columns.2
        let target = camera.translation - SIMD3(back.x, back.y, back.z) * 0.4
        let jarRotation = jar.orientation(relativeTo: nil)
        // Place the entity so its middle sits at the target, keeping the jar's own orientation (easy to match).
        let position = target - jarRotation.act(shard.center)
        shard.entity.setTransformMatrix(Transform(scale: .one, rotation: jarRotation, translation: position).matrix, relativeTo: nil)
    }

    // MARK: Meshes

    /// The jar's outline: radius by height (a body, a shoulder and a neck), metres.
    private static func radius(at y: Float) -> Float {
        let body: Float = 0.07 + 0.075 * sin(.pi * min(y, 0.3) / 0.3)
        return y < 0.3 ? max(body, 0.06) : 0.06
    }

    private static let height: Float = 0.36

    /// A see-through jar showing where everything goes.
    private static func ghost() -> Entity {
        var material = UnlitMaterial(color: UIColor(red: 0.95, green: 0.78, blue: 0.4, alpha: 1))
        material.blending = .transparent(opacity: 0.18)
        material.faceCulling = .none
        guard let mesh = try? lathe(from: 0, to: 2 * .pi, low: 0, high: height) else { return Entity() }
        return ModelEntity(mesh: mesh, materials: [material])
    }

    /// Eight shards: two rows of four, each a piece of the jar's wall.
    private static func makeShards() -> [Shard] {
        var clay = PhysicallyBasedMaterial()
        clay.baseColor = .init(tint: UIColor(red: 0.72, green: 0.42, blue: 0.26, alpha: 1))
        clay.roughness = 0.85
        clay.faceCulling = .none
        var result: [Shard] = []
        let rows: [(Float, Float)] = [(0, 0.17), (0.17, height)]
        for (low, high) in rows {
            for sector in 0..<4 {
                let start = Float(sector) * .pi / 2 + (low > 0 ? .pi / 4 : 0)
                guard let mesh = try? lathe(from: start, to: start + .pi / 2, low: low, high: high) else { continue }
                let entity = ModelEntity(mesh: mesh, materials: [clay])
                let bounds = mesh.bounds
                entity.components.set(CollisionComponent(shapes: [ShapeResource.generateBox(size: pointwiseMax(bounds.extents, SIMD3<Float>(repeating: 0.02)))
                    .offsetBy(translation: bounds.center)]))
                entity.components.set(InputTargetComponent())
                RealityToolkit.castShadows(entity)
                result.append(Shard(entity: entity, center: bounds.center))
            }
        }
        return result
    }

    /// A piece of the jar's wall between two angles and two heights.
    private static func lathe(from start: Float, to end: Float, low: Float, high: Float) throws -> MeshResource {
        let around = 16, up = 10
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        for j in 0...up {
            let y = low + (high - low) * Float(j) / Float(up)
            let r = radius(at: y)
            for i in 0...around {
                let a = start + (end - start) * Float(i) / Float(around)
                positions.append([cos(a) * r, y, sin(a) * r])
                normals.append([cos(a), 0, sin(a)])
            }
        }
        let row = UInt32(around + 1)
        for j in 0..<UInt32(up) {
            for i in 0..<UInt32(around) {
                let a = j * row + i, b = a + 1, c = a + row, d = c + 1
                indices += [a, c, b, b, c, d]
            }
        }
        var descriptor = MeshDescriptor(name: "jar")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.primitives = .triangles(indices)
        return try MeshResource.generate(from: [descriptor])
    }
}

private struct JarContainer: UIViewRepresentable {
    let model: JarPuzzleModel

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
