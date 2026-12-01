import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// "Step back into the moment": the memory opens as a doorway standing in your room (a RealityKit portal), its
/// 3D scene visible only through it. Walk through the doorway — or pinch in the air — and the doorway grows around
/// you, the photo bursts into gold, and the memory's world surrounds you: its sky, its ground, its light.
///
/// Hands (Vision) or fingers on the screen: move sideways to turn it, up and down to resize the doorway (or, inside,
/// to bring the memory nearer); a quick pinch steps in or out.
struct MemoryPortalView: View {
    let memory: Memory
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = MemoryPortalModel()
    @State private var dragStart: CGSize = .zero
    @State private var zoomStart: CGFloat = 1

    var body: some View {
        ZStack {
            PortalContainer(model: model, memory: memory)
                .arSurface()
                .onTapGesture(coordinateSpace: .local) { point in model.place(at: point) }
                .gesture(screenDrag)
                .simultaneousGesture(screenZoom)
            HandIndicator(hand: model.hands.hand)
            if model.flash {
                Color(red: 1, green: 0.86, blue: 0.6).opacity(0.55).ignoresSafeArea().allowsHitTesting(false).transition(.opacity)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(memory.title).font(.headline)
                    Text(statusText).font(.caption).fixedSize(horizontal: false, vertical: true)
                    if let source = model.source {
                        Text(source.label(settings.language)).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: Theme.Spacing.m) {
                if model.status == .portal {
                    Button { model.stepInside() } label: {
                        Label(settings.t("ادخل الذكرى", "Step inside"), systemImage: "figure.walk").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                }
                if model.status == .inside {
                    Button { model.stepOut() } label: {
                        Label(settings.t("اخرج", "Step out"), systemImage: "door.left.hand.open").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    GlassIconButton(systemImage: model.dustOn ? "sparkles" : "sparkles.slash",
                                    label: settings.t("الغبار المضيء", "Floating dust")) { model.dustOn.toggle() }
                }
                if model.status == .portal || model.status == .inside {
                    GlassIconButton(systemImage: "arrow.counterclockwise", label: settings.t("إعادة", "Reset")) { model.resetPose() }
                }
            }
            .padding(Theme.Spacing.xl)
        }
        .animation(.smooth, value: model.status)
        .animation(.easeOut(duration: 0.35), value: model.flash)
        .onDisappear { model.stop() }
        .overlay { if model.cameraStuck { CameraStuckBanner { model.retryCamera() } } }
        .statusBarHidden()
    }

    private var screenDrag: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                let delta = CGVector(dx: (value.translation.width - dragStart.width) / 400,
                                     dy: (value.translation.height - dragStart.height) / 400)
                dragStart = value.translation
                model.adjust(delta)
            }
            .onEnded { _ in dragStart = .zero }
    }

    private var screenZoom: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                model.resize(by: Float(value.magnification / zoomStart))
                zoomStart = value.magnification
            }
            .onEnded { _ in zoomStart = 1 }
    }

    private var statusText: String {
        switch model.status {
        case .building: return settings.t("تحويل الصورة إلى مشهد ثلاثي الأبعاد…", "Turning the photo into a 3D scene…")
        case .aim: return settings.t("وجّه الكاميرا نحو الأرض واضغط لفتح الباب.", "Point at the floor and tap to open the doorway.")
        case .portal:
            if model.near {
                return settings.t("تقدّم خطوة… الذكرى أمامك.", "Step forward… the memory is right in front of you.")
            }
            return settings.t("امشِ عبر الباب لتدخل. اقرص في الهواء وحرّك يدك لتديره أو تكبّره، وقرصة سريعة للدخول.",
                              "Walk through the doorway to enter. Pinch in the air and move to turn or enlarge it; a quick pinch steps in.")
        case .inside:
            return settings.t("أنت داخل الذكرى. تجوّل، أو اقرص وحرّك لتديرها وتقرّبها. قرصة سريعة للخروج.",
                              "You're inside the memory. Walk around, or pinch and move to turn it and bring it closer. A quick pinch steps out.")
        case .failed(let reason): return reason
        }
    }
}

@Observable
final class MemoryPortalModel {
    enum Status: Equatable { case building, aim, portal, inside, failed(String) }

    private(set) var status: Status = .building
    private(set) var source: MemoryScene.Source?
    private(set) var cameraStuck = false
    /// The visitor is within arm's reach of the doorway.
    private(set) var near = false
    private(set) var flash = false
    var dustOn = true { didSet { dust?.isEnabled = dustOn } }
    let hands = HandGestures()

    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var scene: Entity?
    @ObservationIgnored private var dust: Entity?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private var door: Entity?
    @ObservationIgnored private let world = Entity()
    @ObservationIgnored private var portal: ModelEntity?
    @ObservationIgnored private var glow: ModelEntity?
    @ObservationIgnored private var update: (any Cancellable)?
    @ObservationIgnored private var lastSide: Float?
    @ObservationIgnored private var doorScale: Float = 1
    @ObservationIgnored private let handDelegate = HandSessionDelegate()
    @ObservationIgnored private var transitioning = false

    static let doorWidth: Float = 1.3
    static let doorHeight: Float = 2.1

    func start(in view: ARView, memory: Memory) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        self.config = config
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
        world.components.set(WorldComponent())
        update = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.everyFrame(Float(event.deltaTime))
        }
        handDelegate.onHand = { [weak self] reading in self?.hands.handle(reading) }
        handDelegate.attach(to: view.session)
        hands.onDrag = { [weak self] delta in self?.adjust(CGVector(dx: delta.dx, dy: delta.dy)) }
        hands.onTap = { [weak self] in
            guard let self else { return }
            if status == .portal { stepInside() } else if status == .inside { stepOut() }
        }
        Task { await build(memory) }
    }

    func retryCamera() {
        guard let view, let config else { return }
        cameraStuck = false
        ARCameraWatchdog.restart(view.session, with: config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
    }

    func stop() {
        update?.cancel()
        view?.session.pause()
    }

    private func build(_ memory: Memory) async {
        do {
            let data = try Data(contentsOf: memory.url, options: .mappedIfSafe)
            let content = Entity()
            if memory.isSplats {
                let splats = try GaussianSplats.read(data)
                content.addChild(try await MemoryScene.splatEntity(splats))
                source = .splats
            } else {
                guard let prepared = await MemoryScene.prepare(photo: data) else {
                    status = .failed("This photo couldn't be opened.")
                    return
                }
                content.addChild(try await MemoryScene.reliefEntity(image: prepared.image, depth: prepared.depth))
                content.addChild(MemoryScene.surroundings(for: prepared.image))
                source = prepared.source
            }
            let dust = MemoryScene.dust()
            dust.isEnabled = !AccessibilityPrefs.comfort
            content.addChild(dust)
            self.dust = dust
            scene = content
            status = .aim
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    /// Stands the doorway where the visitor tapped, facing them.
    func place(at point: CGPoint) {
        guard let view, let scene, status == .aim || status == .portal,
              let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        anchor?.removeFromParent()
        let anchor = AnchorEntity(world: hit.worldTransform)
        let camera = view.cameraTransform.translation
        let here = SIMD3(hit.worldTransform.columns.3.x, hit.worldTransform.columns.3.y, hit.worldTransform.columns.3.z)
        // The doorway's front (+z) faces the visitor; the memory lies behind it (-z), as the photo's camera saw it.
        let door = Entity()
        door.orientation = simd_quatf(angle: atan2(camera.x - here.x, camera.z - here.z), axis: [0, 1, 0])
        anchor.addChild(door)

        world.children.removeAll()
        scene.removeFromParent()
        world.addChild(scene)
        door.addChild(world)

        let portal = ModelEntity(mesh: .generatePlane(width: Self.doorWidth, height: Self.doorHeight, cornerRadius: 0.06),
                                 materials: [PortalMaterial()])
        portal.position = [0, Self.doorHeight / 2, 0]
        portal.components.set(PortalComponent(target: world))
        door.addChild(portal)
        door.addChild(Self.frame())
        let glow = Self.glowPlane()
        glow.position = [0, Self.doorHeight / 2, 0.004]
        door.addChild(glow)
        self.glow = glow
        self.portal = portal
        self.door = door
        doorScale = 1

        view.scene.addAnchor(anchor)
        self.anchor = anchor
        lastSide = nil
        status = .portal
        if !AccessibilityPrefs.comfort {
            playAppear(door)
            burst(at: portal, count: 600)
        }
        AccessibilityPrefs.describe(ar: "فُتح باب الذكرى أمامك. امشِ عبره لتدخل.", en: "The memory's doorway is open in front of you. Walk through it to enter.")
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    // MARK: Stepping in and out

    /// The doorway grows around the visitor, the photo bursts into gold, and the memory surrounds them.
    func stepInside() {
        guard !transitioning, status == .portal, let portal, let door, let scene else { return }
        transitioning = true
        if !AccessibilityPrefs.comfort { burst(at: portal, count: 4_000) }
        AccessibilityPrefs.describe(ar: "أنت داخل الذكرى الآن.", en: "You're inside the memory now.")
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        var grown = portal.transform
        grown.scale = SIMD3(repeating: 14)
        portal.move(to: grown, relativeTo: portal.parent, duration: 0.9, timingFunction: .easeIn)
        Task {
            try? await Task.sleep(for: .milliseconds(820))
            flash = true
            scene.removeFromParent()
            door.addChild(scene) // out of the portal's world: now all around
            portal.isEnabled = false
            glow?.isEnabled = false
            portal.scale = .one
            status = .inside
            transitioning = false
            try? await Task.sleep(for: .milliseconds(250))
            flash = false
        }
    }

    func stepOut() {
        guard !transitioning, status == .inside, let portal, let scene else { return }
        scene.removeFromParent()
        world.addChild(scene)
        portal.isEnabled = true
        glow?.isEnabled = true
        lastSide = nil
        status = .portal
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func resetPose() {
        guard let view, let door, let anchor else { return }
        let camera = view.cameraTransform.translation
        let here = anchor.position(relativeTo: nil)
        door.orientation = simd_quatf(angle: atan2(camera.x - here.x, camera.z - here.z), axis: [0, 1, 0])
        door.position = .zero
        doorScale = 1
        door.scale = .one
    }

    // MARK: Hands and fingers

    /// Sideways turns the doorway (or the world around you, inside); up and down resizes the doorway, or, inside,
    /// brings the memory nearer or sends it farther.
    func adjust(_ delta: CGVector) {
        guard let door else { return }
        door.orientation = simd_quatf(angle: Float(delta.dx) * 4, axis: [0, 1, 0]) * door.orientation
        if status == .inside {
            // Toward or away from the visitor, along the doorway's own axis.
            let forward = door.orientation.act([0, 0, 1])
            door.position += forward * Float(delta.dy) * 6
        } else {
            resize(by: Float(1 - delta.dy * 2))
        }
    }

    func resize(by factor: Float) {
        guard let door, status == .portal else { return }
        doorScale = min(max(doorScale * factor, 0.5), 3)
        door.scale = SIMD3(repeating: doorScale)
    }

    // MARK: Every frame

    private func everyFrame(_ delta: Float) {
        guard let view, let portal else { return }
        let local = portal.convert(position: view.cameraTransform.translation, from: nil)
        let within = abs(local.x) < Self.doorWidth / 2 && abs(local.y) < Self.doorHeight / 2 + 0.3
        if status == .portal {
            let close = within && local.z > 0 && local.z < 1.2
            if close != near { near = close }
            // Glows brighter as the visitor comes closer.
            if let glow {
                let strength = close ? max(0, 1 - local.z / 1.2) : 0
                glow.model?.materials = [UnlitMaterial(color: UIColor(red: 1, green: 0.85, blue: 0.55, alpha: CGFloat(0.05 + strength * 0.35)))]
            }
            // Walking through the doorway opens the memory, like stepping through a real door.
            if within, let lastSide, lastSide > 0, local.z <= 0 { stepInside() }
        } else if near {
            near = false
        }
        lastSide = local.z
    }

    // MARK: Pieces

    private func playAppear(_ entity: Entity) {
        let end = entity.transform
        var start = end
        start.scale = SIMD3(repeating: 0.01)
        entity.transform = start
        entity.move(to: end, relativeTo: entity.parent, duration: 0.7, timingFunction: .easeOut)
    }

    private func burst(at entity: Entity, count: Int) {
        var particles = ParticleEmitterComponent.Presets.magic
        particles.emitterShape = .plane
        particles.emitterShapeSize = [Self.doorWidth, Self.doorHeight, 0.02]
        particles.birthLocation = .volume
        particles.mainEmitter.color = .constant(.single(UIColor(red: 1, green: 0.8, blue: 0.45, alpha: 1)))
        particles.mainEmitter.birthRate = Float(count) * 2
        particles.mainEmitter.lifeSpan = 1.4
        particles.speed = 0.4
        particles.isEmitting = true
        let emitter = Entity()
        emitter.components.set(particles)
        entity.parent?.addChild(emitter)
        emitter.position = entity.position
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            emitter.components[ParticleEmitterComponent.self]?.isEmitting = false
            try? await Task.sleep(for: .seconds(2))
            emitter.removeFromParent()
        }
    }

    /// A faint light across the doorway that brightens as you approach.
    private static func glowPlane() -> ModelEntity {
        ModelEntity(mesh: .generatePlane(width: doorWidth, height: doorHeight, cornerRadius: 0.06),
                    materials: [UnlitMaterial(color: UIColor(red: 1, green: 0.85, blue: 0.55, alpha: 0.05))])
    }

    /// A slim gold doorframe.
    private static func frame() -> Entity {
        let frame = Entity()
        var gold = PhysicallyBasedMaterial()
        gold.baseColor = .init(tint: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))
        gold.metallic = 1.0
        gold.roughness = 0.25
        gold.emissiveColor = .init(color: UIColor(red: 0.6, green: 0.42, blue: 0.15, alpha: 1))
        gold.emissiveIntensity = 0.6
        let bar: Float = 0.05
        let sides: [(SIMD3<Float>, SIMD3<Float>)] = [
            ([-doorWidth / 2 - bar / 2, doorHeight / 2, 0], [bar, doorHeight + bar, bar]),
            ([doorWidth / 2 + bar / 2, doorHeight / 2, 0], [bar, doorHeight + bar, bar]),
            ([0, doorHeight + bar / 2, 0], [doorWidth + bar * 2, bar, bar]),
        ]
        for (position, size) in sides {
            let piece = ModelEntity(mesh: .generateBox(size: size, cornerRadius: 0.01), materials: [gold])
            piece.position = position
            frame.addChild(piece)
        }
        RealityToolkit.castShadows(frame)
        return frame
    }
}

private struct PortalContainer: UIViewRepresentable {
    let model: MemoryPortalModel
    let memory: Memory

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        model.start(in: view, memory: memory)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
