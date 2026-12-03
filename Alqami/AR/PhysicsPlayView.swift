import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Hold, throw, break: pieces of the collection as real objects in your room, with gravity (RealityKit physics).
/// Touch one and it follows your finger (or pinch in the air and it follows your hand); let go mid-swing and it flies;
/// hit hard enough and it shatters into shards of its own model. On LiDAR iPhones the real room takes part: pieces land
/// on your tables and bounce off your walls. A copy, of course: the real objects stay safe in their cases.
struct PhysicsPlayView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var model = PhysicsPlayModel()
    @State private var choosing = false
    @State private var query = ""
    @State private var lastTurn: Double = 0
    @State private var lastScale: CGFloat = 1

    var body: some View {
        ZStack {
            PhysicsContainer(model: model)
                .arSurface()
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in model.drag(to: value.location) }
                    .onEnded { value in model.release(at: value.location) })
                .simultaneousGesture(RotateGesture()
                    .onChanged { value in
                        model.turnSelected(by: Float(value.rotation.radians - lastTurn))
                        lastTurn = value.rotation.radians
                    }
                    .onEnded { _ in lastTurn = 0 })
                .simultaneousGesture(MagnifyGesture()
                    .onChanged { value in
                        model.scaleSelected(by: Float(value.magnification / lastScale))
                        lastScale = value.magnification
                    }
                    .onEnded { _ in lastScale = 1 })
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("امسك، ارمِ، اكسر", "Hold, throw, break")).font(.headline)
                    Text(model.count == 0
                         ? settings.t("أضف قطعة، ثم المسها لتمسكها، وحرّكها بسرعة واتركها لترميها.", "Add a piece, touch it to hold it, swing and let go to throw it.")
                         : settings.t("نسخ افتراضية فقط: القطع الحقيقية آمنة في خزائنها.", "Virtual copies only: the real pieces stay safe in their cases."))
                        .font(.caption).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                if model.hasSelection {
                    // The touched piece: freeze it to build on, stand it up, copy it, remove it.
                    HStack(spacing: Theme.Spacing.s) {
                        GlassIconButton(systemImage: model.selectionFrozen ? "pin.slash" : "pin.fill",
                                        label: model.selectionFrozen ? settings.t("حرّرها", "Let it go") : settings.t("ثبّتها مكانها", "Freeze it in place")) {
                            model.toggleFreeze()
                        }
                        GlassIconButton(systemImage: "arrow.up.to.line", label: settings.t("أوقفها مستقيمة", "Stand it upright")) { model.uprightSelected() }
                        GlassIconButton(systemImage: "plus.square.on.square", label: settings.t("انسخها", "Copy it")) { model.duplicateSelected() }
                        GlassIconButton(systemImage: "trash", label: settings.t("أزلها", "Remove it")) { model.deleteSelected() }
                    }
                    Text(settings.t("أدر بإصبعين، وقرّب أو باعد لتغيير الحجم.", "Twist two fingers to turn it; pinch to resize it."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                HStack(spacing: Theme.Spacing.s) {
                    toggle(model.moonGravity ? "moon.fill" : "globe.europe.africa.fill",
                           model.moonGravity ? settings.t("جاذبية القمر", "Moon gravity") : settings.t("جاذبية الأرض", "Earth gravity"),
                           on: model.moonGravity) { model.moonGravity.toggle() }
                    toggle(model.breakable ? "burst.fill" : "shield.fill",
                           model.breakable ? settings.t("تنكسر", "Breakable") : settings.t("لا تنكسر", "Unbreakable"),
                           on: model.breakable) { model.breakable.toggle() }
                    toggle("trash", settings.t("أزل الكل", "Clear all"), on: false) { model.clear() }
                }
                HStack(spacing: Theme.Spacing.m) {
                    Button { choosing = true } label: {
                        Label(settings.t("أضف قطعة", "Add a piece"), systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
                    .controlSize(.large)
                    GlassIconButton(systemImage: "dice", label: settings.t("قطعة عشوائية", "A random piece")) {
                        Task { await model.addRandom(store: store) }
                    }
                }
            }
            .padding(Theme.Spacing.l)
        }
        .sheet(isPresented: $choosing) {
            NavigationStack {
                List(store.search(query, category: nil, favorites: nil).filter { store.lensReady.contains($0.id) }.prefix(80)) { artifact in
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
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private func toggle(_ symbol: String, _ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .foregroundStyle(on ? .black : .white)
                .background(on ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.12)), in: .capsule)
        }
        .buttonStyle(.plain)
    }
}

@Observable
final class PhysicsPlayModel {
    private(set) var count = 0
    /// The piece last touched: the controls act on it.
    private(set) var hasSelection = false
    private(set) var selectionFrozen = false
    var moonGravity = false { didSet { applyGravity() } }
    var breakable = true
    let hands = HandGestures()

    private struct Piece {
        let entity: ModelEntity
        let source: Entity
        let artifactID: String
    }

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private let root = AnchorEntity(world: .zero)
    @ObservationIgnored private var pieces: [Piece] = []
    @ObservationIgnored private var held: ModelEntity?
    @ObservationIgnored private var holdDistance: Float = 0.6
    @ObservationIgnored private var trail: [(time: TimeInterval, position: SIMD3<Float>)] = []
    @ObservationIgnored private var events: [any Cancellable] = []
    @ObservationIgnored private let handDelegate = HandRigDelegate()
    /// Your hand in the scene: its fingertips push pieces, a pinch picks one up.
    @ObservationIgnored private let rig = HandRig(pushes: true)
    @ObservationIgnored private var heldByHand = false
    /// How far the hand was when it took hold (moving the hand nearer or farther carries the piece with it).
    @ObservationIgnored private var grabHandDistance: Float = 0.4
    @ObservationIgnored private var floorAdded = false
    @ObservationIgnored private var lastBreak: [ObjectIdentifier: Date] = [:]
    @ObservationIgnored private var selection: ModelEntity?
    /// Pieces fixed in place (to build on), by identity.
    @ObservationIgnored private var frozen: Set<ObjectIdentifier> = []

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        // On LiDAR iPhones the real room takes part in the physics: tables, walls, the floor.
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
            view.environment.sceneUnderstanding.options = [.collision, .physics, .occlusion]
        }
        // LiDAR depth puts the hand at its true distance.
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) { config.frameSemantics.insert(.sceneDepth) }
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        let sun = AnchorEntity(world: .zero)
        sun.addChild(RealityToolkit.makeSun(hour: 13))
        view.scene.addAnchor(sun)
        view.scene.addAnchor(root)
        root.addChild(rig.root)
        applyGravity()
        events.append(view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.tick() })
        events.append(view.scene.subscribe(to: CollisionEvents.Began.self) { [weak self] event in self?.collided(event) })
        handDelegate.onReading = { [weak self] reading in self?.handMoved(reading) }
        HandEverywhere.remove(from: view) // this screen's own hand does more
        handDelegate.attach(to: view.session)
    }

    func stop() {
        events.forEach { $0.cancel() }
        view?.session.pause()
    }

    private func applyGravity() {
        var simulation = PhysicsSimulationComponent()
        simulation.gravity = moonGravity ? [0, -1.62, 0] : [0, -9.81, 0]
        root.components.set(simulation)
    }

    /// A floor under the visitor, where the camera found one (so pieces land even without LiDAR).
    private func addFloorIfNeeded() {
        guard !floorAdded, let view else { return }
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY * 1.4)
        let y: Float
        if let hit = view.raycast(from: center, allowing: .estimatedPlane, alignment: .horizontal).first {
            y = hit.worldTransform.columns.3.y
        } else {
            y = view.cameraTransform.translation.y - 1.4
        }
        let floor = Entity()
        floor.position = [view.cameraTransform.translation.x, y - 0.01, view.cameraTransform.translation.z]
        floor.components.set(CollisionComponent(shapes: [.generateBox(width: 20, height: 0.02, depth: 20)]))
        floor.components.set(PhysicsBodyComponent(massProperties: .default, material: .generate(friction: 0.7, restitution: 0.3), mode: .static))
        root.addChild(floor)
        floorAdded = true
    }

    // MARK: Adding pieces

    func addRandom(store: ArtifactStore) async {
        guard let artifact = store.artifacts.filter({ store.lensReady.contains($0.id) }).randomElement() else { return }
        await add(artifact, store: store)
    }

    func add(_ artifact: Artifact, store: ArtifactStore) async {
        guard let view, let url = try? await store.localModel(for: artifact), let model = try? await Entity(contentsOf: url) else { return }
        addFloorIfNeeded()
        let sizing: RealityToolkit.Sizing = artifact.realSizeMeters.map { .largest(min(max($0, 0.12), 0.5)) } ?? .fit(0.25)
        let holder = RealityToolkit.holder(for: model, sizing: sizing)
        let source = holder.clone(recursive: true) // kept whole, for breaking later
        holder.components.set(PhysicsBodyComponent(massProperties: .init(mass: 1),
                                                   material: .generate(friction: 0.6, restitution: 0.35), mode: .dynamic))
        // Dropped from a little above, in front of the visitor.
        let camera = view.cameraTransform
        let back = camera.matrix.columns.2
        holder.position = camera.translation - SIMD3(back.x, 0, back.z) * 0.7 + SIMD3(0, 0.1, 0)
        root.addChild(holder)
        pieces.append(Piece(entity: holder, source: source, artifactID: artifact.id))
        count = pieces.count
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func select(_ entity: ModelEntity) {
        selection = entity
        hasSelection = true
        selectionFrozen = frozen.contains(ObjectIdentifier(entity))
    }

    /// Fix the selected piece in the air or on top of another, so you can build on it; again to let it fall.
    func toggleFreeze() {
        guard let entity = selection else { return }
        let id = ObjectIdentifier(entity)
        if frozen.contains(id) {
            frozen.remove(id)
            entity.components[PhysicsBodyComponent.self]?.mode = .dynamic
        } else {
            frozen.insert(id)
            entity.components[PhysicsBodyComponent.self]?.mode = .kinematic
            entity.components.remove(PhysicsMotionComponent.self)
        }
        selectionFrozen = frozen.contains(id)
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }

    /// Two fingers twisting: the selected piece turns about its upright axis.
    func turnSelected(by radians: Float) {
        guard let entity = selection else { return }
        entity.orientation = simd_quatf(angle: radians, axis: [0, 1, 0]) * entity.orientation
    }

    /// Pinch: bigger or smaller (its collision and weight follow).
    func scaleSelected(by factor: Float) {
        guard let entity = selection else { return }
        entity.scale = simd_clamp(entity.scale * factor, SIMD3(repeating: 0.2), SIMD3(repeating: 6))
    }

    /// Stand it straight up again.
    func uprightSelected() {
        guard let entity = selection else { return }
        let forward = entity.orientation.act([0, 0, 1])
        entity.orientation = simd_quatf(angle: atan2(forward.x, forward.z), axis: [0, 1, 0])
        entity.components.remove(PhysicsMotionComponent.self)
    }

    /// A copy of the selected piece, dropped just above it.
    func duplicateSelected() {
        guard let entity = selection, let piece = pieces.first(where: { $0.entity === entity }) else { return }
        let copy = piece.source.clone(recursive: true)
        guard let holder = copy as? ModelEntity else { return }
        holder.scale = entity.scale
        holder.orientation = entity.orientation
        holder.components.set(PhysicsBodyComponent(massProperties: .init(mass: 1),
                                                   material: .generate(friction: 0.6, restitution: 0.35), mode: .dynamic))
        holder.position = entity.position(relativeTo: root) + SIMD3(0, entity.visualBounds(relativeTo: root).extents.y + 0.05, 0)
        root.addChild(holder)
        pieces.append(Piece(entity: holder, source: piece.source, artifactID: piece.artifactID))
        count = pieces.count
        select(holder)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func deleteSelected() {
        guard let entity = selection else { return }
        entity.removeFromParent()
        pieces.removeAll { $0.entity === entity }
        frozen.remove(ObjectIdentifier(entity))
        selection = nil
        hasSelection = false
        count = pieces.count
    }

    func clear() {
        selection = nil
        hasSelection = false
        frozen = []
        root.children.removeAll()
        root.addChild(rig.root)
        pieces = []
        floorAdded = false
        held = nil
        count = 0
    }

    // MARK: Holding and throwing

    func drag(to point: CGPoint) {
        guard let view else { return }
        if held == nil {
            guard let hit = view.entity(at: point), let piece = piece(containing: hit) else { return }
            grab(piece, distance: simd_distance(piece.position(relativeTo: nil), view.cameraTransform.translation))
        }
        guard let held, let ray = view.ray(through: point) else { return }
        move(held, to: ray.origin + normalize(ray.direction) * holdDistance)
    }

    func release(at point: CGPoint) {
        throwHeld()
    }

    /// Your hand, 20 times a second: the skeleton follows it, fingertips push, and a pinch near a piece holds it.
    private func handMoved(_ reading: HandSkeletonReading?) {
        guard let view else { return }
        rig.update(reading, in: view)
        guard let pinch = rig.pinch else {
            if heldByHand { heldByHand = false; throwHeld() }
            return
        }
        _ = pinch
        if rig.pinched, let screen = rig.pinchOnScreen {
            if held == nil {
                // What's under the pinch on screen, or the piece whose middle is nearest it (within a thumb's width).
                var chosen = view.entity(at: screen).flatMap { piece(containing: $0) }
                if chosen == nil {
                    chosen = pieces.compactMap { piece -> (ModelEntity, CGFloat)? in
                        guard let p = view.project(piece.entity.visualBounds(relativeTo: nil).center) else { return nil }
                        return (piece.entity, hypot(p.x - screen.x, p.y - screen.y))
                    }
                    .filter { $0.1 < 90 }
                    .min { $0.1 < $1.1 }?.0
                }
                if let chosen {
                    grab(chosen, distance: simd_distance(chosen.position(relativeTo: nil), view.cameraTransform.translation))
                    grabHandDistance = rig.handDistance
                    heldByHand = true
                }
            }
            if heldByHand, let held, let ray = view.ray(through: screen) {
                // Under the fingers, as far away as it was, plus however much nearer or farther the hand has moved.
                let reach = min(max(holdDistance + (rig.handDistance - grabHandDistance) * 2, 0.25), 3)
                move(held, to: ray.origin + normalize(ray.direction) * reach)
            }
        } else if heldByHand {
            heldByHand = false
            throwHeld()
        }
    }

    private func grab(_ entity: ModelEntity, distance: Float) {
        held = entity
        select(entity)
        holdDistance = min(max(distance, 0.3), 2.5)
        entity.components[PhysicsBodyComponent.self]?.mode = .kinematic
        entity.components.remove(PhysicsMotionComponent.self)
        trail = []
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func move(_ entity: ModelEntity, to target: SIMD3<Float>) {
        // Centre of the piece at the finger, not its base.
        let lift = entity.visualBounds(relativeTo: entity).extents.y / 2
        entity.setPosition(target - SIMD3(0, lift, 0), relativeTo: nil)
        trail.append((Date().timeIntervalSinceReferenceDate, entity.position(relativeTo: nil)))
        if trail.count > 6 { trail.removeFirst(trail.count - 6) }
    }

    /// Let go: it flies on at the speed the finger or hand was moving (a frozen piece stays exactly where it's put).
    private func throwHeld() {
        guard let held else { return }
        self.held = nil
        if frozen.contains(ObjectIdentifier(held)) { return }
        held.components[PhysicsBodyComponent.self]?.mode = .dynamic
        var velocity = SIMD3<Float>.zero
        if let first = trail.first, let last = trail.last, last.time - first.time > 0.01 {
            velocity = (last.position - first.position) / Float(last.time - first.time)
        }
        let speed = simd_length(velocity)
        if speed > 8 { velocity = velocity / speed * 8 }
        held.components.set(PhysicsMotionComponent(linearVelocity: velocity * 1.15,
                                                   angularVelocity: SIMD3(Float.random(in: -3...3), Float.random(in: -3...3), Float.random(in: -3...3))))
        if speed > 1 { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    }

    private func piece(containing entity: Entity) -> ModelEntity? {
        var current: Entity? = entity
        while let node = current {
            if let piece = pieces.first(where: { $0.entity === node }) { return piece.entity }
            current = node.parent
        }
        return nil
    }

    private func tick() {
        // Pieces that fall through the world come back.
        for piece in pieces where piece.entity.position(relativeTo: nil).y < -30 {
            piece.entity.removeFromParent()
        }
    }

    // MARK: Breaking

    private func collided(_ event: CollisionEvents.Began) {
        guard breakable, event.impulse > 2.2 else { return }
        for entity in [event.entityA, event.entityB] {
            guard let index = pieces.firstIndex(where: { $0.entity === entity }), pieces[index].entity !== held,
                  !frozen.contains(ObjectIdentifier(entity)) else { continue }
            let id = ObjectIdentifier(entity)
            if let last = lastBreak[id], Date().timeIntervalSince(last) < 1 { continue }
            lastBreak[id] = Date()
            shatter(pieces[index])
            pieces.remove(at: index)
            count = pieces.count
        }
    }

    /// Replaces the piece with shards of its own model, flying apart from the point of impact.
    private func shatter(_ piece: Piece) {
        let entity = piece.entity
        let world = entity.transformMatrix(relativeTo: root)
        let velocity = entity.components[PhysicsMotionComponent.self]?.linearVelocity ?? .zero
        let shards = ModelShatter.shards(of: piece.source, sectors: 4, bands: 2)
        entity.removeFromParent()
        guard !shards.isEmpty else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        for shard in shards {
            let part = shard.entity
            part.setTransformMatrix(world, relativeTo: root)
            if let bounds = part.model?.mesh.bounds {
                part.components.set(CollisionComponent(shapes: [ShapeResource.generateBox(size: pointwiseMax(bounds.extents, SIMD3<Float>(repeating: 0.015)))
                    .offsetBy(translation: bounds.center)]))
            }
            part.components.set(PhysicsBodyComponent(massProperties: .init(mass: 0.12),
                                                     material: .generate(friction: 0.7, restitution: 0.2), mode: .dynamic))
            let outward = shard.center - piece.source.visualBounds(relativeTo: piece.source).center
            let push = simd_length(outward) > 0.0001 ? normalize(outward) : SIMD3<Float>(0, 1, 0)
            part.components.set(PhysicsMotionComponent(linearVelocity: velocity * 0.3 + push * 1.4 + [0, 0.8, 0],
                                                       angularVelocity: SIMD3(Float.random(in: -6...6), Float.random(in: -6...6), Float.random(in: -6...6))))
            RealityToolkit.castShadows(part)
            root.addChild(part)
            // Shards tidy themselves away after a while.
            Task {
                try? await Task.sleep(for: .seconds(20))
                part.removeFromParent()
            }
        }
        AccessibilityPrefs.describe(ar: "انكسرت النسخة.", en: "The copy shattered.")
    }
}

private struct PhysicsContainer: UIViewRepresentable {
    let model: PhysicsPlayModel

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
