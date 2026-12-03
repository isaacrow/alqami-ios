import GameController
import RealityKit
import SwiftUI
import UIKit

/// A 3D model on a slowly turning stand, lit like a museum case. Drag to orbit, pinch to zoom.
///
/// Drawn with SwiftUI's RealityView and a virtual camera (as Daldal does), not a second ARView: an ARView kept alive
/// under an AR screen can leave that screen's camera picture black.
struct ModelViewer: View {
    /// True while an AR screen is open over this page: the viewer then takes itself out entirely. A RealityKit view
    /// left alive under an AR screen can leave that screen's camera black (Apple's open RealityKit bug, forum 786543).
    var paused = false
    /// Turns slowly by itself (until touched), as on a museum turntable.
    var spin = false
    /// Finds the model file on disk (downloading it if needed).
    let load: () async throws -> URL
    @Environment(AppSettings.self) private var settings
    @State private var stage: Entity?
    @State private var failure: String?

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.1), Color.black],
                           startPoint: .top, endPoint: .bottom)
            if paused || ARPresence.shared.open > 0 {
                Image(systemName: "arkit").font(.largeTitle).foregroundStyle(Theme.gold.opacity(0.5))
            } else if let stage {
                // A plain ARView without the camera, as Daldal's AR screens use ARView: the app has no RealityView at
                // all, because a RealityView used before an AR screen can leave its camera picture black (Apple's
                // open RealityKit bug, FB22536529).
                OrbitViewer(stage: stage, spin: spin)
            } else if let failure {
                ContentUnavailableView(settings.t("لا يتوفر النموذج", "Model unavailable"),
                                       systemImage: "cube.transparent", description: Text(failure))
            } else {
                ProgressView(settings.t("جارٍ تحميل النموذج…", "Loading the model…")).tint(Theme.gold)
            }
        }
        .task {
            do {
                let url = try await load()
                let model = try await Entity(contentsOf: url)
                stage = await ModelStage.make(for: model)
            } catch {
                failure = error.localizedDescription
            }
        }
    }
}

/// The model centred and sized for the orbit camera, with studio light and a reflection environment.
enum ModelStage {
    static func make(for model: Entity) async -> Entity {
        let stage = Entity()
        let bounds = model.visualBounds(relativeTo: nil)
        // Big enough to fill the frame from the orbit camera's default distance (Daldal's measure).
        let scale = 3.4 / max(bounds.extents.x, bounds.extents.y, bounds.extents.z, 0.001)
        model.scale *= SIMD3(repeating: scale)
        model.position = -bounds.center * scale
        let turntable = Entity()
        turntable.addChild(model)
        if !AccessibilityPrefs.comfort { turntable.components.set(SpinComponent()) }
        stage.addChild(turntable)

        // Key, fill and rim lights.
        let key = DirectionalLight()
        key.light.intensity = 3_000
        key.light.color = UIColor(red: 1, green: 0.95, blue: 0.86, alpha: 1)
        key.look(at: .zero, from: [1.5, 2, 2], relativeTo: nil)
        let fill = DirectionalLight()
        fill.light.intensity = 1_200
        fill.light.color = UIColor(red: 0.82, green: 0.88, blue: 1, alpha: 1)
        fill.look(at: .zero, from: [-2, 1, -1], relativeTo: nil)
        let rim = DirectionalLight()
        rim.light.intensity = 1_500
        rim.look(at: .zero, from: [0, 1.5, -2.5], relativeTo: nil)
        stage.addChild(key)
        stage.addChild(fill)
        stage.addChild(rim)

        // Image-based light, so metal (swords, vessels, gold) has something to reflect instead of rendering black.
        if let environment = await studioEnvironment() {
            stage.components.set(ImageBasedLightComponent(source: .single(environment), intensityExponent: 1.1))
            applyLightReceiver(model, light: stage)
        }
        SpinSystem.registerOnce()
        return stage
    }

    private static func applyLightReceiver(_ entity: Entity, light: Entity) {
        if entity.components.has(ModelComponent.self) {
            entity.components.set(ImageBasedLightReceiverComponent(imageBasedLight: light))
        }
        for child in entity.children { applyLightReceiver(child, light: light) }
    }

    /// A soft photo-studio sky made on the fly: warm softboxes above, a bright horizon band, a darker floor.
    private static func studioEnvironment() async -> EnvironmentResource? {
        let width = 512, height = 256
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            let v = Double(y) / Double(height - 1) // 0 at the zenith, 1 at the nadir
            for x in 0..<width {
                let u = Double(x) / Double(width)
                var light = v < 0.5 ? 0.55 + 0.35 * (1 - v * 2) : 0.18 + 0.25 * (1 - (v - 0.5) * 2)
                light += 0.6 * exp(-pow((v - 0.48) / 0.05, 2))
                for center in [0.12, 0.45, 0.78] {
                    let du = min(abs(u - center), 1 - abs(u - center))
                    light += 1.4 * exp(-pow(du / 0.06, 2) - pow((v - 0.25) / 0.08, 2))
                }
                let i = (y * width + x) * 4
                pixels[i] = UInt8(min(255, light * 255))
                pixels[i + 1] = UInt8(min(255, light * 238))
                pixels[i + 2] = UInt8(min(255, light * 215))
                pixels[i + 3] = 255
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return try? await EnvironmentResource(equirectangular: image)
    }
}

/// Slowly turns an entity around its vertical axis (from Daldal).
struct SpinComponent: Component {
    var radiansPerSecond: Float = 0.35
}

struct SpinSystem: System {
    static let query = EntityQuery(where: .has(SpinComponent.self))
    nonisolated(unsafe) private static var registered = false

    static func registerOnce() {
        guard !registered else { return }
        registerSystem()
        registered = true
    }

    init(scene: RealityKit.Scene) {}

    func update(context: SceneUpdateContext) {
        for entity in context.entities(matching: Self.query, updatingSystemWhen: .rendering) {
            guard let spin = entity.components[SpinComponent.self] else { continue }
            entity.orientation *= simd_quatf(angle: spin.radiansPerSecond * Float(context.deltaTime), axis: [0, 1, 0])
        }
    }
}

/// The 3D model filling the screen, for a closer look: the 3D inspector (real, clay, X-ray, taken apart, light).
struct FullScreenModel: View {
    let title: String
    let load: () async throws -> URL

    var body: some View {
        ModelInspectorView(title: title, load: load)
    }
}

/// The model on its stand, seen through an orbit camera: drag to turn around it, pinch to come closer, double-tap
/// to go back to the start.
struct OrbitViewer: UIViewRepresentable {
    let stage: Entity
    var spin = false

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(.clear)
        view.backgroundColor = .clear
        view.isOpaque = false
        let anchor = AnchorEntity(world: .zero)
        anchor.addChild(stage)
        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 50
        anchor.addChild(camera)
        view.scene.addAnchor(anchor)
        context.coordinator.camera = camera
        context.coordinator.place()
        view.addGestureRecognizer(UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:))))
        view.addGestureRecognizer(UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinch(_:))))
        let double = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.reset))
        double.numberOfTapsRequired = 2
        view.addGestureRecognizer(double)
        // One tap: the model springs up and settles, with a tap you feel.
        let single = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped))
        single.require(toFail: double)
        view.addGestureRecognizer(single)
        context.coordinator.stage = stage
        context.coordinator.spin = spin
        context.coordinator.startGamepad()
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.stopGamepad()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject {
        weak var camera: PerspectiveCamera?
        weak var stage: Entity?

        @objc func tapped() {
            guard let stage else { return }
            touched = CACurrentMediaTime()
            RealityTouch.bounce(stage)
        }
        private var yaw: Float = 0.5
        private var pitch: Float = 0.25
        private var distance: Float = 6.2
        private var startDistance: Float = 6.2

        func place() {
            let position = SIMD3(distance * sin(yaw) * cos(pitch), distance * sin(pitch), distance * cos(yaw) * cos(pitch))
            camera?.look(at: .zero, from: position, relativeTo: nil)
        }

        @objc func pan(_ recognizer: UIPanGestureRecognizer) {
            touched = CACurrentMediaTime()
            let delta = recognizer.translation(in: recognizer.view)
            recognizer.setTranslation(.zero, in: recognizer.view)
            yaw -= Float(delta.x) * 0.01
            pitch = min(max(pitch + Float(delta.y) * 0.008, -1.2), 1.2)
            place()
        }

        @objc func pinch(_ recognizer: UIPinchGestureRecognizer) {
            if recognizer.state == .began { startDistance = distance }
            distance = min(max(startDistance / Float(recognizer.scale), 2.5), 16)
            place()
        }

        private var link: CADisplayLink?
        var spin = false
        private var touched: CFTimeInterval = 0

        /// A game controller (PlayStation, Xbox, MFi): left stick turns round the model, right stick or the
        /// triggers come closer and go back, A goes back to the start.
        func startGamepad() {
            let link = CADisplayLink(target: self, selector: #selector(pollGamepad))
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        func stopGamepad() {
            link?.invalidate()
            link = nil
        }

        @objc private func pollGamepad() {
            // The turntable: a slow turn, paused for a few seconds after a touch.
            if spin, CACurrentMediaTime() - touched > 3 {
                yaw += 0.004
                place()
            }
            guard let pad = GCController.current?.extendedGamepad else { return }
            touched = CACurrentMediaTime()
            let stick = pad.leftThumbstick
            let zoom = pad.rightThumbstick.yAxis.value + pad.leftTrigger.value - pad.rightTrigger.value
            if pad.buttonA.isPressed { reset(); return }
            guard abs(stick.xAxis.value) > 0.08 || abs(stick.yAxis.value) > 0.08 || abs(zoom) > 0.08 else { return }
            yaw -= stick.xAxis.value * 0.04
            pitch = min(max(pitch + stick.yAxis.value * 0.03, -1.2), 1.2)
            distance = min(max(distance * (1 + zoom * 0.02), 2.5), 16)
            place()
        }

        @objc func reset() {
            yaw = 0.5
            pitch = 0.25
            distance = 6.2
            place()
        }
    }
}
