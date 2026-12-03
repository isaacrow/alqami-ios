import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// "Take me there": a trail of gold chevrons on the floor toward a room on the museum map.
///
/// The visitor says where they are (a room on the plan); the plan's distances and its compass direction
/// (`northDegrees`) give the way, and the iPhone's own walking tracking (ARKit, aligned to true north) shortens the trail
/// as they go. Honest about accuracy: it's a direction guide through open galleries, not turn-by-turn around walls.
struct WayfindingARView: View {
    let floor: FloorPlan.Floor
    let destination: FloorPlan.Room
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = WayfindingModel()
    @State private var start: FloorPlan.Room?

    var body: some View {
        ZStack {
            WayContainer(model: model).arSurface()
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("إلى \(destination.name.ar)", "To \(destination.name.en)")).font(.headline)
                    Text(statusText).font(.caption).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                if let remaining = model.remaining {
                    Text(remaining < 2.5 ? settings.t("وصلت", "You've arrived")
                                         : settings.t("\(Int(remaining.rounded())) م", "\(Int(remaining.rounded())) m"))
                        .font(.largeTitle.weight(.bold).monospacedDigit())
                        .foregroundStyle(Theme.gold)
                        .glassPanel()
                }
                Menu {
                    ForEach(floor.rooms.filter { $0.id != destination.id }) { room in
                        Button(room.name.text(settings.language), systemImage: room.systemImage) { begin(from: room) }
                    }
                } label: {
                    Label(start.map { settings.t("أنا عند: \($0.name.ar)", "I'm at: \($0.name.en)") } ?? settings.t("أين أنت الآن؟", "Where are you now?"),
                          systemImage: "mappin.and.ellipse")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
                .controlSize(.large)
            }
            .padding(Theme.Spacing.l)
        }
        .onAppear {
            if let entrance = floor.rooms.first(where: { $0.kind == "entrance" }), entrance.id != destination.id { begin(from: entrance) }
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private func begin(from room: FloorPlan.Room) {
        start = room
        // Room centres on the plan, metres from its top-left corner (x east-ish, y down the page).
        let dx = (destination.x + destination.w / 2) - (room.x + room.w / 2)
        let dy = (destination.y + destination.h / 2) - (room.y + room.h / 2)
        let planAngle = atan2(dx, -dy) // 0 = the top of the plan
        let bearing = planAngle + (floor.northDegrees ?? 0) * .pi / 180
        model.guide(bearing: Float(bearing), distance: Float(hypot(dx, dy)))
    }

    private var statusText: String {
        if model.remaining == nil {
            return settings.t("اختر أين أنت، ثم امشِ مع الأسهم الذهبية.", "Choose where you are, then walk with the gold arrows.")
        }
        return settings.t("امشِ مع الأسهم. الاتجاه تقريبي: اتبع اللافتات عند الجدران والأبواب.",
                          "Follow the arrows. The direction is approximate: follow signs at walls and doors.")
    }
}

@Observable
final class WayfindingModel {
    private(set) var remaining: Float?

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var target: SIMD3<Float>?
    @ObservationIgnored private let trail = AnchorEntity(world: .zero)
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private var lastBuild: TimeInterval = 0
    @ObservationIgnored private var arrived = false

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view, heading: true) // -z is true north
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        view.scene.addAnchor(trail)
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.tick() }
    }

    func stop() {
        updates?.cancel()
        view?.session.pause()
    }

    /// Bearing in radians clockwise from north, distance in metres, from where the visitor stands now.
    func guide(bearing: Float, distance: Float) {
        guard let view else { return }
        let here = view.cameraTransform.translation
        target = here + SIMD3(sin(bearing), 0, -cos(bearing)) * distance
        arrived = false
        lastBuild = 0
        tick()
    }

    private func tick() {
        guard let view, let target else { return }
        let now = Date().timeIntervalSinceReferenceDate
        guard now - lastBuild > 0.5 else { return }
        lastBuild = now
        let here = view.cameraTransform.translation
        var flat = target - here
        flat.y = 0
        let distance = simd_length(flat)
        remaining = distance
        if distance < 2.5, !arrived {
            arrived = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            AccessibilityPrefs.describe(ar: "وصلت.", en: "You've arrived.")
        }
        rebuild(from: here, direction: distance > 0.01 ? flat / distance : [0, 0, -1], length: distance)
    }

    /// Chevrons every 0.8 m on the floor (about 1.4 m below the phone), the first a metre ahead.
    private func rebuild(from here: SIMD3<Float>, direction: SIMD3<Float>, length: Float) {
        trail.children.removeAll()
        let yaw = atan2(direction.x, direction.z)
        let count = Int(min(max(length - 1, 0), 8) / 0.8) + 1
        for index in 0..<count {
            let chevron = Self.chevron()
            var position = here + direction * (1 + Float(index) * 0.8)
            position.y = here.y - 1.4
            chevron.position = position
            chevron.orientation = simd_quatf(angle: yaw + .pi, axis: [0, 1, 0])
            // Fading with distance, so the nearest reads strongest.
            chevron.components.set(OpacityComponent(opacity: max(0.25, 1 - Float(index) * 0.09)))
            trail.addChild(chevron)
        }
    }

    private static func chevron() -> Entity {
        let gold = UnlitMaterial(color: UIColor(red: 0.95, green: 0.78, blue: 0.4, alpha: 1))
        let root = Entity()
        for side: Float in [-1, 1] {
            let bar = ModelEntity(mesh: .generateBox(width: 0.32, height: 0.012, depth: 0.07, cornerRadius: 0.02), materials: [gold])
            bar.position = [side * 0.1, 0, 0.08]
            bar.orientation = simd_quatf(angle: side * .pi / 4, axis: [0, 1, 0])
            root.addChild(bar)
        }
        return root
    }
}

private struct WayContainer: UIViewRepresentable {
    let model: WayfindingModel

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
