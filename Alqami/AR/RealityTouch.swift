import RealityKit
import UIKit

/// Touch on every 3D thing in every AR screen. Tap any model and it answers: it springs up and settles back, with a
/// tap you can feel. Screens that ask for it also let you hold a model and slide it across the floor or table, twist
/// it with two fingers and pinch it bigger or smaller. Models get their touch shapes by themselves as they appear.
/// Things that already move by their own rules are left alone: physics bodies, and the worlds behind portals.
final class RealityTouch: NSObject, UIGestureRecognizerDelegate {
    private static var installed: [ObjectIdentifier: RealityTouch] = [:]
    /// The hand's own entities, never touched or grabbed.
    static let handName = "alqami-hand"

    private weak var view: ARView?
    private var recognizers: [UIGestureRecognizer] = []
    private var timer: Timer?
    private var shaped: Set<ObjectIdentifier> = []
    private var moves = false
    private var moving: Entity?
    private var planeY: Float = 0
    private var grabOffset: SIMD3<Float> = .zero

    /// Every AR view gets tap answers (called by `ARViewPool.take()`).
    static func install(on view: ARView) {
        let touch = RealityTouch()
        touch.view = view
        let tap = UITapGestureRecognizer(target: touch, action: #selector(tapped(_:)))
        tap.cancelsTouchesInView = false
        tap.delegate = touch
        view.addGestureRecognizer(tap)
        touch.recognizers = [tap]
        // Touch shapes for models as they arrive.
        touch.timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak touch] _ in
            MainActor.assumeIsolated { touch?.shapeModels() }
        }
        installed[ObjectIdentifier(view)] = touch
    }

    /// Hold, slide, twist and pinch models too, for screens with nothing else on those gestures.
    static func allowMoving(in view: ARView) {
        guard let touch = installed[ObjectIdentifier(view)], !touch.moves else { return }
        touch.moves = true
        let pan = UIPanGestureRecognizer(target: touch, action: #selector(panned(_:)))
        pan.maximumNumberOfTouches = 1
        let pinch = UIPinchGestureRecognizer(target: touch, action: #selector(pinched(_:)))
        let twist = UIRotationGestureRecognizer(target: touch, action: #selector(twisted(_:)))
        for recognizer in [pan, pinch, twist] as [UIGestureRecognizer] {
            recognizer.delegate = touch
            recognizer.cancelsTouchesInView = false
            view.addGestureRecognizer(recognizer)
            touch.recognizers.append(recognizer)
        }
    }

    static func uninstall(from view: ARView) {
        guard let touch = installed.removeValue(forKey: ObjectIdentifier(view)) else { return }
        touch.timer?.invalidate()
        for recognizer in touch.recognizers { view.removeGestureRecognizer(recognizer) }
    }

    // MARK: Finding what was touched

    /// The whole model a touch landed on: the entity just under its anchor.
    private func piece(at point: CGPoint) -> Entity? {
        guard let view else { return nil }
        return Self.piece(in: view, at: point)
    }

    /// The whole model at a point of the screen, if it's one that can be touched.
    static func piece(in view: ARView, at point: CGPoint) -> Entity? {
        guard let hit = view.entity(at: point) else { return nil }
        var node: Entity = hit
        while let parent = node.parent, !(parent is HasAnchoring) { node = parent }
        guard !leftAlone(node) else { return nil }
        let extents = node.visualBounds(relativeTo: nil).extents
        return max(extents.x, extents.y, extents.z) < 8 ? node : nil
    }

    private static func leftAlone(_ entity: Entity) -> Bool {
        if entity.name == handName || entity.components.has(PhysicsBodyComponent.self) || entity.components.has(WorldComponent.self)
            || entity.components.has(PortalComponent.self) { return true }
        return entity.children.contains { leftAlone($0) }
    }

    private func shapeModels() {
        guard let view else { return }
        for anchor in view.scene.anchors {
            for child in anchor.children where !shaped.contains(ObjectIdentifier(child)) {
                guard !Self.leftAlone(child) else { shaped.insert(ObjectIdentifier(child)); continue }
                let extents = child.visualBounds(relativeTo: nil).extents
                guard max(extents.x, extents.y, extents.z) > 0.005 else { continue } // still loading
                shaped.insert(ObjectIdentifier(child))
                if max(extents.x, extents.y, extents.z) < 8, !Self.hasShapes(child) {
                    child.generateCollisionShapes(recursive: true)
                }
            }
        }
    }

    private static func hasShapes(_ entity: Entity) -> Bool {
        entity.components.has(CollisionComponent.self) || entity.children.contains { hasShapes($0) }
    }

    // MARK: Gestures

    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        if recognizer is UITapGestureRecognizer { return true }
        if let moving { return moving.parent != nil }
        moving = piece(at: recognizer.location(in: view))
        return moving != nil
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
        guard let piece = piece(at: recognizer.location(in: view)) else { return }
        Self.bounce(piece)
    }

    /// Springs up a little and settles back.
    static func bounce(_ entity: Entity) {
        let rest = entity.transform
        var up = rest
        up.scale *= 1.12
        up.translation.y += 0.01
        entity.move(to: up, relativeTo: entity.parent, duration: 0.12, timingFunction: .easeOut)
        Task {
            try? await Task.sleep(for: .milliseconds(130))
            entity.move(to: rest, relativeTo: entity.parent, duration: 0.28, timingFunction: .easeInOut)
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// Slides across the floor or table at the height it stands, under the finger.
    @objc private func panned(_ recognizer: UIPanGestureRecognizer) {
        guard let view, let moving else { return }
        let point = recognizer.location(in: view)
        guard let ray = view.ray(through: point) else { return }
        let direction = normalize(ray.direction)
        func onPlane() -> SIMD3<Float>? {
            guard abs(direction.y) > 0.05 else { return nil }
            let t = (planeY - ray.origin.y) / direction.y
            return t > 0 && t < 10 ? ray.origin + direction * t : nil
        }
        switch recognizer.state {
        case .began:
            let position = moving.position(relativeTo: nil)
            planeY = position.y
            grabOffset = onPlane().map { position - $0 } ?? .zero
            UISelectionFeedbackGenerator().selectionChanged()
        case .changed:
            if let spot = onPlane() { moving.setPosition(spot + grabOffset, relativeTo: nil) }
        default:
            self.moving = nil
        }
    }

    @objc private func pinched(_ recognizer: UIPinchGestureRecognizer) {
        guard let moving else { return }
        if recognizer.state == .changed {
            moving.scale = simd_clamp(moving.scale * Float(recognizer.scale), SIMD3(repeating: 0.05), SIMD3(repeating: 20))
            recognizer.scale = 1
        } else if recognizer.state == .ended || recognizer.state == .cancelled {
            self.moving = nil
        }
    }

    @objc private func twisted(_ recognizer: UIRotationGestureRecognizer) {
        guard let moving else { return }
        if recognizer.state == .changed {
            moving.orientation = simd_quatf(angle: -Float(recognizer.rotation), axis: [0, 1, 0]) * moving.orientation
            recognizer.rotation = 0
        } else if recognizer.state == .ended || recognizer.state == .cancelled {
            self.moving = nil
        }
    }
}
