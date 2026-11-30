import Foundation
import simd

/// A 3D Gaussian splat scene, read from the standard 3DGS `.ply` that Apple's SHARP (github.com/apple/ml-sharp)
/// writes for a single photo: per splat a position, a colour (spherical-harmonics DC term), an opacity and a size.
nonisolated struct GaussianSplats: Sendable {
    struct Splat: Sendable {
        /// RealityKit axes: +x right, +y up, -z away from the photo's camera.
        var position: SIMD3<Float>
        var color: SIMD3<Float> // 0...1
        var opacity: Float      // 0...1
        var radius: Float       // metres
    }

    var splats: [Splat]

    enum Failure: LocalizedError {
        case notPLY, unsupported(String), truncated
        var errorDescription: String? {
            switch self {
            case .notPLY: "This isn't a .ply file."
            case .unsupported(let what): "This .ply isn't a Gaussian splat scene (\(what))."
            case .truncated: "The .ply file is incomplete."
            }
        }
    }

    /// Reads a binary little-endian 3DGS .ply. Keeps at most `limit` of the most opaque splats, since RealityKit
    /// draws each as a small quad and phones do best below a few hundred thousand.
    static func read(_ data: Data, limit: Int = 180_000) throws -> GaussianSplats {
        guard let headerEnd = data.range(of: Data("end_header\n".utf8)) else { throw Failure.notPLY }
        guard let header = String(data: data[..<headerEnd.lowerBound], encoding: .ascii), header.hasPrefix("ply") else {
            throw Failure.notPLY
        }
        guard header.contains("format binary_little_endian") else { throw Failure.unsupported("not binary little-endian") }

        var count = 0
        var offsets: [String: Int] = [:]
        var stride = 0
        var inVertex = false
        for line in header.split(separator: "\n") {
            let words = line.split(separator: " ").map(String.init)
            if words.first == "element" {
                inVertex = words.count >= 3 && words[1] == "vertex"
                if inVertex { count = Int(words[2]) ?? 0 }
            } else if words.first == "property", inVertex, words.count >= 3 {
                let size: Int
                switch words[1] {
                case "float", "float32", "int", "uint", "int32", "uint32": size = 4
                case "double", "float64": size = 8
                case "uchar", "char", "uint8", "int8": size = 1
                case "short", "ushort", "int16", "uint16": size = 2
                default: throw Failure.unsupported("property type \(words[1])")
                }
                if size == 4 && words[1].hasPrefix("float") { offsets[words[2]] = stride }
                stride += size
            }
        }
        for name in ["x", "y", "z", "f_dc_0", "f_dc_1", "f_dc_2", "opacity"] where offsets[name] == nil {
            throw Failure.unsupported("no \(name)")
        }
        let start = headerEnd.upperBound
        guard count > 0, data.count >= start + count * stride else { throw Failure.truncated }

        let shC0: Float = 0.28209479177387814
        var splats: [Splat] = []
        splats.reserveCapacity(count)
        data.withUnsafeBytes { raw in
            func float(_ name: String, _ base: Int) -> Float {
                guard let offset = offsets[name] else { return 0 }
                return raw.loadUnaligned(fromByteOffset: base + offset, as: Float.self)
            }
            for index in 0..<count {
                let base = start + index * stride
                let opacity = 1 / (1 + exp(-float("opacity", base)))
                guard opacity > 0.3 else { continue }
                // 3DGS scenes use camera axes (+y down, +z forward); RealityKit is +y up, -z forward.
                let position = SIMD3(float("x", base), -float("y", base), -float("z", base))
                let color = simd_clamp(SIMD3(0.5 + shC0 * float("f_dc_0", base),
                                             0.5 + shC0 * float("f_dc_1", base),
                                             0.5 + shC0 * float("f_dc_2", base)), .zero, .one)
                let scale = (exp(float("scale_0", base)) + exp(float("scale_1", base)) + exp(float("scale_2", base))) / 3
                splats.append(Splat(position: position, color: color, opacity: opacity,
                                    radius: min(max(scale * 1.6, 0.003), 0.06)))
            }
        }
        if splats.count > limit {
            splats.sort { $0.opacity * $0.radius > $1.opacity * $1.radius }
            splats.removeLast(splats.count - limit)
        }
        return GaussianSplats(splats: splats)
    }
}
