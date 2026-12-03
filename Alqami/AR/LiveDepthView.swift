import ARKit
import CoreImage
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Live 3D depth: the camera's view with the real world's depth shown live (gold near, deep blue far), from the
/// LiDAR depth sensor (iPhone Pro). Tap "Capture in 3D" and what you see freezes into a real 3D model of the scene,
/// standing exactly where things are: walk around it. Without LiDAR the capture uses the on-device depth model.
struct LiveDepthView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = LiveDepthModel()
    @State private var blend = 0.55

    var body: some View {
        ZStack {
            DepthContainer(model: model).arSurface()
            if let depth = model.depthImage {
                GeometryReader { geometry in
                    Image(uiImage: depth)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                }
                .ignoresSafeArea()
                .opacity(blend)
                .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("العمق الحي ثلاثي الأبعاد", "Live 3D depth")).font(.headline)
                    Text(model.hasLiDAR
                         ? settings.t("ذهبي قريب، أزرق بعيد. التقط لتجمّد المشهد مجسماً وتتجوّل حوله.", "Gold is near, blue is far. Capture to freeze the scene in 3D and walk around it.")
                         : settings.t("هذا الجهاز بلا LiDAR: الالتقاط يقدّر العمق بنموذج على الجهاز.", "No LiDAR on this iPhone: capturing estimates depth with an on-device model."))
                        .font(.caption).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                if model.hasLiDAR {
                    HStack {
                        Image(systemName: "camera")
                        Slider(value: $blend, in: 0...1).tint(Theme.gold)
                        Image(systemName: "square.3.layers.3d")
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .glassPanel()
                }
                HStack(spacing: Theme.Spacing.m) {
                    Button { Task { await model.capture() } } label: {
                        Label(model.capturing ? settings.t("يلتقط…", "Capturing…") : settings.t("التقط بالأبعاد الثلاثة", "Capture in 3D"),
                              systemImage: "cube.transparent")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
                    .controlSize(.large)
                    .disabled(model.capturing)
                    if model.captures > 0 {
                        GlassIconButton(systemImage: "trash", label: settings.t("أزل الالتقاطات", "Remove captures")) { model.clear() }
                    }
                }
            }
            .padding(Theme.Spacing.l)
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }
}

@Observable
final class LiveDepthModel: NSObject, ARSessionDelegate {
    private(set) var depthImage: UIImage?
    private(set) var capturing = false
    private(set) var captures = 0
    let hasLiDAR = ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var anchors: [AnchorEntity] = []
    @ObservationIgnored private let painter = DepthPainter()

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        if hasLiDAR { config.frameSemantics.insert(.smoothedSceneDepth) }
        view.session.delegate = self
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
    }

    func stop() { view?.session.pause() }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard let depth = (frame.smoothedSceneDepth ?? frame.sceneDepth)?.depthMap else { return }
        painter.paint(UncheckedBuffer(buffer: depth), at: frame.timestamp) { [weak self] picture in
            Task { @MainActor in self?.depthImage = picture }
        }
    }

    func clear() {
        anchors.forEach { $0.removeFromParent() }
        anchors = []
        captures = 0
    }

    /// Freezes what the camera sees into a 3D mesh in the room: every depth point unprojected through the camera's
    /// lens to where it really is, textured with the camera picture.
    func capture() async {
        guard let view, let frame = view.session.currentFrame else { return }
        capturing = true
        defer { capturing = false }
        let camera = frame.camera
        let ciImage = CIImage(cvPixelBuffer: frame.capturedImage)
        let context = CIContext()
        guard let picture = context.createCGImage(ciImage, from: ciImage.extent) else { return }
        let imageSize = CGSize(width: CVPixelBufferGetWidth(frame.capturedImage), height: CVPixelBufferGetHeight(frame.capturedImage))

        // Depth: LiDAR in metres, else the on-device model's estimate (relative, spread over 0.6–5 m).
        var grid: (values: [Float], width: Int, height: Int)?
        if let map = (frame.smoothedSceneDepth ?? frame.sceneDepth)?.depthMap {
            grid = Self.read(map)
        } else if let data = UIImage(cgImage: picture).jpegData(compressionQuality: 0.9),
                  let prepared = await MemoryScene.prepare(photo: data), let depth = prepared.depth {
            let values = depth.meters.map { min(max($0 * 0.35, 0.6), 5) }
            grid = (values, depth.width, depth.height)
        }
        guard let grid, let entity = try? Self.mesh(grid: grid, picture: picture, imageSize: imageSize,
                                                     intrinsics: camera.intrinsics, transform: camera.transform) else { return }
        let anchor = AnchorEntity(world: .zero)
        anchor.addChild(entity)
        view.scene.addAnchor(anchor)
        anchors.append(anchor)
        captures += 1
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AccessibilityPrefs.describe(ar: "التُقط المشهد مجسماً. تجوّل حوله.", en: "The scene is captured in 3D. Walk around it.")
    }

    private static func read(_ map: CVPixelBuffer) -> (values: [Float], width: Int, height: Int) {
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        let width = CVPixelBufferGetWidth(map), height = CVPixelBufferGetHeight(map)
        let row = CVPixelBufferGetBytesPerRow(map)
        var values = [Float](repeating: 0, count: width * height)
        if let base = CVPixelBufferGetBaseAddress(map) {
            for y in 0..<height {
                let line = base.advanced(by: y * row).assumingMemoryBound(to: Float32.self)
                for x in 0..<width { values[y * width + x] = line[x] }
            }
        }
        return (values, width, height)
    }

    /// A grid over the depth map: each point goes through the camera's lens model to its place in the room.
    private static func mesh(grid: (values: [Float], width: Int, height: Int), picture: CGImage, imageSize: CGSize,
                             intrinsics: simd_float3x3, transform: simd_float4x4) throws -> ModelEntity {
        let step = max(1, grid.width / 160)
        let columns = grid.width / step, rows = grid.height / step
        // The lens, scaled from the camera picture's resolution down to the depth map's.
        let sx = Float(grid.width) / Float(imageSize.width), sy = Float(grid.height) / Float(imageSize.height)
        let fx = intrinsics[0][0] * sx, fy = intrinsics[1][1] * sy
        let cx = intrinsics[2][0] * sx, cy = intrinsics[2][1] * sy
        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var depths: [Float] = []
        for r in 0..<rows {
            for c in 0..<columns {
                let x = c * step, y = r * step
                let d = grid.values[y * grid.width + x]
                depths.append(d)
                let local = SIMD4<Float>((Float(x) - cx) / fx * d, -(Float(y) - cy) / fy * d, -d, 1)
                let world = transform * local
                positions.append(SIMD3(world.x, world.y, world.z))
                uvs.append([Float(x) / Float(grid.width - 1), 1 - Float(y) / Float(grid.height - 1)])
            }
        }
        var indices: [UInt32] = []
        for r in 0..<(rows - 1) {
            for c in 0..<(columns - 1) {
                let a = r * columns + c, b = a + 1, cc = a + columns, d = cc + 1
                for triangle in [(a, cc, b), (b, cc, d)] {
                    let values = [depths[triangle.0], depths[triangle.1], depths[triangle.2]]
                    guard let near = values.min(), let far = values.max(), near > 0.1, far / near < 1.12 else { continue }
                    indices += [UInt32(triangle.0), UInt32(triangle.1), UInt32(triangle.2)]
                }
            }
        }
        var descriptor = MeshDescriptor(name: "capture")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)
        let mesh = try MeshResource.generate(from: [descriptor])
        let texture = try TextureResource.generate(from: picture, options: .init(semantic: .color))
        var material = UnlitMaterial()
        material.color = .init(tint: .white, texture: .init(texture))
        material.faceCulling = .none
        return ModelEntity(mesh: mesh, materials: [material])
    }
}

/// The LiDAR depth as a picture, about 10 times a second, upright for a portrait screen: gold near, blue far (0–5 m).
nonisolated final class DepthPainter: @unchecked Sendable {
    private let queue = DispatchQueue(label: "net.alqami.depth-painter", qos: .userInitiated)
    private let lock = NSLock()
    private var busy = false
    private var last: TimeInterval = 0

    func paint(_ map: UncheckedBuffer, at time: TimeInterval, done: @escaping @Sendable (UIImage) -> Void) {
        let go = lock.withLock { () -> Bool in
            guard !busy, time - last >= 0.1 else { return false }
            busy = true
            last = time
            return true
        }
        guard go else { return }
        queue.async { [self] in
            defer { lock.withLock { busy = false } }
            let buffer = map.buffer
            CVPixelBufferLockBaseAddress(buffer, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
            let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
            let row = CVPixelBufferGetBytesPerRow(buffer)
            guard let base = CVPixelBufferGetBaseAddress(buffer) else { return }
            var pixels = [UInt8](repeating: 255, count: width * height * 4)
            for y in 0..<height {
                let line = base.advanced(by: y * row).assumingMemoryBound(to: Float32.self)
                for x in 0..<width {
                    let t = max(0, min(1, line[x] / 5)) // 0 near … 1 far
                    let i = (y * width + x) * 4
                    // Gold (0.95, 0.75, 0.35) to deep blue (0.1, 0.2, 0.55).
                    pixels[i] = UInt8((0.95 - 0.85 * t) * 255)
                    pixels[i + 1] = UInt8((0.75 - 0.55 * t) * 255)
                    pixels[i + 2] = UInt8((0.35 + 0.2 * t) * 255)
                }
            }
            guard let provider = CGDataProvider(data: Data(pixels) as CFData),
                  let cg = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                                   space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                   provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
            else { return }
            // The sensor's picture is landscape; turned right for a portrait screen.
            done(UIImage(cgImage: cg, scale: 1, orientation: .right))
        }
    }
}

private struct DepthContainer: UIViewRepresentable {
    let model: LiveDepthModel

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
