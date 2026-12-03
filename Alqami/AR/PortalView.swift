import ARKit
import AVFoundation
import Combine
import CoreHaptics
import GameplayKit
import ModelIO
import Observation
import PHASE
import RealityKit
import SwiftUI
import UIKit

/// A door into the past: a doorway stands in your room, and through it lies a whole other world, a desert at dusk
/// with an ancient monument standing at its real size on the dunes. Built with RealityKit's portals (WorldComponent
/// and PortalComponent), dunes from GameplayKit's Perlin noise, drifting sand from a particle emitter, the desert wind
/// from PHASE (Apple's spatial audio engine, heard from the doorway as you move), and Core Haptics as you near the door.
struct PortalView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(MonumentStore.self) private var monuments
    @State private var model = PortalModel()
    @State private var choice = PortalModel.sites[0]

    var body: some View {
        ZStack {
            PortalContainer(model: model)
                .arSurface()
            if !model.placed {
                Image(systemName: "plus").font(.system(size: 30, weight: .light)).foregroundStyle(.white).shadow(radius: 3)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            VStack(spacing: Theme.Spacing.s) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(settings.t("باب إلى الماضي", "A door into the past")).font(.headline)
                        Text(model.placed
                             ? settings.t("انظر عبر الباب وتحرّك حوله: العالم خلفه ثابت في مكانه، والريح تأتيك من الباب.",
                                          "Look through the door and move round it: the world behind stays put, and the wind comes to you from the door.")
                             : settings.t("وجّه الصليب إلى الأرض واضغط «افتح الباب».", "Aim the cross at the floor and tap Open the door."))
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassPanel()
                    GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
                }
                Picker(settings.t("المكان", "The place"), selection: $choice) {
                    ForEach(PortalModel.sites, id: \.self) { id in
                        Text(monuments.monuments.first { $0.id == id }?.name(settings.language) ?? id).tag(id)
                    }
                }
                .pickerStyle(.segmented)
                .glassPanel()
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: Theme.Spacing.m) {
                if model.placed {
                    GlassIconButton(systemImage: "arrow.counterclockwise", label: settings.t("ضع الباب في مكان آخر", "Move the door")) { model.remove() }
                } else {
                    Button {
                        open()
                    } label: {
                        Label(settings.t("افتح الباب", "Open the door"), systemImage: "door.left.hand.open").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
                    .controlSize(.large)
                    .disabled(model.building)
                }
            }
            .padding(Theme.Spacing.l)
        }
        .onChange(of: choice) { if model.placed { model.remove(); open() } }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private func open() {
        guard let monument = monuments.monuments.first(where: { $0.id == choice }) ?? monuments.monuments.first else { return }
        Task { await model.open(monument) { try await monuments.localModel($0) } }
    }
}

@Observable
final class PortalModel {
    /// Etemenanki (Babylon's ziggurat), Taq Kasra at Ctesiphon, Ur, Hatra.
    static let sites = ["Q285788", "Q1486703", "Q5699", "Q466614"]

    private(set) var placed = false
    private(set) var building = false

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private var updates: Cancellable?
    @ObservationIgnored private let wind = PortalWind()
    @ObservationIgnored private let haptics = PortalHaptics()
    @ObservationIgnored private var generation = 0

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        config.planeDetection = [.horizontal]
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.tick() }
    }

    func stop() {
        updates?.cancel()
        wind.stop()
        haptics.stop()
        view?.session.pause()
    }

    func remove() {
        generation += 1
        anchor?.removeFromParent()
        anchor = nil
        placed = false
        wind.stop()
    }

    func open(_ monument: Monument, model: @escaping (Monument) async throws -> URL) async {
        guard let view, !building else { return }
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        guard let hit = view.raycast(from: center, allowing: .existingPlaneGeometry, alignment: .horizontal).first
            ?? view.raycast(from: center, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        building = true
        defer { building = false }
        let mine = generation

        let position = SIMD3(hit.worldTransform.columns.3.x, hit.worldTransform.columns.3.y, hit.worldTransform.columns.3.z)
        let anchor = AnchorEntity(world: position)
        // The doorway faces the visitor.
        let camera = view.cameraTransform.translation
        anchor.orientation = simd_quatf(angle: atan2(camera.x - position.x, camera.z - position.z), axis: [0, 1, 0])

        // The other world: only seen through the door.
        let world = Entity()
        world.components.set(WorldComponent())
        anchor.addChild(world)
        Self.buildDesert(in: world)

        // The doorway: an arch-topped opening, with a stone frame on our side.
        let door = ModelEntity(mesh: .generatePlane(width: 1.0, height: 2.1, cornerRadius: 0.5), materials: [PortalMaterial()])
        door.position = [0, 1.05, 0]
        door.components.set(PortalComponent(target: world))
        anchor.addChild(door)
        var stone = PhysicallyBasedMaterial()
        stone.baseColor = .init(tint: UIColor(white: 0.82, alpha: 1))
        stone.roughness = 0.75
        for x in [-0.56, 0.56] as [Float] {
            let post = ModelEntity(mesh: .generateBox(width: 0.12, height: 2.2, depth: 0.14, cornerRadius: 0.01), materials: [stone])
            post.position = [x, 1.1, 0]
            anchor.addChild(post)
        }
        let lintel = ModelEntity(mesh: .generateBox(width: 1.24, height: 0.12, depth: 0.14, cornerRadius: 0.01), materials: [stone])
        lintel.position = [0, 2.2, 0]
        anchor.addChild(lintel)
        RealityToolkit.addContactShadow(to: anchor)

        view.scene.addAnchor(anchor)
        self.anchor = anchor
        placed = true
        haptics.open()

        // The wind of the place, from the doorway.
        wind.start(at: door.transformMatrix(relativeTo: nil))

        // The monument stands on the dunes, far off, at (up to) its real height.
        guard let url = try? await model(monument), let entity = try? await Entity(contentsOf: url), mine == generation else { return }
        let height = min(monument.realHeight, 30)
        let holder = RealityToolkit.holder(for: entity, sizing: .height(height))
        holder.position = [0, Self.dune(atX: 0, z: -28) - 0.5, -28]
        world.addChild(holder)
    }

    // MARK: The desert

    /// Dune height at a point (metres), from the same Perlin noise as the ground mesh.
    private static let noise: GKNoiseMap = {
        let source = GKPerlinNoiseSource(frequency: 0.08, octaveCount: 4, persistence: 0.5, lacunarity: 2.1, seed: 1_917)
        return GKNoiseMap(GKNoise(source), size: vector_double2(80, 80), origin: vector_double2(-40, -60),
                          sampleCount: vector_int2(96, 96), seamless: false)
    }()

    static func dune(atX x: Float, z: Float) -> Float {
        let i = Int32(max(0, min(95, (x + 40) / 80 * 95)))
        let j = Int32(max(0, min(95, (z + 60) / 80 * 95)))
        // Flat near the door, rising into dunes farther out.
        let rise = min(1, max(0, (-z - 2) / 10))
        return noise.value(at: vector_int2(i, j)) * 2.2 * rise
    }

    private static func buildDesert(in world: Entity) {
        // The ground: an 80 m square of dunes.
        let n = 96
        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        for j in 0..<n {
            for i in 0..<n {
                let x = Float(i) / Float(n - 1) * 80 - 40
                let z = Float(j) / Float(n - 1) * 80 - 60
                positions.append([x, dune(atX: x, z: z) - 0.01, z])
                uvs.append([Float(i) / 8, Float(j) / 8])
            }
        }
        var indices: [UInt32] = []
        for j in 0..<(n - 1) {
            for i in 0..<(n - 1) {
                let a = UInt32(j * n + i), b = a + 1, c = a + UInt32(n), d = c + 1
                indices += [a, c, b, b, c, d]
            }
        }
        var normals = [SIMD3<Float>](repeating: .zero, count: positions.count)
        for t in stride(from: 0, to: indices.count, by: 3) {
            let (a, b, c) = (Int(indices[t]), Int(indices[t + 1]), Int(indices[t + 2]))
            let normal = cross(positions[b] - positions[a], positions[c] - positions[a])
            normals[a] += normal; normals[b] += normal; normals[c] += normal
        }
        var descriptor = MeshDescriptor(name: "dunes")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals.map { simd_length($0) > 0 ? normalize($0) : [0, 1, 0] })
        descriptor.textureCoordinates = MeshBuffer(uvs)
        descriptor.primitives = .triangles(indices)
        var sand = PhysicallyBasedMaterial()
        sand.baseColor = .init(tint: UIColor(red: 0.86, green: 0.7, blue: 0.48, alpha: 1))
        sand.roughness = 0.95
        if let mesh = try? MeshResource.generate(from: [descriptor]) {
            world.addChild(ModelEntity(mesh: mesh, materials: [sand]))
        }

        // The dusk sky, all round.
        var sky = PhysicallyBasedMaterial()
        sky.baseColor = .init(tint: .black)
        sky.emissiveColor = .init(color: UIColor(red: 0.98, green: 0.62, blue: 0.4, alpha: 1))
        sky.emissiveIntensity = 0.9
        sky.faceCulling = .none
        let dome = ModelEntity(mesh: .generateSphere(radius: 90), materials: [sky])
        world.addChild(dome)

        // A low sun, and the light it throws.
        let sun = DirectionalLight()
        sun.light.color = UIColor(red: 1, green: 0.82, blue: 0.62, alpha: 1)
        sun.light.intensity = 6_000
        sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 60, depthBias: 2)
        sun.look(at: [0, 0, -28], from: [-30, 14, -50], relativeTo: nil)
        world.addChild(sun)
        var glow = UnlitMaterial(color: UIColor(red: 1, green: 0.9, blue: 0.7, alpha: 1))
        glow.blending = .transparent(opacity: 0.95)
        let disc = ModelEntity(mesh: .generateSphere(radius: 2.4), materials: [glow])
        disc.position = [-45, 12, -75]
        world.addChild(disc)

        // Sand drifting on the wind.
        let drift = Entity()
        drift.position = [0, 0.6, -6]
        var particles = ParticleEmitterComponent()
        particles.emitterShape = .box
        particles.emitterShapeSize = [14, 1.2, 10]
        particles.birthLocation = .volume
        particles.birthDirection = .world
        particles.emissionDirection = [1, 0.05, 0.2]
        particles.speed = 0.9
        particles.speedVariation = 0.4
        particles.mainEmitter.birthRate = 260
        particles.mainEmitter.lifeSpan = 5
        particles.mainEmitter.size = 0.012
        particles.mainEmitter.color = .constant(.single(UIColor(red: 1, green: 0.86, blue: 0.62, alpha: 0.8)))
        particles.isEmitting = true
        drift.components.set(particles)
        world.addChild(drift)
    }

    // MARK: Every frame

    private func tick() {
        guard placed, let view, let anchor else { return }
        let camera = view.cameraTransform
        wind.listen(from: camera.matrix)
        // Nearing the doorway: the phone hums, stronger as you come closer.
        let door = anchor.position(relativeTo: nil) + [0, 1.05, 0]
        haptics.near(distance: simd_distance(camera.translation, door))
    }
}

/// The desert wind, as a PHASE sound: a looping source at the doorway, heard through the listener at the phone,
/// with distance fall-off and a little reverb.
nonisolated final class PortalWind: @unchecked Sendable {
    private var engine: PHASEEngine?
    private var listener: PHASEListener?
    private var event: PHASESoundEvent?

    func start(at transform: simd_float4x4) {
        stop()
        let engine = PHASEEngine(updateMode: .automatic)
        do {
            try engine.start()
            let listener = PHASEListener(engine: engine)
            listener.transform = matrix_identity_float4x4
            try engine.rootObject.addChild(listener)

            // Wind: brown noise, gently swelling, a few seconds long and looped.
            guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) else { return }
            let frames = 44_100 * 6
            var samples = [Float](repeating: 0, count: frames)
            var last: Float = 0
            for index in 0..<frames {
                last = (last + Float.random(in: -1...1) * 0.02) * 0.998
                let swell = 0.6 + 0.4 * sin(Float(index) / Float(frames) * 2 * .pi)
                samples[index] = last * 3.2 * swell
            }
            let data = samples.withUnsafeBufferPointer { Data(buffer: $0) }
            try engine.assetRegistry.registerSoundAsset(data: data, identifier: "wind", format: format, normalizationMode: .dynamic)

            let mesh = MDLMesh.newIcosahedron(withRadius: 0.4, inwardNormals: false, allocator: nil)
            let shape = PHASEShape(engine: engine, mesh: mesh)
            let source = PHASESource(engine: engine, shapes: [shape])
            source.transform = transform
            try engine.rootObject.addChild(source)

            guard let pipeline = PHASESpatialPipeline(flags: [.directPathTransmission, .lateReverb]) else { return }
            pipeline.entries[PHASESpatialCategory.lateReverb]?.sendLevel = 0.15
            engine.defaultReverbPreset = .largeRoom
            let mixer = PHASESpatialMixerDefinition(spatialPipeline: pipeline)
            let distance = PHASEGeometricSpreadingDistanceModelParameters()
            distance.fadeOutParameters = PHASEDistanceModelFadeOutParameters(cullDistance: 25)
            distance.rolloffFactor = 0.7
            mixer.distanceModelParameters = distance

            let sampler = PHASESamplerNodeDefinition(soundAssetIdentifier: "wind", mixerDefinition: mixer)
            sampler.playbackMode = .looping
            sampler.setCalibrationMode(calibrationMode: .relativeSpl, level: 0)
            sampler.cullOption = .sleepWakeAtRealtimeOffset
            try engine.assetRegistry.registerSoundEventAsset(rootNode: sampler, identifier: "wind-event")

            let parameters = PHASEMixerParameters()
            parameters.addSpatialMixerParameters(identifier: mixer.identifier, source: source, listener: listener)
            let event = try PHASESoundEvent(engine: engine, assetIdentifier: "wind-event", mixerParameters: parameters)
            event.start()
            self.engine = engine
            self.listener = listener
            self.event = event
        } catch {
            engine.stop()
        }
    }

    func listen(from transform: simd_float4x4) {
        listener?.transform = transform
    }

    func stop() {
        event?.stopAndInvalidate()
        event = nil
        engine?.stop()
        engine = nil
        listener = nil
    }
}

/// Core Haptics: a deep thud as the door opens, and a hum that grows as you walk up to it.
nonisolated final class PortalHaptics: @unchecked Sendable {
    private var engine: CHHapticEngine?
    private var hum: CHHapticAdvancedPatternPlayer?
    private var humming = false

    init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try? CHHapticEngine()
        engine?.isAutoShutdownEnabled = true
        try? engine?.start()
    }

    func open() {
        guard let engine else { return }
        let events = [
            CHHapticEvent(eventType: .hapticTransient, parameters: [.init(parameterID: .hapticIntensity, value: 1), .init(parameterID: .hapticSharpness, value: 0.2)], relativeTime: 0),
            CHHapticEvent(eventType: .hapticContinuous, parameters: [.init(parameterID: .hapticIntensity, value: 0.5), .init(parameterID: .hapticSharpness, value: 0.1)], relativeTime: 0.05, duration: 0.5),
        ]
        if let pattern = try? CHHapticPattern(events: events, parameters: []), let player = try? engine.makePlayer(with: pattern) {
            try? engine.start()
            try? player.start(atTime: CHHapticTimeImmediate)
        }
    }

    /// Within 1.5 m of the door: a soft hum whose strength follows the distance.
    func near(distance: Float) {
        guard let engine else { return }
        let close = distance < 1.5
        if close, !humming {
            let event = CHHapticEvent(eventType: .hapticContinuous,
                                      parameters: [.init(parameterID: .hapticIntensity, value: 0.6), .init(parameterID: .hapticSharpness, value: 0.05)],
                                      relativeTime: 0, duration: 30)
            if let pattern = try? CHHapticPattern(events: [event], parameters: []), let player = try? engine.makeAdvancedPlayer(with: pattern) {
                player.loopEnabled = true
                try? engine.start()
                try? player.start(atTime: CHHapticTimeImmediate)
                hum = player
                humming = true
            }
        } else if !close, humming {
            try? hum?.stop(atTime: CHHapticTimeImmediate)
            hum = nil
            humming = false
        }
        if humming {
            let strength = max(0.05, min(1, (1.5 - distance) / 1.2))
            try? hum?.sendParameters([CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: strength, relativeTime: 0)],
                                     atTime: CHHapticTimeImmediate)
        }
    }

    func stop() {
        try? hum?.stop(atTime: CHHapticTimeImmediate)
        hum = nil
        humming = false
        engine?.stop()
    }
}

private struct PortalContainer: UIViewRepresentable {
    let model: PortalModel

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
