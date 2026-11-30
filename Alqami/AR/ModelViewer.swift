import Combine
import Observation
import RealityKit
import SwiftUI

/// A 3D model on a turntable, rendered by RealityKit with studio lights. Drag to turn, pinch to zoom.
struct ModelViewer: View {
    /// Finds the model file on disk (downloading it if needed).
    let load: () async throws -> URL
    @Environment(AppSettings.self) private var settings
    @State private var viewer = TurntableModel()
    @State private var failure: String?
    @State private var loaded = false
    @State private var dragStart: SIMD2<Float>?
    @State private var zoomStart: Float?

    var body: some View {
        ZStack {
            TurntableContainer(model: viewer)
                .gesture(drag)
                .simultaneousGesture(zoom)
            if !loaded, failure == nil {
                ProgressView(settings.t("جارٍ تحميل النموذج…", "Loading the model…"))
                    .tint(Theme.gold)
            }
            if let failure {
                ContentUnavailableView(settings.t("لا يتوفر النموذج", "Model unavailable"),
                                       systemImage: "cube.transparent", description: Text(failure))
            }
        }
        .task {
            do {
                let url = try await load()
                let entity = try await Entity(contentsOf: url)
                viewer.show(entity)
                loaded = true
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                let start = dragStart ?? viewer.angles
                dragStart = start
                viewer.userTouched()
                viewer.angles = SIMD2(start.x + Float(value.translation.width) * 0.01,
                                      min(max(start.y + Float(value.translation.height) * 0.006, -0.6), 0.9))
            }
            .onEnded { _ in dragStart = nil }
    }

    private var zoom: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = zoomStart ?? viewer.zoom
                zoomStart = start
                viewer.zoom = min(max(start * Float(value.magnification), 0.5), 3)
            }
            .onEnded { _ in zoomStart = nil }
    }
}

@Observable
final class TurntableModel {
    /// Yaw and pitch in radians.
    var angles = SIMD2<Float>(0.5, 0.2) { didSet { apply() } }
    var zoom: Float = 1 { didSet { apply() } }

    @ObservationIgnored private let turntable = Entity()
    @ObservationIgnored private let camera = PerspectiveCamera()
    @ObservationIgnored private var spin: (any Cancellable)?
    /// Turns by itself until touched, unless the visitor asked iOS to reduce motion.
    @ObservationIgnored private var spinning = !UIAccessibility.isReduceMotionEnabled

    func attach(to view: ARView) {
        view.environment.background = .color(UIColor(red: 0.07, green: 0.06, blue: 0.045, alpha: 1))
        view.renderOptions.insert(.disableMotionBlur)
        // Image-based light: without an environment to reflect, metal (swords, vessels, gold) renders black.
        Task { [weak view] in
            if let studio = await Self.studioEnvironment(), let view {
                view.environment.lighting.resource = studio
                view.environment.lighting.intensityExponent = 1.2
            }
        }
        let anchor = AnchorEntity(world: .zero)
        anchor.addChild(turntable)
        camera.camera.fieldOfViewInDegrees = 35
        anchor.addChild(camera)

        // Studio lighting: a warm key light with shadows, a cool fill, and a rim light from behind.
        let key = DirectionalLight()
        key.light.intensity = 4_000
        key.light.color = UIColor(red: 1, green: 0.95, blue: 0.86, alpha: 1)
        key.shadow = DirectionalLightComponent.Shadow(maximumDistance: 3, depthBias: 1)
        key.look(at: .zero, from: [0.8, 1.6, 1.2], relativeTo: nil)
        let fill = PointLight()
        fill.light.intensity = 9_000
        fill.light.color = UIColor(red: 0.8, green: 0.88, blue: 1, alpha: 1)
        fill.position = [-1, 0.4, 0.8]
        let rim = SpotLight()
        rim.light.intensity = 30_000
        rim.look(at: [0, 0.15, 0], from: [0, 0.9, -1.2], relativeTo: nil)
        anchor.addChild(key)
        anchor.addChild(fill)
        anchor.addChild(rim)
        view.scene.addAnchor(anchor)
        apply()

        spin = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            guard let self, self.spinning else { return }
            self.angles.x += Float(event.deltaTime) * 0.25
        }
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
                light += 0.6 * exp(-pow((v - 0.48) / 0.05, 2)) // horizon band
                for center in [0.12, 0.45, 0.78] { // three softboxes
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

    func show(_ entity: Entity) {
        turntable.children.removeAll()
        turntable.addChild(RealityToolkit.holder(for: entity, sizing: .fit(0.42)))
        apply()
    }

    func userTouched() { spinning = false }

    private func apply() {
        turntable.orientation = simd_quatf(angle: angles.x, axis: [0, 1, 0])
        let distance = 0.95 / zoom
        let eye = SIMD3<Float>(0, 0.16 + sin(angles.y) * distance, cos(angles.y) * distance)
        camera.look(at: [0, 0.16, 0], from: eye, relativeTo: nil)
    }
}

private struct TurntableContainer: UIViewRepresentable {
    let model: TurntableModel

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        model.attach(to: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}
