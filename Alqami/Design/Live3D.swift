import Observation
import RealityKit
import SwiftUI
import UIKit

/// RealityKit through the whole app, not only in AR: a turning model on the Museum and Iraq tabs, the piece the guide
/// is talking about, a 3D Qibla, the museum's plan as a dollhouse. Each 3D view is a camera-less ARView, and all of
/// them step aside while an AR screen is open (see `ARPresence`), so the AR camera picture never goes black.

/// How many AR (camera) screens are open right now.
@Observable
final class ARPresence {
    static let shared = ARPresence()
    private(set) var open = 0
    func opened() { open += 1 }
    func closed() { open = max(0, open - 1) }
}

/// A piece in the spotlight: its 3D model turning slowly on a dark stage, its name over it. Tap to open it.
struct Spotlight3D: View {
    let eyebrow: String
    let title: String
    let subtitle: String?
    let load: () async throws -> URL
    var height: CGFloat = 260

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            ModelViewer(spin: true, load: load)
                .allowsHitTesting(false)
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 2) {
                Text(eyebrow).font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                Text(title).font(.title3.weight(.bold)).lineLimit(2)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            .padding(Theme.Spacing.l)
        }
        .frame(height: height)
        .clipShape(.rect(cornerRadius: Theme.cornerRadius))
        .contentShape(.rect(cornerRadius: Theme.cornerRadius))
    }

    /// The same piece all day, a different one tomorrow.
    static func ofTheDay<T>(_ items: [T]) -> T? {
        guard !items.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0
        return items[day % items.count]
    }
}

// MARK: The Qibla in 3D

/// The Kaaba on a ring in 3D, turning with the compass so it sits in the Qibla's true direction, and an arrow from
/// you to it that turns green when you face it.
struct Qibla3D: UIViewRepresentable {
    /// Degrees clockwise from where the phone faces to the Qibla.
    let angle: Double
    let aligned: Bool

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(.clear)
        view.backgroundColor = .clear
        view.isOpaque = false
        let anchor = AnchorEntity(world: .zero)

        let turntable = Entity()
        anchor.addChild(turntable)
        // The ring of the horizon: little marks every 15°, a longer one at north.
        let mark = UnlitMaterial(color: UIColor(white: 1, alpha: 0.5))
        for index in 0..<24 {
            let a = Float(index) / 24 * 2 * .pi
            let dash = ModelEntity(mesh: .generateBox(width: 0.02, height: 0.01, depth: index == 0 ? 0.16 : 0.08), materials: [mark])
            dash.position = [sin(a) * 1.1, 0, -cos(a) * 1.1]
            dash.orientation = simd_quatf(angle: -a, axis: [0, 1, 0])
            turntable.addChild(dash)
        }
        // The Kaaba: black cube, gold band, on the ring in the Qibla's direction.
        var cloth = PhysicallyBasedMaterial()
        cloth.baseColor = .init(tint: UIColor(white: 0.05, alpha: 1))
        cloth.roughness = 0.6
        let kaaba = ModelEntity(mesh: .generateBox(width: 0.26, height: 0.3, depth: 0.22, cornerRadius: 0.004), materials: [cloth])
        kaaba.position = [0, 0.15, -1.1]
        var gold = PhysicallyBasedMaterial()
        gold.baseColor = .init(tint: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))
        gold.metallic = 1.0
        gold.roughness = 0.3
        let band = ModelEntity(mesh: .generateBox(width: 0.265, height: 0.035, depth: 0.225), materials: [gold])
        band.position = [0, 0.07, 0]
        kaaba.addChild(band)
        turntable.addChild(kaaba)
        context.coordinator.turntable = turntable

        // The arrow from you, always pointing ahead: it turns green when the Kaaba is in front of it.
        let shaft = ModelEntity(mesh: .generateBox(width: 0.05, height: 0.03, depth: 0.55, cornerRadius: 0.01), materials: [gold])
        shaft.position = [0, 0.02, -0.25]
        anchor.addChild(shaft)
        var arrow = [shaft]
        for side in [-1, 1] as [Float] {
            let head = ModelEntity(mesh: .generateBox(width: 0.05, height: 0.03, depth: 0.24, cornerRadius: 0.01), materials: [gold])
            head.position = [side * 0.07, 0.02, -0.46]
            head.orientation = simd_quatf(angle: side * .pi / 4, axis: [0, 1, 0])
            anchor.addChild(head)
            arrow.append(head)
        }
        context.coordinator.arrow = arrow

        let light = DirectionalLight()
        light.light.intensity = 3_000
        light.look(at: .zero, from: [1, 3, 2], relativeTo: nil)
        anchor.addChild(light)
        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 45
        camera.look(at: [0, 0, -0.3], from: [0, 2.2, 1.6], relativeTo: nil)
        anchor.addChild(camera)
        view.scene.addAnchor(anchor)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        // The world turns the other way as you turn, so the Kaaba stays in its true direction.
        let target = simd_quatf(angle: Float(-angle * .pi / 180), axis: [0, 1, 0])
        context.coordinator.turntable?.move(to: Transform(rotation: target), relativeTo: context.coordinator.turntable?.parent, duration: 0.25)
        if aligned != context.coordinator.aligned {
            context.coordinator.aligned = aligned
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: aligned ? .systemGreen : UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))
            material.metallic = .init(floatLiteral: aligned ? 0.0 : 1.0)
            material.roughness = 0.3
            for part in context.coordinator.arrow { part.model?.materials = [material] }
            if aligned { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var turntable: Entity?
        var arrow: [ModelEntity] = []
        var aligned = false
    }
}

// MARK: The museum as a dollhouse

enum PlanDollhouse {
    /// A floor of the plan in 3D: rooms as coloured floors with low walls round them, galleries' names over them.
    static func make(_ floor: FloorPlan.Floor, language: AppLanguage) -> Entity {
        let stage = Entity()
        let scale = Float(3.4 / max(floor.width, floor.height))
        let width = Float(floor.width) * scale, depth = Float(floor.height) * scale
        var base = PhysicallyBasedMaterial()
        base.baseColor = .init(tint: UIColor(white: 0.12, alpha: 1))
        let slab = ModelEntity(mesh: .generateBox(width: width + 0.1, height: 0.04, depth: depth + 0.1, cornerRadius: 0.01), materials: [base])
        slab.position.y = -0.02
        stage.addChild(slab)

        var wall = PhysicallyBasedMaterial()
        wall.baseColor = .init(tint: UIColor(white: 0.9, alpha: 1))
        wall.roughness = 0.8
        let wallHeight: Float = 0.12, thick: Float = 0.012
        for room in floor.rooms {
            let w = Float(room.w) * scale, d = Float(room.h) * scale
            let center = SIMD3(Float(room.x + room.w / 2) * scale - width / 2, 0, Float(room.y + room.h / 2) * scale - depth / 2)
            var tint = PhysicallyBasedMaterial()
            tint.baseColor = .init(tint: UIColor(room.color).withAlphaComponent(1))
            tint.roughness = 0.7
            let tile = ModelEntity(mesh: .generateBox(width: w, height: 0.01, depth: d), materials: [tint])
            tile.position = center + [0, 0.005, 0]
            stage.addChild(tile)
            // Four low walls.
            for (size, offset) in [(SIMD3(w, wallHeight, thick), SIMD3(0, 0, -d / 2)), (SIMD3(w, wallHeight, thick), SIMD3(0, 0, d / 2)),
                                   (SIMD3(thick, wallHeight, d), SIMD3(-w / 2, 0, 0)), (SIMD3(thick, wallHeight, d), SIMD3(w / 2, 0, 0))] {
                let piece = ModelEntity(mesh: .generateBox(size: size), materials: [wall])
                piece.position = center + offset + [0, wallHeight / 2, 0]
                stage.addChild(piece)
            }
            let label = RealityToolkit.label(room.name.text(language))
            label.scale = SIMD3(repeating: 2.2)
            label.position = center + [0, wallHeight + 0.08, 0]
            stage.addChild(label)
        }
        let light = DirectionalLight()
        light.light.intensity = 2_800
        light.look(at: .zero, from: [1.5, 4, 2.5], relativeTo: nil)
        stage.addChild(light)
        return stage
    }
}

/// The plan's dollhouse to turn and zoom.
struct PlanDollhouseView: View {
    let floor: FloorPlan.Floor
    @Environment(AppSettings.self) private var settings
    @State private var stage: Entity?

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.1), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            if let stage, ARPresence.shared.open == 0 { OrbitViewer(stage: stage, spin: true).ignoresSafeArea() }
        }
        .navigationTitle(floor.name.text(settings.language))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if stage == nil { stage = PlanDollhouse.make(floor, language: settings.language) } }
    }
}
