import CoreGraphics
import Foundation
import Metal
import RealityKit
import simd

/// A memory as a cloud of soft round splats, like a SHARP Gaussian-splat scene: made from any photo and its depth
/// (one splat per depth cell, plus a hidden layer behind every edge so walking around never shows holes), or read
/// from a SHARP `.ply`. The photo's camera is at the origin, looking down -z, at eye height.
nonisolated struct SplatCloud: Sendable {
    var centers: [SIMD3<Float>] = []
    /// Linear colour and opacity.
    var colors: [SIMD4<Float>] = []
    var radii: [Float] = []
    /// When each splat arrives (0...0.6): the nearest first.
    var delays: [Float] = []
    /// How deep the scene goes, for sizing the window view.
    var typicalDepth: Float = 4

    var count: Int { centers.count }

    private struct Random {
        var state: UInt64
        mutating func next() -> Float {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Float(state >> 40) / Float(1 << 24)
        }
    }

    private static func linear(_ value: UInt8) -> Float {
        let c = Float(value) / 255
        return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    /// Splats from a photo's pixels (RGBA8, `width` × `height`, rows from the top) and its depth in metres on the same grid.
    static func fromPhoto(pixels: [UInt8], depth: [Float], width: Int, height: Int, fieldOfView: Float) -> SplatCloud {
        var cloud = SplatCloud()
        let tanX = tan(fieldOfView / 2)
        let aspect = Float(height) / Float(width)
        let footprint = 2 * tanX / Float(width) // metres per cell at one metre away
        var random = Random(state: 0x5EED_A1CA)
        cloud.centers.reserveCapacity(width * height * 11 / 10)

        func color(_ index: Int) -> SIMD4<Float> {
            SIMD4(linear(pixels[index * 4]), linear(pixels[index * 4 + 1]), linear(pixels[index * 4 + 2]), 1)
        }
        let sorted = depth.sorted()
        let farthest = sorted.last ?? 10
        cloud.typicalDepth = sorted[min(sorted.count - 1, sorted.count * 7 / 10)]

        func add(u: Float, v: Float, d: Float, color: SIMD4<Float>, size: Float) {
            let position = SIMD3((u - 0.5) * 2 * tanX * d, (0.5 - v) * 2 * tanX * aspect * d, -d)
            cloud.centers.append(position)
            cloud.colors.append(color)
            cloud.radii.append(d * footprint * size)
            let nearness = min(1, d / max(farthest, 0.1))
            cloud.delays.append(min(0.6, nearness * 0.38 + random.next() * 0.22))
        }

        for row in 0..<height {
            for column in 0..<width {
                let index = row * width + column
                let d = depth[index]
                var u = (Float(column) + 0.5) / Float(width)
                var v = (Float(row) + 0.5) / Float(height)
                // Crumbling edges: near the photo's border, splats thin out at random, so the scene dissolves into
                // the room instead of ending in a rectangle.
                let edge = min(u, 1 - u, v, 1 - v)
                if edge < 0.08, random.next() > pow(edge / 0.08, 0.8) { continue }
                u += (random.next() - 0.5) / Float(width) * 0.7
                v += (random.next() - 0.5) / Float(height) * 0.7
                let sky = d >= 30
                add(u: u, v: v, d: d, color: color(index), size: sky ? 1.8 : 1.5)
            }
        }

        // The hidden layer: behind every foreground edge, the background carried on, coloured by the farthest
        // neighbour, so stepping sideways reveals more scene instead of a hole.
        let reach = 5
        for row in stride(from: 0, to: height, by: 2) {
            for column in stride(from: 0, to: width, by: 2) {
                let index = row * width + column
                let d = depth[index]
                var far = d, farIndex = index
                for dy in stride(from: -reach, through: reach, by: 2) {
                    for dx in stride(from: -reach, through: reach, by: 2) {
                        let x = column + dx, y = row + dy
                        guard x >= 0, y >= 0, x < width, y < height else { continue }
                        let other = depth[y * width + x]
                        if other > far { far = other; farIndex = y * width + x }
                    }
                }
                guard far > d * 1.25 else { continue }
                let u = (Float(column) + 0.5) / Float(width)
                let v = (Float(row) + 0.5) / Float(height)
                add(u: u, v: v, d: far * 0.98, color: color(farIndex), size: 2.6)
            }
        }
        return cloud
    }

    /// Splats from a SHARP `.ply`.
    static func from(_ scene: GaussianSplats) -> SplatCloud {
        var cloud = SplatCloud()
        var random = Random(state: 0xA1CA_5EED)
        let depths = scene.splats.map { -$0.position.z }.sorted()
        cloud.typicalDepth = depths.isEmpty ? 4 : depths[depths.count * 7 / 10]
        let farthest = max(depths.last ?? 10, 0.1)
        for splat in scene.splats {
            cloud.centers.append(splat.position)
            let c = splat.color
            func lin(_ x: Float) -> Float { let x = min(max(x, 0), 1); return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
            cloud.colors.append(SIMD4(lin(c.x), lin(c.y), lin(c.z), min(1, splat.opacity * 1.2)))
            cloud.radii.append(splat.radius * 1.4)
            cloud.delays.append(min(0.6, (-splat.position.z / farthest) * 0.38 + random.next() * 0.22))
        }
        return cloud
    }
}

/// Draws a splat cloud with the Metal shaders in SplatShaders.metal.
enum SplatRenderer {
    /// Four vertices per splat, all at its centre. uv0: the corner (-1...1). uv1.x: the splat's number (its texel in
    /// the colour texture); uv1.y: radius in tenths of a millimetre (whole part) plus its arrival time (fraction).
    /// (Colours go through a texture: RealityKit's custom shaders didn't receive LowLevelMesh vertex colours.)
    private struct Vertex {
        var position: SIMD3<Float>
        var corner: SIMD2<Float>
        var info: SIMD2<Float>
    }

    static let atlasWidth = 4096

    /// The splats' material, or nil when the shaders aren't available (then Memories falls back to the relief).
    static func material(progress: Float = 1, origin: SIMD3<Float> = .zero) -> CustomMaterial? {
        guard let device = MTLCreateSystemDefaultDevice(), let library = device.makeDefaultLibrary() else { return nil }
        let surface = CustomMaterial.SurfaceShader(named: "splatSurface", in: library)
        let geometry = CustomMaterial.GeometryModifier(named: "splatGeometry", in: library)
        guard var material = try? CustomMaterial(surfaceShader: surface, geometryModifier: geometry, lightingModel: .unlit) else {
            return nil
        }
        material.faceCulling = .none
        material.custom.value = SIMD4(progress, origin.x, origin.y, origin.z)
        return material
    }

    static func entity(_ cloud: SplatCloud, material: CustomMaterial) throws -> ModelEntity {
        let count = cloud.count
        let rows = max(1, (count + atlasWidth - 1) / atlasWidth)
        // The colour texture: one texel per splat, sRGB, alpha = opacity.
        var pixels = [UInt8](repeating: 0, count: atlasWidth * rows * 4)
        func encode(_ linear: Float) -> UInt8 {
            let c = max(0, min(1, linear))
            let srgb = c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1 / 2.4) - 0.055
            return UInt8((srgb * 255).rounded())
        }
        var vertices = [Vertex]()
        vertices.reserveCapacity(count * 4)
        var indices = [UInt32]()
        indices.reserveCapacity(count * 6)
        let corners: [SIMD2<Float>] = [[-1, -1], [1, -1], [1, 1], [-1, 1]]
        for i in 0..<count {
            let px = i % atlasWidth, py = i / atlasWidth
            let color = cloud.colors[i]
            let p = (py * atlasWidth + px) * 4
            let alpha = max(0, min(1, color.w))
            pixels[p] = UInt8((Float(encode(color.x)) * alpha).rounded())
            pixels[p + 1] = UInt8((Float(encode(color.y)) * alpha).rounded())
            pixels[p + 2] = UInt8((Float(encode(color.z)) * alpha).rounded())
            pixels[p + 3] = UInt8(alpha * 255)
            let packed = max(1, (cloud.radii[i] * 10_000).rounded()) + min(max(cloud.delays[i], 0), 0.6)
            let base = UInt32(vertices.count)
            for corner in corners {
                vertices.append(Vertex(position: cloud.centers[i], corner: corner, info: SIMD2(Float(i), packed)))
            }
            indices += [base, base + 1, base + 2, base, base + 2, base + 3]
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let atlas = CGImage(width: atlasWidth, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: atlasWidth * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw CocoaError(.fileReadCorruptFile) }
        let texture = try TextureResource.generate(from: atlas, options: .init(semantic: .color, mipmapsMode: .none))
        var material = material
        material.custom.texture = .init(texture)

        let attributes: [LowLevelMesh.Attribute] = [
            .init(semantic: .position, format: .float3, offset: MemoryLayout<Vertex>.offset(of: \.position)!),
            .init(semantic: .uv0, format: .float2, offset: MemoryLayout<Vertex>.offset(of: \.corner)!),
            .init(semantic: .uv1, format: .float2, offset: MemoryLayout<Vertex>.offset(of: \.info)!),
        ]
        let descriptor = LowLevelMesh.Descriptor(vertexCapacity: vertices.count, vertexAttributes: attributes,
                                                 vertexLayouts: [.init(bufferIndex: 0, bufferStride: MemoryLayout<Vertex>.stride)],
                                                 indexCapacity: indices.count, indexType: .uint32)
        let mesh = try LowLevelMesh(descriptor: descriptor)
        mesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in vertices.withUnsafeBytes { raw.copyMemory(from: $0) } }
        mesh.withUnsafeMutableIndices { raw in indices.withUnsafeBytes { raw.copyMemory(from: $0) } }
        // Generous bounds: the shader moves splats (billboards, and the arrival from the phone).
        mesh.parts.replaceAll([LowLevelMesh.Part(indexCount: indices.count, topology: .triangle,
                                                 bounds: BoundingBox(min: [-80, -80, -80], max: [80, 80, 80]))])
        return ModelEntity(mesh: try MeshResource(from: mesh), materials: [material])
    }

    /// The photo's pixels on the depth grid (RGBA8, rows from the top).
    static func pixels(of image: CGImage, width: Int, height: Int) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        pixels.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return pixels
    }
}
