import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Particle morph: an object from the collection floats in your room made of thousands of glowing points, then flows
/// into the shape of the next one. Touch the cloud (or sweep your hand through it) and the points scatter, then
/// stream back into shape. The points are sampled from each object's own 3D surface.
struct ParticleMorphView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var model = ParticleMorphModel()
    @State private var record: String?

    var body: some View {
        ZStack {
            MorphContainer(model: model)
                .arSurface()
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in model.disturb(at: value.location) })
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.title ?? settings.t("تحوّل الجسيمات", "Particle morph")).font(.headline).lineLimit(2)
                    Text(settings.t("المس السحابة أو مرّر يدك فيها لتتبعثر، ثم تعود.", "Touch the cloud or sweep your hand through it: it scatters, then flows back."))
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: Theme.Spacing.m) {
                Button { Task { await model.next(store: store, language: settings.language) } } label: {
                    Label(settings.t("الشكل التالي", "Next shape"), systemImage: "sparkles").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
                .controlSize(.large)
                .disabled(model.loading)
                GlassIconButton(systemImage: model.auto ? "pause.fill" : "play.fill",
                                label: model.auto ? settings.t("أوقف التحوّل", "Stop morphing") : settings.t("تحوّل تلقائي", "Morph by itself")) {
                    model.auto.toggle()
                }
                GlassIconButton(systemImage: "burst", label: settings.t("بعثرها", "Scatter")) { model.explode() }
                if let id = model.artifactID {
                    GlassIconButton(systemImage: "doc.text", label: settings.t("بطاقة المتحف", "Museum record")) { record = LensKey.artifact(id) }
                }
            }
            .padding(Theme.Spacing.l)
        }
        .sheet(isPresented: Binding(get: { record != nil }, set: { if !$0 { record = nil } })) {
            if let record { LensResultSheet(key: record) }
        }
        .task {
            model.store = store
            model.language = settings.language
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }
}

@Observable
final class ParticleMorphModel {
    static let count = 5000
    private(set) var title: String?
    private(set) var artifactID: String?
    private(set) var loading = false
    var auto = true
    let hands = HandGestures()
    @ObservationIgnored var store: ArtifactStore?
    @ObservationIgnored var language: AppLanguage = .ar

    private struct Vertex {
        var position: SIMD3<Float>
        var uv: SIMD2<Float>
    }

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private let anchor = AnchorEntity(world: .zero)
    @ObservationIgnored private var cloud: ModelEntity?
    @ObservationIgnored private var mesh: LowLevelMesh?
    @ObservationIgnored private var positions = [SIMD3<Float>](repeating: .zero, count: ParticleMorphModel.count)
    @ObservationIgnored private var velocities = [SIMD3<Float>](repeating: .zero, count: ParticleMorphModel.count)
    @ObservationIgnored private var targets = [SIMD3<Float>](repeating: .zero, count: ParticleMorphModel.count)
    @ObservationIgnored private var phases: [Float] = (0..<ParticleMorphModel.count).map { _ in Float.random(in: 0...(2 * .pi)) }
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private let handDelegate = HandRigDelegate()
    /// Your hand in the scene: the points flee from every joint of it.
    @ObservationIgnored private let rig = HandRig(pushes: false)
    @ObservationIgnored private let handAnchor = AnchorEntity(world: .zero)
    @ObservationIgnored private var sinceMorph: Float = 0
    @ObservationIgnored private var time: Float = 0
    @ObservationIgnored private var placed = false

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) { config.frameSemantics.insert(.sceneDepth) }
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        view.scene.addAnchor(anchor)
        handAnchor.addChild(rig.root)
        view.scene.addAnchor(handAnchor)
        handDelegate.onReading = { [weak self] reading in
            guard let self, let view = self.view else { return }
            rig.update(reading, in: view)
            push(away: Array(rig.points.values))
        }
        HandEverywhere.remove(from: view) // this screen's own hand does more
        handDelegate.attach(to: view.session)
        buildCloud()
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in self?.step(Float(event.deltaTime)) }
        Task {
            for _ in 0..<30 where view.session.currentFrame == nil { try? await Task.sleep(for: .milliseconds(100)) }
            place()
            if let store { await next(store: store, language: language) }
        }
    }

    func stop() {
        updates?.cancel()
        view?.session.pause()
    }

    /// Floats 80 cm ahead at eye height, facing the visitor.
    private func place() {
        guard let view else { return }
        let camera = view.cameraTransform
        let back = camera.matrix.columns.2
        let yaw = atan2(back.x, back.z)
        anchor.setTransformMatrix(Transform(scale: .one, rotation: simd_quatf(angle: yaw, axis: [0, 1, 0]),
                                            translation: camera.translation + SIMD3(-sin(yaw), 0, -cos(yaw)) * 0.8 + SIMD3(0, -0.05, 0)).matrix,
                                  relativeTo: nil)
        placed = true
    }

    // MARK: The cloud

    private func buildCloud() {
        let count = Self.count
        let attributes: [LowLevelMesh.Attribute] = [
            .init(semantic: .position, format: .float3, offset: MemoryLayout<Vertex>.offset(of: \.position)!),
            .init(semantic: .uv0, format: .float2, offset: MemoryLayout<Vertex>.offset(of: \.uv)!),
        ]
        let descriptor = LowLevelMesh.Descriptor(vertexCapacity: count * 4, vertexAttributes: attributes,
                                                 vertexLayouts: [.init(bufferIndex: 0, bufferStride: MemoryLayout<Vertex>.stride)],
                                                 indexCapacity: count * 6, indexType: .uint32)
        guard let mesh = try? LowLevelMesh(descriptor: descriptor) else { return }
        mesh.withUnsafeMutableIndices { raw in
            let indices = raw.bindMemory(to: UInt32.self)
            for i in 0..<count {
                let base = UInt32(i * 4)
                let k = i * 6
                indices[k] = base; indices[k + 1] = base + 1; indices[k + 2] = base + 2
                indices[k + 3] = base; indices[k + 4] = base + 2; indices[k + 5] = base + 3
            }
        }
        mesh.parts.replaceAll([LowLevelMesh.Part(indexCount: count * 6, topology: .triangle,
                                                 bounds: BoundingBox(min: [-3, -3, -3], max: [3, 3, 3]))])
        // Start as a loose sphere of light.
        for i in 0..<count {
            let direction = normalize(SIMD3<Float>(.random(in: -1...1), .random(in: -1...1), .random(in: -1...1)) + 0.0001)
            positions[i] = direction * Float.random(in: 0.05...0.25) + SIMD3(0, 0.2, 0)
            targets[i] = positions[i]
        }
        guard let resource = try? MeshResource(from: mesh), let material = Self.dotMaterial() else { return }
        let entity = ModelEntity(mesh: resource, materials: [material])
        anchor.addChild(entity)
        cloud = entity
        self.mesh = mesh
    }

    /// A soft round point; its edge cut cleanly so thousands overlap without sorting trouble.
    private static func dotMaterial() -> UnlitMaterial? {
        let size = CGSize(width: 32, height: 32)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let colors = [UIColor.white.cgColor, UIColor(white: 1, alpha: 0.9).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1]) else { return }
            context.cgContext.drawRadialGradient(gradient, startCenter: CGPoint(x: 16, y: 16), startRadius: 0,
                                                 endCenter: CGPoint(x: 16, y: 16), endRadius: 16, options: [])
        }
        guard let cg = image.cgImage, let texture = try? TextureResource.generate(from: cg, options: .init(semantic: .color)) else { return nil }
        var material = UnlitMaterial()
        material.color = .init(tint: UIColor(red: 1, green: 0.93, blue: 0.8, alpha: 1), texture: .init(texture))
        // The dot's own soft edge as its opacity, so each point is round.
        material.blending = .transparent(opacity: .init(scale: 1, texture: .init(texture)))
        material.faceCulling = .none
        return material
    }

    // MARK: Morphing

    /// Loads the next object and gives every point a new place on its surface.
    func next(store: ArtifactStore, language: AppLanguage) async {
        guard !loading, let artifact = store.artifacts.filter({ store.hasModel($0) }).randomElement() else { return }
        loading = true
        defer { loading = false }
        guard let url = try? await store.localModel(for: artifact), let model = try? await Entity(contentsOf: url) else { return }
        let holder = RealityToolkit.holder(for: model, sizing: .fit(0.36))
        let points = SurfaceSampler.points(of: holder, count: ParticleMorphModel.count)
        guard points.count == Self.count else { return }
        targets = points
        title = artifact.title.text(language)
        artifactID = artifact.id
        sinceMorph = 0
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    /// Every point flies outward, then streams back.
    func explode() {
        for i in 0..<Self.count {
            let direction = normalize(positions[i] - SIMD3(0, 0.18, 0) + SIMD3(.random(in: -0.1...0.1), .random(in: -0.1...0.1), .random(in: -0.1...0.1)))
            velocities[i] += direction * Float.random(in: 0.8...2.2)
        }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    }

    /// Points near any joint of the hand fly away from it.
    private func push(away joints: [SIMD3<Float>]) {
        guard !joints.isEmpty else { return }
        let local = joints.map { anchor.convert(position: $0, from: nil) }
        for i in 0..<Self.count {
            for joint in local {
                let away = positions[i] - joint
                let distance = simd_length(away)
                if distance < 0.05, distance > 0.0001 {
                    velocities[i] += (away / distance) * (0.05 - distance) * 40
                }
            }
        }
    }

    /// Points near the touch are pushed away from it.
    func disturb(at point: CGPoint) {
        guard let view, let ray = view.ray(through: point) else { return }
        let origin = anchor.convert(position: ray.origin, from: nil)
        let direction = normalize(anchor.convert(direction: ray.direction, from: nil))
        for i in 0..<Self.count {
            let offset = positions[i] - origin
            let along = simd_dot(offset, direction)
            guard along > 0 else { continue }
            let closest = origin + direction * along
            let away = positions[i] - closest
            let distance = simd_length(away)
            if distance < 0.07, distance > 0.0001 {
                velocities[i] += (away / distance) * (0.07 - distance) * 30
            }
        }
    }

    // MARK: Every frame

    private func step(_ delta: Float) {
        guard let view, let mesh, placed else { return }
        let dt = min(delta, 1.0 / 30)
        time += dt
        sinceMorph += dt
        if auto, sinceMorph > 9, !loading, let store {
            sinceMorph = 0
            Task { await next(store: store, language: language) }
        }
        // Springs toward each point's place, with a little swirl and shimmer.
        let comfort = AccessibilityPrefs.comfort
        for i in 0..<Self.count {
            let toTarget = targets[i] - positions[i]
            velocities[i] += toTarget * 9 * dt
            if !comfort {
                let swirl = SIMD3<Float>(-toTarget.z, 0, toTarget.x) * 3
                velocities[i] += swirl * dt
            }
            velocities[i] *= max(0, 1 - 4 * dt)
            positions[i] += velocities[i] * dt
        }
        // Billboard every point toward the camera.
        let camera = view.cameraTransform
        let toLocal = anchor.transformMatrix(relativeTo: nil).inverse
        let rightWorld = camera.rotation.act([1, 0, 0]), upWorld = camera.rotation.act([0, 1, 0])
        let right4 = toLocal * SIMD4(rightWorld, 0), up4 = toLocal * SIMD4(upWorld, 0)
        let right = SIMD3(right4.x, right4.y, right4.z), up = SIMD3(up4.x, up4.y, up4.z)
        let positions = self.positions, phases = self.phases, time = self.time
        mesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in
            let vertices = raw.bindMemory(to: Vertex.self)
            for i in 0..<Self.count {
                let size: Float = 0.0042 * (comfort ? 1 : (0.8 + 0.35 * sin(time * 3 + phases[i])))
                let r = right * size, u = up * size, p = positions[i]
                let k = i * 4
                vertices[k] = Vertex(position: p - r - u, uv: [0, 0])
                vertices[k + 1] = Vertex(position: p + r - u, uv: [1, 0])
                vertices[k + 2] = Vertex(position: p + r + u, uv: [1, 1])
                vertices[k + 3] = Vertex(position: p - r + u, uv: [0, 1])
            }
        }
    }
}

/// Points spread evenly over a model's surface (triangles chosen by area), in the model's own space.
enum SurfaceSampler {
    static func points(of root: Entity, count: Int) -> [SIMD3<Float>] {
        var triangles: [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)] = []
        var areas: [Float] = []
        func visit(_ entity: Entity) {
            if let model = entity.components[ModelComponent.self] {
                let toRoot = entity.transformMatrix(relativeTo: root)
                let contents = model.mesh.contents
                for instance in contents.instances {
                    guard let source = contents.models[instance.model] else { continue }
                    let transform = toRoot * instance.transform
                    for part in source.parts {
                        let positions = part.positions.elements
                        guard let indices = part.triangleIndices?.elements else { continue }
                        var k = 0
                        while k + 2 < indices.count {
                            let corners = [Int(indices[k]), Int(indices[k + 1]), Int(indices[k + 2])]
                            k += 3
                            guard corners.allSatisfy({ $0 < positions.count }) else { continue }
                            let p = corners.map { corner -> SIMD3<Float> in
                                let w = transform * SIMD4(positions[corner], 1)
                                return SIMD3(w.x, w.y, w.z)
                            }
                            triangles.append((p[0], p[1], p[2]))
                            areas.append(simd_length(simd_cross(p[1] - p[0], p[2] - p[0])) / 2)
                        }
                    }
                }
            }
            for child in entity.children { visit(child) }
        }
        visit(root)
        guard !triangles.isEmpty else { return [] }
        var cumulative: [Float] = []
        cumulative.reserveCapacity(areas.count)
        var total: Float = 0
        for area in areas {
            total += area
            cumulative.append(total)
        }
        guard total > 0 else { return [] }
        var result: [SIMD3<Float>] = []
        result.reserveCapacity(count)
        for _ in 0..<count {
            let pick = Float.random(in: 0..<total)
            var low = 0, high = cumulative.count - 1
            while low < high {
                let middle = (low + high) / 2
                if cumulative[middle] < pick { low = middle + 1 } else { high = middle }
            }
            let (a, b, c) = triangles[low]
            var u = Float.random(in: 0...1), v = Float.random(in: 0...1)
            if u + v > 1 { u = 1 - u; v = 1 - v }
            result.append(a + (b - a) * u + (c - a) * v)
        }
        return result
    }
}

private struct MorphContainer: UIViewRepresentable {
    let model: ParticleMorphModel

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
