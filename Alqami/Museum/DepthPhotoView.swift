import RealityKit
import SwiftUI
import UIKit

/// 3D depth mode: the object's photograph becomes a relief, its near parts standing out and its background set back,
/// from the on-device depth model (Depth Anything V2). Drag to turn it and see the depth; pinch to come closer.
struct DepthPhotoView: View {
    let artifact: Artifact
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var stage: Entity?
    @State private var failed = false
    @State private var depthStrength: Double = 0.5

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.16, green: 0.13, blue: 0.09), Color(red: 0.05, green: 0.045, blue: 0.035)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if let stage {
                OrbitViewer(stage: stage).ignoresSafeArea()
            } else if failed {
                ContentUnavailableView(settings.t("لا صورة لهذه القطعة", "No photo for this object"), systemImage: "photo")
            } else {
                ProgressView(settings.t("يقيس العمق…", "Measuring the depth…")).tint(Theme.gold)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(artifact.title.text(settings.language)).font(.headline).lineLimit(2)
                    Text(settings.t("وضع العمق ثلاثي الأبعاد: اسحب لتدير الصورة وترى عمقها.", "3D depth mode: drag to turn the photo and see its depth."))
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            HStack {
                Image(systemName: "square.3.layers.3d.down.right")
                Slider(value: $depthStrength, in: 0.1...1)
                    .onChange(of: depthStrength) { _, value in
                        stage?.children.first?.scale.z = Float(value) * 2
                    }
            }
            .environment(\.layoutDirection, .leftToRight)
            .glassPanel()
            .padding(Theme.Spacing.l)
            .accessibilityLabel(settings.t("قوة العمق", "Depth strength"))
        }
        .task { await build() }
        .statusBarHidden()
    }

    private func build() async {
        guard let url = artifact.imageURL, let (data, _) = try? await URLSession.shared.data(from: url),
              let prepared = await MemoryScene.prepare(photo: data) else {
            failed = true
            return
        }
        guard let relief = try? Self.relief(image: prepared.image, depth: prepared.depth) else {
            failed = true
            return
        }
        let root = Entity()
        relief.scale.z = Float(depthStrength) * 2
        root.addChild(relief)
        stage = root
    }

    /// The photo on a grid, each point set back by its depth (nearest at the front, normalised so any photo reads well),
    /// with the photo itself as its texture. Cells across a sharp depth jump are left out so edges stay clean.
    static func relief(image: CGImage, depth: MemoryScene.DepthGrid?) throws -> ModelEntity {
        let width = depth?.width ?? 160
        let height = depth?.height ?? max(2, 160 * image.height / max(image.width, 1))
        let aspect = Float(image.height) / Float(max(image.width, 1))
        let planeWidth: Float = 3.4
        let planeHeight = planeWidth * aspect
        // Depth normalised between the nearest and the 95th-percentile farthest point.
        var near: Float = 1, far: Float = 2
        if let depth {
            let sorted = depth.meters.sorted()
            near = sorted.first ?? 1
            far = max(sorted[min(sorted.count - 1, sorted.count * 95 / 100)], near + 0.01)
        }
        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var setBack: [Float] = []
        for row in 0..<height {
            for column in 0..<width {
                let u = Float(column) / Float(width - 1)
                let v = Float(row) / Float(height - 1)
                let d = depth.map { min($0.meters[row * width + column], far) } ?? near
                let back = (d - near) / (far - near) // 0 nearest … 1 farthest
                setBack.append(back)
                positions.append([(u - 0.5) * planeWidth, (0.5 - v) * planeHeight, -back * planeWidth * 0.35])
                uvs.append([u, 1 - v])
            }
        }
        var indices: [UInt32] = []
        for row in 0..<(height - 1) {
            for column in 0..<(width - 1) {
                let a = row * width + column, b = a + 1, c = a + width, d = c + 1
                for triangle in [(a, c, b), (b, c, d)] {
                    let values = [setBack[triangle.0], setBack[triangle.1], setBack[triangle.2]]
                    guard (values.max() ?? 0) - (values.min() ?? 0) < 0.18 else { continue }
                    indices += [UInt32(triangle.0), UInt32(triangle.1), UInt32(triangle.2)]
                }
            }
        }
        var descriptor = MeshDescriptor(name: "depth-photo")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)
        let mesh = try MeshResource.generate(from: [descriptor])
        let texture = try TextureResource.generate(from: image, options: .init(semantic: .color))
        var material = UnlitMaterial()
        material.color = .init(tint: .white, texture: .init(texture))
        material.faceCulling = .none
        return ModelEntity(mesh: mesh, materials: [material])
    }
}
