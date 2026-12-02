import AVFoundation
import CoreImage
@preconcurrency import CoreML
import Foundation
import ImageIO
import RealityKit
import UIKit

/// Turns a photo into a 3D scene you can walk into.
///
/// Best first: a SHARP Gaussian-splat `.ply` made from the photo; else the depth the photo already carries (Portrait
/// and spatial photos); else an on-device depth model (`AlqamiDepth.mlmodelc`, e.g. Apple's Core ML Depth Anything
/// V2); else the photo on a gently curved screen. The photo's own camera sits at the portal, looking in (-z).
enum MemoryScene {
    enum Source: String, Codable {
        case splats, photoDepth, depthModel, flat

        func label(_ language: AppLanguage) -> String {
            switch self {
            case .splats: language == .ar ? "مشهد SHARP ثلاثي الأبعاد" : "SHARP Gaussian splats"
            case .photoDepth: language == .ar ? "عمق الصورة نفسها" : "The photo's own depth"
            case .depthModel: language == .ar ? "عمق من نموذج على الجهاز" : "On-device depth model"
            case .flat: language == .ar ? "بلا عمق: شاشة منحنية" : "No depth: curved screen"
            }
        }
    }

    /// Depth on a grid, in metres from the photo's camera, row by row from the top-left.
    nonisolated struct DepthGrid: Sendable {
        let width: Int
        let height: Int
        var meters: [Float]

        /// Two passes of a 3 × 3 blur that keeps edges: neighbours more than 15% farther or nearer don't mix in,
        /// so the noise goes but a person stays in front of the wall behind them.
        func smoothed() -> DepthGrid {
            var current = meters
            for _ in 0..<2 {
                var next = current
                for y in 0..<height {
                    for x in 0..<width {
                        let center = current[y * width + x]
                        var sum: Float = 0, count: Float = 0
                        for dy in -1...1 {
                            for dx in -1...1 {
                                let nx = x + dx, ny = y + dy
                                guard nx >= 0, ny >= 0, nx < width, ny < height else { continue }
                                let value = current[ny * width + nx]
                                if abs(value - center) / max(center, 0.01) < 0.15 { sum += value; count += 1 }
                            }
                        }
                        next[y * width + x] = sum / max(count, 1)
                    }
                }
                current = next
            }
            return DepthGrid(width: width, height: height, meters: current)
        }
    }

    static let gridWidth = 320
    static let fieldOfView: Float = 63 * .pi / 180 // typical iPhone main camera, horizontal

    // MARK: Depth

    /// The photo upright, and its depth if it has some (or the depth model can make some).
    static func prepare(photo data: Data) async -> (image: CGImage, depth: DepthGrid?, source: Source)? {
        guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
              let raw = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else { return nil }
        let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any]
        let orientation = (properties?[kCGImagePropertyOrientation] as? UInt32).flatMap(CGImagePropertyOrientation.init(rawValue:)) ?? .up
        let context = CIContext()
        let upright = CIImage(cgImage: raw).oriented(orientation)
        guard let image = context.createCGImage(upright, from: upright.extent) else { return nil }
        let gridHeight = max(2, Int(Float(gridWidth) * Float(upright.extent.height / upright.extent.width)))

        if let depth = photoDepth(imageSource, orientation: orientation, context: context, width: gridWidth, height: gridHeight) {
            return (image, depth.smoothed(), .photoDepth)
        }
        if let depth = await modelDepth(image, context: context, width: gridWidth, height: gridHeight) {
            return (image, depth.smoothed(), .depthModel)
        }
        return (image, nil, .flat)
    }

    private static func photoDepth(_ source: CGImageSource, orientation: CGImagePropertyOrientation, context: CIContext,
                                   width: Int, height: Int) -> DepthGrid? {
        let info = CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, kCGImageAuxiliaryDataTypeDisparity)
            ?? CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, kCGImageAuxiliaryDataTypeDepth)
        guard let dictionary = info as? [AnyHashable: Any],
              let depthData = try? AVDepthData(fromDictionaryRepresentation: dictionary) else { return nil }
        let metric = depthData.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32)
        let image = CIImage(cvPixelBuffer: metric.depthDataMap).oriented(orientation)
        guard var values = render(image, context: context, width: width, height: height) else { return nil }
        for index in values.indices {
            let value = values[index]
            values[index] = value.isFinite && value > 0 ? min(max(value, 0.4), 30) : 30
        }
        return DepthGrid(width: width, height: height, meters: values)
    }

    /// Relative depth from a Core ML model whose output is an image where brighter means nearer.
    private static func modelDepth(_ image: CGImage, context: CIContext, width: Int, height: Int) async -> DepthGrid? {
        let installed = DepthModelStore.installedURL
        let url = FileManager.default.fileExists(atPath: installed.path()) ? installed
            : Bundle.main.url(forResource: "AlqamiDepth", withExtension: "mlmodelc")
        guard let url else { return nil }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuAndNeuralEngine
        guard let model = try? await MLModel.load(contentsOf: url, configuration: configuration),
              let input = model.modelDescription.inputDescriptionsByName.first(where: { $0.value.imageConstraint != nil }),
              let constraint = input.value.imageConstraint,
              let output = model.modelDescription.outputDescriptionsByName.first(where: { $0.value.type == .image || $0.value.type == .multiArray }),
              let value = try? MLFeatureValue(cgImage: image, constraint: constraint, options: nil),
              let provider = try? MLDictionaryFeatureProvider(dictionary: [input.key: value]),
              let result = predict(model, provider),
              let feature = result.featureValue(for: output.key) else { return nil }
        var values: [Float]
        if let buffer = feature.imageBufferValue,
           let rendered = render(CIImage(cvPixelBuffer: buffer), context: context, width: width, height: height) {
            values = rendered
        } else if let array = feature.multiArrayValue, let resampled = resample(array, width: width, height: height) {
            values = resampled
        } else {
            return nil
        }
        // Normalise the relative disparity and spread it deep: the nearest things under a metre away, the far
        // landscape tens of metres, and the sky (no disparity) a 40 m dome behind everything.
        let low = values.min() ?? 0, high = values.max() ?? 1
        let range = max(high - low, 0.0001)
        for index in values.indices {
            let near = (values[index] - low) / range
            values[index] = near < 0.012 ? 40 : min(0.9 / (0.025 + near), 34)
        }
        return DepthGrid(width: width, height: height, meters: values)
    }

    /// A depth array ([1, H, W] or [H, W]) resampled to the grid, nearest cell.
    private static func resample(_ array: MLMultiArray, width: Int, height: Int) -> [Float]? {
        let shape = array.shape.map(\.intValue)
        guard shape.count >= 2 else { return nil }
        let rows = shape[shape.count - 2], columns = shape[shape.count - 1]
        let strides = array.strides.map(\.intValue)
        let rowStride = strides[strides.count - 2], columnStride = strides[strides.count - 1]
        var values = [Float](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let sy = min(rows - 1, y * rows / height), sx = min(columns - 1, x * columns / width)
                values[y * width + x] = array[sy * rowStride + sx * columnStride].floatValue
            }
        }
        return values
    }

    /// Synchronous on purpose: inside an async function Swift would pick Core ML's async overload, which needs Sendable values.
    private static func predict(_ model: MLModel, _ provider: MLFeatureProvider) -> MLFeatureProvider? {
        try? model.prediction(from: provider)
    }

    /// Resamples a one-channel image to a `width` × `height` float grid.
    private static func render(_ image: CIImage, context: CIContext, width: Int, height: Int) -> [Float]? {
        let scaled = image.transformed(by: CGAffineTransform(scaleX: CGFloat(width) / image.extent.width,
                                                             y: CGFloat(height) / image.extent.height))
        let moved = scaled.transformed(by: CGAffineTransform(translationX: -scaled.extent.minX, y: -scaled.extent.minY))
        // Through a CGImage, whose rows run from the top like the photo's texture coordinates.
        guard let gray = CGColorSpace(name: CGColorSpace.linearGray),
              let cg = context.createCGImage(moved, from: CGRect(x: 0, y: 0, width: width, height: height), format: .Lf, colorSpace: gray),
              let data = cg.dataProvider?.data as Data?, cg.bitsPerPixel == 32 else { return nil }
        var values = [Float](repeating: 0, count: width * height)
        data.withUnsafeBytes { raw in
            for row in 0..<min(height, cg.height) {
                for column in 0..<min(width, cg.width) {
                    values[row * width + column] = raw.loadUnaligned(fromByteOffset: row * cg.bytesPerRow + column * 4, as: Float.self)
                }
            }
        }
        return values
    }

    // MARK: Meshes

    /// The photo as a relief: a grid pushed back by its depth, textured with the photo itself (so it keeps the
    /// photo's own light). Triangles that span a depth jump are dropped so edges stay crisp instead of stretched.
    static func reliefEntity(image: CGImage, depth: DepthGrid?) async throws -> Entity {
        let width = depth?.width ?? gridWidth
        let height = depth?.height ?? max(2, Int(Float(gridWidth) * Float(image.height) / Float(image.width)))
        let aspect = Float(image.height) / Float(image.width)
        let tanX = tan(fieldOfView / 2)

        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        positions.reserveCapacity(width * height)
        for row in 0..<height {
            for column in 0..<width {
                let u = Float(column) / Float(width - 1)
                let v = Float(row) / Float(height - 1)
                let d: Float
                if let depth {
                    d = depth.meters[row * width + column]
                } else {
                    // No depth: a screen 4 m away, curved like a cinema.
                    d = 4 - 0.8 * pow(abs(u - 0.5) * 2, 2)
                }
                let x = (u - 0.5) * 2 * tanX * d
                let y = (0.5 - v) * 2 * tanX * aspect * d
                positions.append(SIMD3(x, y + 1.3, -d)) // eye height above the floor
                uvs.append(SIMD2(u, 1 - v))
            }
        }

        var indices: [UInt32] = []
        indices.reserveCapacity((width - 1) * (height - 1) * 6)
        func z(_ i: Int) -> Float { -positions[i].z }
        for row in 0..<(height - 1) {
            for column in 0..<(width - 1) {
                let a = row * width + column, b = a + 1, c = a + width, d = c + 1
                // Crumbling edges: near the photo's border, cells drop out at random, so the memory dissolves into the
                // room instead of ending in a rectangle.
                let u = Float(column) / Float(width - 1), v = Float(row) / Float(height - 1)
                let edge = min(u, 1 - u, v, 1 - v)
                if edge < 0.07 {
                    let noise = Float((row &* 73_856_093 ^ column &* 19_349_663) & 1023) / 1023
                    if noise > pow(edge / 0.07, 0.8) { continue }
                }
                for triangle in [(a, c, b), (b, c, d)] {
                    let depths = [z(triangle.0), z(triangle.1), z(triangle.2)]
                    guard let near = depths.min(), let far = depths.max(), far / near < 1.18 else { continue }
                    indices += [UInt32(triangle.0), UInt32(triangle.1), UInt32(triangle.2)]
                }
            }
        }

        var descriptor = MeshDescriptor(name: "memory")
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

    /// Gaussian splats drawn as small coloured squares facing the photo's camera. Colours live in a texture
    /// (one pixel per splat) because RealityKit's built-in materials don't read vertex colours.
    static func splatEntity(_ scene: GaussianSplats) async throws -> Entity {
        let splats = scene.splats
        guard !splats.isEmpty else { return Entity() }
        let atlasWidth = 1024
        let atlasHeight = (splats.count + atlasWidth - 1) / atlasWidth
        var pixels = [UInt8](repeating: 255, count: atlasWidth * atlasHeight * 4)
        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(splats.count * 4)
        uvs.reserveCapacity(splats.count * 4)
        indices.reserveCapacity(splats.count * 6)

        for (index, splat) in splats.enumerated() {
            let px = index % atlasWidth, py = index / atlasWidth
            let p = (py * atlasWidth + px) * 4
            pixels[p] = UInt8(splat.color.x * 255)
            pixels[p + 1] = UInt8(splat.color.y * 255)
            pixels[p + 2] = UInt8(splat.color.z * 255)
            let uv = SIMD2(Float(px) + 0.5, Float(atlasHeight - py) - 0.5) / SIMD2(Float(atlasWidth), Float(atlasHeight))
            let r = splat.radius
            let c = splat.position + SIMD3(0, 1.3, 0)
            let base = UInt32(positions.count)
            positions += [c + SIMD3(-r, -r, 0), c + SIMD3(r, -r, 0), c + SIMD3(r, r, 0), c + SIMD3(-r, r, 0)]
            uvs += [uv, uv, uv, uv]
            indices += [base, base + 1, base + 2, base, base + 2, base + 3]
        }

        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let atlas = CGImage(width: atlasWidth, height: atlasHeight, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: atlasWidth * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return Entity() }

        var descriptor = MeshDescriptor(name: "splats")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)
        let mesh = try MeshResource.generate(from: [descriptor])
        let texture = try TextureResource.generate(from: atlas, options: .init(semantic: .color))
        var material = UnlitMaterial()
        material.color = .init(tint: .white, texture: .init(texture))
        material.faceCulling = .none
        return ModelEntity(mesh: mesh, materials: [material])
    }
}

/// Where a visitor-installed depth model lives.
enum DepthModelStore {
    static var installedURL: URL {
        let support = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return support.appending(path: "AlqamiDepth.mlmodelc", directoryHint: .isDirectory)
    }

    static func install(from source: URL) async throws {
        let compiled = try await MLModel.compileModel(at: source)
        try? FileManager.default.removeItem(at: installedURL)
        try FileManager.default.copyItem(at: compiled, to: installedURL)
    }
}
