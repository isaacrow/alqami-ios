import CoreGraphics
import Foundation
import ImageIO
import Metal
import RealityKit
import UIKit

/// One of Alqami 8's talking characters: a photo-scanned bust (public/characters/<name>-mouth.glb) whose mouth was
/// prepared by Alqami 8's scripts/rig-character.mjs. Each vertex carries `_JAW`, how much it turns with the jaw;
/// the jaw turns around a hinge in front of the ears, by up to 0.12 rad (src/character/bustRig.ts).
struct CharacterRig {
    let file: String
    /// The jaw hinge in the bust's own units (+Y up, the face looking along +Z).
    let jawHinge: SIMD3<Float>
    /// Distance between the eyes in model units, to show the bust life-size (real eyes are about 6.3 cm apart).
    let eyeSpan: Float
    /// His Gemini Live voice (Alqami 8's choice for each).
    let geminiVoice: String

    static let jawAngle: Float = 0.12

    var lifeSizeScale: Float { 0.063 / eyeSpan }

    static func rig(for persona: Persona) -> CharacterRig? {
        switch persona {
        case .jawahiri: CharacterRig(file: "jawahiri-mouth", jawHinge: [0.02, 0.21, 0.03], eyeSpan: 0.285, geminiVoice: "Algenib")
        case .mutanabbi: CharacterRig(file: "mutanabbi-mouth", jawHinge: [0.032, 0.25, 0.03], eyeSpan: 0.227, geminiVoice: "Orus")
        case .waili: CharacterRig(file: "waili-mouth", jawHinge: [0.033, 0.09, 0.1], eyeSpan: 0.274, geminiVoice: "Gacrux")
        case .alqami: nil
        }
    }
}

/// The bust as a RealityKit entity whose jaw moves as the character speaks.
final class CharacterBust {
    let entity = Entity()
    private let model: ModelEntity
    private let mesh: LowLevelMesh
    private let rig: CharacterRig
    private var rest: [Float]          // 8 floats per vertex: position, normal, uv
    private var working: [Float]
    private let moving: [(index: Int, weight: Float)]
    private var jaw: Float = 0

    /// Packed vertex: position (12 bytes), normal (12), uv (8).
    private static let stride = 32

    init(rig: CharacterRig, data: Data) throws {
        self.rig = rig
        let parsed = try GLBReader(data)
        let positions = try parsed.floats(attribute: "POSITION")
        let normals = (try? parsed.floats(attribute: "NORMAL")) ?? []
        let uvs = (try? parsed.floats(attribute: "TEXCOORD_0")) ?? []
        let weights = (try? parsed.floats(attribute: "_JAW")) ?? []
        let indices = try parsed.indices()
        let count = positions.count / 3

        var vertices = [Float](repeating: 0, count: count * 8)
        var low = SIMD3<Float>(repeating: .greatestFiniteMagnitude), high = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        for i in 0..<count {
            let p = SIMD3(positions[i * 3], positions[i * 3 + 1], positions[i * 3 + 2])
            low = simd_min(low, p)
            high = simd_max(high, p)
            vertices[i * 8] = p.x
            vertices[i * 8 + 1] = p.y
            vertices[i * 8 + 2] = p.z
            if normals.count >= (i + 1) * 3 {
                vertices[i * 8 + 3] = normals[i * 3]
                vertices[i * 8 + 4] = normals[i * 3 + 1]
                vertices[i * 8 + 5] = normals[i * 3 + 2]
            }
            if uvs.count >= (i + 1) * 2 {
                vertices[i * 8 + 6] = uvs[i * 2]
                vertices[i * 8 + 7] = 1 - uvs[i * 2 + 1] // glTF's v runs down, RealityKit's up
            }
        }
        let attributes: [LowLevelMesh.Attribute] = [
            .init(semantic: .position, format: .float3, offset: 0),
            .init(semantic: .normal, format: .float3, offset: 12),
            .init(semantic: .uv0, format: .float2, offset: 24),
        ]
        let descriptor = LowLevelMesh.Descriptor(vertexCapacity: count, vertexAttributes: attributes,
                                                 vertexLayouts: [.init(bufferIndex: 0, bufferStride: Self.stride)],
                                                 indexCapacity: indices.count, indexType: .uint32)
        let lowMesh = try LowLevelMesh(descriptor: descriptor)
        lowMesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in
            vertices.withUnsafeBytes { raw.copyMemory(from: $0) }
        }
        lowMesh.withUnsafeMutableIndices { raw in
            indices.withUnsafeBytes { raw.copyMemory(from: $0) }
        }
        lowMesh.parts.replaceAll([LowLevelMesh.Part(indexCount: indices.count, topology: .triangle,
                                                    bounds: BoundingBox(min: low, max: high))])

        var material = PhysicallyBasedMaterial()
        if let image = parsed.image(for: "baseColorTexture"),
           let texture = try? TextureResource.generate(from: image, options: .init(semantic: .color)) {
            material.baseColor = .init(texture: .init(texture))
        }
        if let image = parsed.image(for: "normalTexture"),
           let texture = try? TextureResource.generate(from: image, options: .init(semantic: .normal)) {
            material.normal = .init(texture: .init(texture))
        }
        material.roughness = 0.7
        material.metallic = 0.0
        let bust = ModelEntity(mesh: try MeshResource(from: lowMesh), materials: [material])

        mesh = lowMesh
        model = bust
        rest = vertices
        working = vertices
        moving = weights.enumerated().compactMap { $0.element > 0.001 ? ($0.offset, $0.element) : nil }

        // Stand the bust on y = 0, centred, at life size.
        let scale = rig.lifeSizeScale
        model.scale = SIMD3(repeating: scale)
        model.position = SIMD3(-(low.x + high.x) / 2 * scale, -low.y * scale, -(low.z + high.z) / 2 * scale)
        entity.addChild(model)
        model.components.set(GroundingShadowComponent(castsShadow: true))
        let size = (high - low) * scale
        entity.components.set(CollisionComponent(shapes: [ShapeResource.generateBox(size: size).offsetBy(translation: [0, size.y / 2, 0])]))
        entity.components.set(InputTargetComponent())
    }

    /// How tall the bust stands, in metres.
    var height: Float { entity.visualBounds(relativeTo: entity).extents.y }

    /// Opens the jaw: 0 closed … 1 wide open. Bends only the vertices that move with the jaw.
    func setJaw(_ value: Float) {
        let value = min(max(value, 0), 1)
        guard abs(value - jaw) > 0.004 else { return }
        jaw = value
        let hinge = rig.jawHinge
        for (index, weight) in moving {
            let angle = value * CharacterRig.jawAngle * weight
            let c = cos(angle), s = sin(angle)
            let b = index * 8
            let y = rest[b + 1] - hinge.y, z = rest[b + 2] - hinge.z
            working[b + 1] = c * y - s * z + hinge.y
            working[b + 2] = s * y + c * z + hinge.z
            let ny = rest[b + 4], nz = rest[b + 5]
            working[b + 4] = c * ny - s * nz
            working[b + 5] = s * ny + c * nz
        }
        mesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in
            working.withUnsafeBytes { raw.copyMemory(from: $0) }
        }
    }
}

/// A minimal glTF-binary reader for Alqami 8's character files: one mesh with float attributes, indices, and
/// JPEG textures stored in the file.
nonisolated struct GLBReader {
    private let json: [String: Any]
    private let bin: Data

    enum Failure: Error { case notGLB, missing(String) }

    init(_ data: Data) throws {
        guard data.count > 20, data.prefix(4) == Data("glTF".utf8) else { throw Failure.notGLB }
        func u32(_ offset: Int) -> Int { Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) }) }
        let jsonLength = u32(12)
        guard let object = try JSONSerialization.jsonObject(with: data.subdata(in: 20..<(20 + jsonLength))) as? [String: Any] else {
            throw Failure.notGLB
        }
        json = object
        let binStart = 20 + jsonLength
        let binLength = u32(binStart)
        bin = data.subdata(in: (binStart + 8)..<(binStart + 8 + binLength))
    }

    private var primitive: [String: Any]? {
        ((json["meshes"] as? [[String: Any]])?.first?["primitives"] as? [[String: Any]])?.first
    }

    private func view(_ index: Int) -> (offset: Int, length: Int, stride: Int?)? {
        guard let view = (json["bufferViews"] as? [[String: Any]])?[safe: index] else { return nil }
        return ((view["byteOffset"] as? Int) ?? 0, (view["byteLength"] as? Int) ?? 0, view["byteStride"] as? Int)
    }

    /// Every component of a float attribute, in order (e.g. x, y, z, x, y, z…).
    func floats(attribute name: String) throws -> [Float] {
        guard let index = (primitive?["attributes"] as? [String: Int])?[name] else { throw Failure.missing(name) }
        return try floats(accessor: index)
    }

    private func floats(accessor index: Int) throws -> [Float] {
        guard let accessor = (json["accessors"] as? [[String: Any]])?[safe: index],
              let count = accessor["count"] as? Int, let viewIndex = accessor["bufferView"] as? Int,
              let view = view(viewIndex) else { throw Failure.missing("accessor \(index)") }
        let components = ["SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4][accessor["type"] as? String ?? ""] ?? 1
        let start = view.offset + ((accessor["byteOffset"] as? Int) ?? 0)
        let stride = view.stride ?? components * 4
        var out = [Float](repeating: 0, count: count * components)
        bin.withUnsafeBytes { raw in
            for i in 0..<count {
                for c in 0..<components {
                    out[i * components + c] = raw.loadUnaligned(fromByteOffset: start + i * stride + c * 4, as: Float.self)
                }
            }
        }
        return out
    }

    func indices() throws -> [UInt32] {
        guard let index = primitive?["indices"] as? Int,
              let accessor = (json["accessors"] as? [[String: Any]])?[safe: index],
              let count = accessor["count"] as? Int, let viewIndex = accessor["bufferView"] as? Int,
              let view = view(viewIndex) else { throw Failure.missing("indices") }
        let start = view.offset + ((accessor["byteOffset"] as? Int) ?? 0)
        let type = accessor["componentType"] as? Int ?? 5125
        return bin.withUnsafeBytes { raw in
            (0..<count).map { i in
                switch type {
                case 5121: UInt32(raw.loadUnaligned(fromByteOffset: start + i, as: UInt8.self))
                case 5123: UInt32(raw.loadUnaligned(fromByteOffset: start + i * 2, as: UInt16.self))
                default: raw.loadUnaligned(fromByteOffset: start + i * 4, as: UInt32.self)
                }
            }
        }
    }

    /// The image behind the first material's texture slot ("baseColorTexture" or "normalTexture").
    func image(for slot: String) -> CGImage? {
        guard let material = (json["materials"] as? [[String: Any]])?.first else { return nil }
        let reference = (material[slot] as? [String: Any])
            ?? ((material["pbrMetallicRoughness"] as? [String: Any])?[slot] as? [String: Any])
        guard let textureIndex = reference?["index"] as? Int,
              let texture = (json["textures"] as? [[String: Any]])?[safe: textureIndex],
              let imageIndex = texture["source"] as? Int,
              let image = (json["images"] as? [[String: Any]])?[safe: imageIndex],
              let viewIndex = image["bufferView"] as? Int, let view = view(viewIndex) else { return nil }
        let bytes = bin.subdata(in: view.offset..<(view.offset + view.length))
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

extension Array {
    nonisolated subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
