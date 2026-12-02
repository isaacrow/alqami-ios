import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// "Walk into a memory", as in the Vision Pro demos made with Apple's SHARP: the photo pours out of the phone as a
/// stream of soft splats and settles in front of you as a deep 3D window whose edges crumble into the room. Pinch
/// (in the air, or spread two fingers on the screen), tap "Step inside", or simply walk into it, and it grows to life
/// size around you, with the photo's camera where your eyes are. Then walk around inside the moment.
///
/// Hands (Vision) or fingers: move sideways to turn it, up and down to resize the window (inside: to bring the memory
/// nearer); a quick pinch steps in or out.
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
                .gesture(screenDrag)
                .simultaneousGesture(screenZoom)
            HandIndicator(hand: model.hands.hand)
            if model.flash {
                Color(red: 1, green: 0.9, blue: 0.7).opacity(0.35).ignoresSafeArea().allowsHitTesting(false).transition(.opacity)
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
                if model.status == .window {
                    Button { model.stepInside() } label: {
                        Label(settings.t("ادخل الذكرى", "Step inside"), systemImage: "figure.walk").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                }
                if model.status == .inside {
                    Button { model.stepOut() } label: {
                        Label(settings.t("اخرج", "Step out"), systemImage: "arrow.down.right.and.arrow.up.left").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    GlassIconButton(systemImage: model.dustOn ? "sparkles" : "sparkles.slash",
                                    label: settings.t("الغبار المضيء", "Floating dust")) { model.dustOn.toggle() }
                }
                if model.status == .window || model.status == .inside {
                    GlassIconButton(systemImage: "arrow.counterclockwise", label: settings.t("أعدها أمامي", "Bring it back in front")) { model.resetPose() }
                }
            }
            .padding(Theme.Spacing.xl)
        }
        .animation(.smooth, value: model.status)
        .animation(.easeOut(duration: 0.4), value: model.flash)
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
            .onEnded { value in
                zoomStart = 1
                // A wide spread of the fingers pulls you in, like the reel's pinch.
                if value.magnification > 2.2 { model.stepInside() }
            }
    }

    private var statusText: String {
        switch model.status {
        case .building: return settings.t("تحويل الصورة إلى مشهد ثلاثي الأبعاد عميق…", "Turning the photo into a deep 3D scene…")
        case .arriving: return settings.t("الذكرى تخرج من هاتفك…", "The memory is pouring out of your phone…")
        case .window:
            return settings.t("امشِ نحوها لتدخل، أو اقرص في الهواء. حرّك يدك لتديرها أو تكبّرها.",
                              "Walk into it to enter, or pinch in the air. Move your hand to turn or enlarge it.")
        case .growing: return settings.t("…", "…")
        case .inside:
            return settings.t("أنت داخل الذكرى بحجمها الحقيقي. تجوّل فيها. قرصة سريعة للخروج.",
                              "You're inside the memory at life size. Walk around in it. A quick pinch steps out.")
        case .failed(let reason): return reason
        }
    }
}

@Observable
final class MemoryPortalModel {
    enum Status: Equatable { case building, arriving, window, growing, inside, failed(String) }

    private(set) var status: Status = .building
    private(set) var source: MemoryScene.Source?
    private(set) var cameraStuck = false
    private(set) var flash = false
    var dustOn = true { didSet { dust?.isEnabled = dustOn && status == .inside } }
    let hands = HandGestures()

    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private let anchor = AnchorEntity(world: .zero)
    /// What moves: the window in front of you, or the whole memory around you.
    @ObservationIgnored private let stage = Entity()
    @ObservationIgnored private var splats: ModelEntity?
    @ObservationIgnored private var material: CustomMaterial?
    @ObservationIgnored private var dust: Entity?
    @ObservationIgnored private var update: (any Cancellable)?
    @ObservationIgnored private let handDelegate = HandSessionDelegate()
    @ObservationIgnored private var progress: Float = 0
    @ObservationIgnored private var typicalDepth: Float = 4
    @ObservationIgnored private var windowScale: Float = 0.25
    @ObservationIgnored private var lastLocalZ: Float?

    func start(in view: ARView, memory: Memory) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        self.config = config
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
        anchor.addChild(stage)
        stage.isEnabled = false
        view.scene.addAnchor(anchor)
        update = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.everyFrame(Float(event.deltaTime))
        }
        handDelegate.onHand = { [weak self] reading in self?.hands.handle(reading) }
        handDelegate.attach(to: view.session)
        hands.onDrag = { [weak self] delta in self?.adjust(CGVector(dx: delta.dx, dy: delta.dy)) }
        hands.onTap = { [weak self] in
            guard let self else { return }
            if status == .window { stepInside() } else if status == .inside { stepOut() }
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

    // MARK: Building

    private func build(_ memory: Memory) async {
        do {
            let data = try Data(contentsOf: memory.url, options: .mappedIfSafe)
            let content = Entity()
            let shaders = SplatRenderer.material() != nil
            var cloud: SplatCloud?
            if memory.isSplats {
                let scene = try GaussianSplats.read(data)
                source = .splats
                if shaders {
                    cloud = await Task.detached { SplatCloud.from(scene) }.value
                } else {
                    content.addChild(Self.lowered(try await MemoryScene.splatEntity(scene)))
                }
            } else {
                guard let prepared = await MemoryScene.prepare(photo: data) else {
                    status = .failed("This photo couldn't be opened.")
                    return
                }
                source = prepared.source
                if shaders {
                    let width = prepared.depth?.width ?? MemoryScene.gridWidth
                    let height = prepared.depth?.height
                        ?? max(2, Int(Float(MemoryScene.gridWidth) * Float(prepared.image.height) / Float(prepared.image.width)))
                    // No depth at all: a screen 4 m away, curved like a cinema (still splats, so its edges crumble too).
                    let meters = prepared.depth?.meters ?? (0..<(width * height)).map { index in
                        let u = Float(index % width) / Float(width - 1)
                        return 4 - 0.8 * pow(abs(u - 0.5) * 2, 2)
                    }
                    let pixels = SplatRenderer.pixels(of: prepared.image, width: width, height: height)
                    let fieldOfView = MemoryScene.fieldOfView
                    cloud = await Task.detached {
                        SplatCloud.fromPhoto(pixels: pixels, depth: meters, width: width, height: height, fieldOfView: fieldOfView)
                    }.value
                } else {
                    content.addChild(Self.lowered(try await MemoryScene.reliefEntity(image: prepared.image, depth: prepared.depth)))
                }
            }

            if let cloud, let material = SplatRenderer.material(progress: AccessibilityPrefs.comfort ? 1 : 0) {
                let entity = try SplatRenderer.entity(cloud, material: material)
                content.addChild(entity)
                splats = entity
                self.material = material
                typicalDepth = max(cloud.typicalDepth, 1)
            }
            let dust = Self.lowered(MemoryScene.dust())
            dust.isEnabled = false
            content.addChild(dust)
            self.dust = dust
            stage.addChild(content)
            await arrive()
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    /// The older relief and splat meshes put the photo's camera 1.3 m up; the splat cloud has it at the origin.
    private static func lowered(_ entity: Entity) -> Entity {
        let holder = Entity()
        entity.position.y -= 1.3
        holder.addChild(entity)
        return holder
    }

    /// The memory pours out of the phone and settles in front of the visitor.
    private func arrive() async {
        guard let view else { return }
        for _ in 0..<40 where view.session.currentFrame == nil {
            try? await Task.sleep(for: .milliseconds(150))
        }
        windowScale = 1.1 / typicalDepth
        stage.setTransformMatrix(windowPose().matrix, relativeTo: nil)
        stage.isEnabled = true
        // Where the splats fly out from: the phone itself, a little below the eye.
        let phone = view.cameraTransform.translation + SIMD3(0, -0.12, 0)
        let origin = stage.convert(position: phone, from: nil)
        let comfort = AccessibilityPrefs.comfort
        material?.custom.value = SIMD4(comfort ? 1 : 0, origin.x, origin.y, origin.z)
        applyMaterial()
        progress = comfort ? 1 : 0
        status = comfort ? .window : .arriving
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        AccessibilityPrefs.describe(ar: "خرجت الذكرى أمامك. امشِ نحوها لتدخلها.", en: "The memory is in front of you. Walk into it to enter.")
    }

    /// Just ahead, a little low, at window size, facing the way the visitor looks.
    private func windowPose() -> Transform {
        guard let view else { return Transform() }
        let camera = view.cameraTransform
        let yaw = Self.yaw(of: camera)
        let forward = SIMD3<Float>(-sin(yaw), 0, -cos(yaw))
        return Transform(scale: SIMD3(repeating: windowScale), rotation: simd_quatf(angle: yaw, axis: [0, 1, 0]),
                         translation: camera.translation + forward * 0.35 + SIMD3(0, -0.06, 0))
    }

    /// Life size, the photo's camera at the visitor's eyes, looking the way they look.
    private func lifePose() -> Transform {
        guard let view else { return Transform() }
        let camera = view.cameraTransform
        return Transform(scale: .one, rotation: simd_quatf(angle: Self.yaw(of: camera), axis: [0, 1, 0]), translation: camera.translation)
    }

    /// The camera's heading (it looks down its own -z).
    private static func yaw(of camera: Transform) -> Float {
        let back = camera.matrix.columns.2
        return atan2(back.x, back.z)
    }

    private func applyMaterial() {
        guard let material else { return }
        splats?.model?.materials = [material]
    }

    // MARK: Stepping in and out

    func stepInside() {
        guard status == .window else { return }
        status = .growing
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AccessibilityPrefs.describe(ar: "أنت داخل الذكرى الآن.", en: "You're inside the memory now.")
        let duration: TimeInterval = AccessibilityPrefs.comfort ? 0.6 : 1.8
        stage.move(to: lifePose(), relativeTo: nil, duration: duration, timingFunction: .easeInOut)
        Task {
            try? await Task.sleep(for: .seconds(duration * 0.85))
            flash = true
            status = .inside
            dust?.isEnabled = dustOn && !AccessibilityPrefs.comfort
            try? await Task.sleep(for: .milliseconds(300))
            flash = false
        }
    }

    func stepOut() {
        guard status == .inside else { return }
        status = .growing
        dust?.isEnabled = false
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let duration: TimeInterval = AccessibilityPrefs.comfort ? 0.5 : 1.2
        stage.move(to: windowPose(), relativeTo: nil, duration: duration, timingFunction: .easeInOut)
        Task {
            try? await Task.sleep(for: .seconds(duration))
            lastLocalZ = nil
            status = .window
        }
    }

    func resetPose() {
        switch status {
        case .window: stage.move(to: windowPose(), relativeTo: nil, duration: 0.6, timingFunction: .easeInOut)
        case .inside: stage.move(to: lifePose(), relativeTo: nil, duration: 0.6, timingFunction: .easeInOut)
        default: break
        }
    }

    // MARK: Hands and fingers

    /// Sideways turns the memory; up and down resizes the window, or, inside, brings the memory nearer or farther.
    func adjust(_ delta: CGVector) {
        guard status == .window || status == .inside else { return }
        stage.orientation = simd_quatf(angle: Float(delta.dx) * 4, axis: [0, 1, 0]) * stage.orientation
        if status == .inside {
            let forward = stage.orientation.act([0, 0, 1])
            stage.position += forward * Float(delta.dy) * 6
        } else {
            resize(by: Float(1 - delta.dy * 2))
        }
    }

    func resize(by factor: Float) {
        guard status == .window else { return }
        windowScale = min(max(windowScale * factor, 0.02), 0.8)
        stage.scale = SIMD3(repeating: windowScale)
    }

    // MARK: Every frame

    private func everyFrame(_ delta: Float) {
        guard let view else { return }
        if status == .arriving {
            progress = min(1, progress + delta / 2.6)
            material?.custom.value.x = progress
            applyMaterial()
            if progress >= 1 { status = .window }
        }
        if status == .window {
            // Walking into the window takes you inside, like stepping into the photo.
            let local = stage.convert(position: view.cameraTransform.translation, from: nil)
            let threshold = -0.25 * typicalDepth
            let inFront = abs(local.x) < typicalDepth * 0.6 && abs(local.y) < typicalDepth * 0.5
            if inFront, let lastLocalZ, lastLocalZ > threshold, local.z <= threshold { stepInside() }
            lastLocalZ = local.z
        }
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
