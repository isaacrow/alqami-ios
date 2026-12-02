import RealityKit
import simd

/// Breaks a real 3D model into shards along its own surface: every triangle goes to one of `sectors` × `bands`
/// pieces by where it sits around and up the object, and each shard keeps the model's own materials and textures
/// (the painted goats stay on the jar's shards). Used by "Rebuild the jar".
enum ModelShatter {
    struct Shard {
        let entity: ModelEntity
        /// Its middle, in the space of the entity it was cut from.
        let center: SIMD3<Float>
    }

    private struct Piece {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var sum = SIMD3<Float>.zero
        var count = 0
    }

    /// Shards of every mesh under `root`, in `root`'s space.
    static func shards(of root: Entity, sectors: Int = 4, bands: Int = 2) -> [Shard] {
        let bounds = root.visualBounds(relativeTo: root)
        let center = bounds.center
        let height = max(bounds.extents.y, 0.0001)
        // One piece per (shard, source part), so each keeps its own material.
        var pieces: [Int: [String: (Piece, UInt32, [any Material])]] = [:]

        func visit(_ entity: Entity) {
            if let model = entity.components[ModelComponent.self] {
                let toRoot = entity.transformMatrix(relativeTo: root)
                let contents = model.mesh.contents
                for instance in contents.instances {
                    guard let source = contents.models[instance.model] else { continue }
                    let transform = toRoot * instance.transform
                    let normalTransform = simd_float3x3(SIMD3(transform.columns.0.x, transform.columns.0.y, transform.columns.0.z),
                                                        SIMD3(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z),
                                                        SIMD3(transform.columns.2.x, transform.columns.2.y, transform.columns.2.z))
                    for (partIndex, part) in source.parts.enumerated() {
                        let positions = part.positions.elements
                        let normals = part.normals?.elements
                        let uvs = part.textureCoordinates?.elements
                        guard let triangles = part.triangleIndices?.elements else { continue }
                        let key = "\(ObjectIdentifier(entity).hashValue)-\(instance.id)-\(partIndex)"
                        var index = 0
                        while index + 2 < triangles.count {
                            let corners = [Int(triangles[index]), Int(triangles[index + 1]), Int(triangles[index + 2])]
                            index += 3
                            guard corners.allSatisfy({ $0 < positions.count }) else { continue }
                            let world = corners.map { corner -> SIMD3<Float> in
                                let p = transform * SIMD4(positions[corner], 1)
                                return SIMD3(p.x, p.y, p.z)
                            }
                            let middle = (world[0] + world[1] + world[2]) / 3
                            let angle = atan2(middle.z - center.z, middle.x - center.x) + .pi
                            let sector = min(sectors - 1, Int(angle / (2 * .pi) * Float(sectors)))
                            let band = min(bands - 1, max(0, Int((middle.y - bounds.min.y) / height * Float(bands))))
                            let shard = band * sectors + sector
                            var entry = pieces[shard, default: [:]][key] ?? (Piece(), UInt32(part.materialIndex), model.materials)
                            for (n, corner) in corners.enumerated() {
                                entry.0.positions.append(world[n])
                                if let normals, corner < normals.count {
                                    entry.0.normals.append(simd_normalize(normalTransform * normals[corner]))
                                }
                                if let uvs, corner < uvs.count { entry.0.uvs.append(uvs[corner]) }
                            }
                            entry.0.sum += middle
                            entry.0.count += 1
                            pieces[shard, default: [:]][key] = entry
                        }
                    }
                }
            }
            for child in entity.children { visit(child) }
        }
        visit(root)

        var result: [Shard] = []
        for shard in pieces.keys.sorted() {
            guard let parts = pieces[shard] else { continue }
            var descriptors: [MeshDescriptor] = []
            var materials: [any Material] = []
            var sum = SIMD3<Float>.zero
            var count = 0
            for (_, value) in parts {
                let (piece, materialIndex, sourceMaterials) = value
                guard piece.positions.count >= 3 else { continue }
                var descriptor = MeshDescriptor(name: "shard")
                descriptor.positions = MeshBuffers.Positions(piece.positions)
                if piece.normals.count == piece.positions.count { descriptor.normals = MeshBuffers.Normals(piece.normals) }
                if piece.uvs.count == piece.positions.count { descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(piece.uvs) }
                descriptor.primitives = .triangles((0..<UInt32(piece.positions.count)).map { $0 })
                // Each descriptor points at its own material, appended in order.
                let material = Int(materialIndex) < sourceMaterials.count ? sourceMaterials[Int(materialIndex)] : SimpleMaterial()
                descriptor.materials = .allFaces(UInt32(materials.count))
                materials.append(material)
                descriptors.append(descriptor)
                sum += piece.sum
                count += piece.count
            }
            guard !descriptors.isEmpty, let mesh = try? MeshResource.generate(from: descriptors) else { continue }
            let entity = ModelEntity(mesh: mesh, materials: materials)
            result.append(Shard(entity: entity, center: count > 0 ? sum / Float(count) : center))
        }
        return result
    }
}
