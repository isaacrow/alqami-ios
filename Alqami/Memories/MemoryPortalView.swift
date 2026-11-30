import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// "Step back into the moment": the memory opens as a doorway standing in your room (a RealityKit portal), its
/// 3D scene visible only through it. Walk through the doorway — or tap Step inside — and the photo bursts into
/// gold particles as the world of the memory surrounds you.
struct MemoryPortalView: View {
    let memory: Memory
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = MemoryPortalModel()

    var body: some View {
        ZStack {
            PortalContainer(model: model, memory: memory)
                .ignoresSafeArea()
                .onTapGesture(coordinateSpace: .local) { point in model.place(at: point) }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(memory.title).font(.headline)
                    Text(statusText).font(.caption)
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
            HStack {
                if model.status == .portal {
                    Button(settings.t("ادخل", "Step inside"), systemImage: "figure.walk") { model.stepInside() }
                        .buttonStyle(.glassProminent)
                }
                if model.status == .inside {
                    Button(settings.t("اخرج", "Step out"), systemImage: "door.left.hand.open") { model.stepOut() }
                        .buttonStyle(.glass)
                }
            }
            .padding(Theme.Spacing.xl)
        }
        .onDisappear { model.stop() }
        .overlay { if model.cameraStuck { CameraStuckBanner { model.retryCamera() } } }
        .statusBarHidden()
    }

    private var statusText: String {
        switch model.status {
        case .building: settings.t("تحويل الصورة إلى مشهد ثلاثي الأبعاد…", "Turning the photo into a 3D scene…")
        case .aim: settings.t("وجّه الكاميرا نحو الأرض واضغط لفتح الباب.", "Point at the floor and tap to open the doorway.")
        case .portal: settings.t("انظر عبر الباب، أو امشِ خلاله.", "Look through the doorway, or walk through it.")
        case .inside: settings.t("أنت داخل الذكرى. تجوّل.", "You're inside the memory. Look around.")
        case .failed(let reason): reason
        }
    }
}

@Observable
final class MemoryPortalModel {
    enum Status: Equatable { case building, aim, portal, inside, failed(String) }

    private(set) var status: Status = .building
    private(set) var source: MemoryScene.Source?
    private(set) var cameraStuck = false
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var scene: Entity?
    @ObservationIgnored private var photo: CGImage?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private let world = Entity()
    @ObservationIgnored private var portal: ModelEntity?
    @ObservationIgnored private var update: (any Cancellable)?
    @ObservationIgnored private var lastSide: Float?

    static let doorWidth: Float = 1.3
    static let doorHeight: Float = 2.1

    func start(in view: ARView, memory: Memory) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        self.config = config
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
        world.components.set(WorldComponent())
        update = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.checkWalkThrough() }
        Task { await build(memory) }
    }

    /// "Try again" after the camera failed to start.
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
            if memory.isSplats {
                let splats = try GaussianSplats.read(data)
                scene = try await MemoryScene.splatEntity(splats)
                source = .splats
            } else {
                guard let prepared = await MemoryScene.prepare(photo: data) else {
                    status = .failed("This photo couldn't be opened.")
                    return
                }
                photo = prepared.image
                scene = try await MemoryScene.reliefEntity(image: prepared.image, depth: prepared.depth)
                source = prepared.source
            }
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
        let facing = simd_quatf(angle: atan2(camera.x - here.x, camera.z - here.z), axis: [0, 1, 0])
        let door = Entity()
        door.orientation = facing
        anchor.addChild(door)

        world.children.removeAll()
        world.addChild(scene)
        door.addChild(world)

        let portal = ModelEntity(mesh: .generatePlane(width: Self.doorWidth, height: Self.doorHeight, cornerRadius: 0.06),
                                 materials: [PortalMaterial()])
        portal.position = [0, Self.doorHeight / 2, 0]
        portal.components.set(PortalComponent(target: world))
        door.addChild(portal)
        door.addChild(Self.frame())
        self.portal = portal

        view.scene.addAnchor(anchor)
        self.anchor = anchor
        lastSide = nil
        status = .portal
        burst(at: portal, count: 600)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    /// Takes away the doorway so the memory fills the room around the visitor.
    func stepInside() {
        guard let portal, let door = portal.parent, let scene else { return }
        burst(at: portal, count: 4_000)
        portal.isEnabled = false
        scene.removeFromParent()
        door.addChild(scene) // out of the portal's world: now visible everywhere
        status = .inside
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    func stepOut() {
        guard let portal, let scene else { return }
        scene.removeFromParent()
        world.addChild(scene)
        portal.isEnabled = true
        status = .portal
    }

    /// Walking through the doorway opens the memory, like stepping through a real door.
    private func checkWalkThrough() {
        guard status == .portal, let view, let portal else { return }
        let local = portal.convert(position: view.cameraTransform.translation, from: nil)
        let within = abs(local.x) < Self.doorWidth / 2 && abs(local.y) < Self.doorHeight / 2
        defer { lastSide = local.z }
        if within, let lastSide, lastSide > 0, local.z <= 0 { stepInside() }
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
        entity.addChild(emitter)
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            emitter.components[ParticleEmitterComponent.self]?.isEmitting = false
            try? await Task.sleep(for: .seconds(2))
            emitter.removeFromParent()
        }
    }

    /// A slim gold doorframe.
    private static func frame() -> Entity {
        let frame = Entity()
        var gold = PhysicallyBasedMaterial()
        gold.baseColor = .init(tint: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))
        gold.metallic = 1.0
        gold.roughness = 0.25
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
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        model.start(in: view, memory: memory)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
    }
}
