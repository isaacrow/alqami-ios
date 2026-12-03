import ARKit
import Combine
import RealityKit
import UIKit

/// Your hand on every AR screen. Each camera screen gets it by itself (from `ARViewPool.take()`): the hand is found
/// in the camera picture about 15 times a second, its fingertips glow softly where they are in the room, and a pinch
/// over any model takes hold of it: move your hand and it comes along, nearer or farther too; open your fingers to
/// put it down. A quick pinch on a model is a tap in the air. Screens with their own hand controls keep them, and
/// show the fingertips only.
final class HandEverywhere {
    private static var installed: [ObjectIdentifier: HandEverywhere] = [:]

    private weak var view: ARView?
    private let rig = HandRig(pushes: false)
    private let anchor = AnchorEntity(world: .zero)
    private var updates: Cancellable?
    private var busy = false
    private var lastLook: TimeInterval = 0
    private var grabs = true
    private let queue = DispatchQueue(label: "net.alqami.hand-everywhere", qos: .userInitiated)
    private let detector = HandSkeletonDetector()

    private var held: Entity?
    private var heldDistance: Float = 0.5
    private var heldHand: Float = 0.4
    private var heldOffset: SIMD3<Float> = .zero
    private var pinchStarted: Date?
    private var pinchStart: CGPoint?

    static func install(on view: ARView) {
        let hand = HandEverywhere()
        hand.view = view
        hand.rig.root.name = RealityTouch.handName
        hand.anchor.addChild(hand.rig.root)
        hand.updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak hand] _ in hand?.tick() }
        installed[ObjectIdentifier(view)] = hand
    }

    /// For screens that track the hand themselves.
    static func remove(from view: ARView) {
        guard let hand = installed.removeValue(forKey: ObjectIdentifier(view)) else { return }
        hand.updates?.cancel()
        hand.anchor.removeFromParent()
    }

    /// For screens whose own hand controls move things: the fingertips show, but this doesn't grab.
    static func showOnly(in view: ARView) {
        installed[ObjectIdentifier(view)]?.grabs = false
    }

    // MARK: Every frame

    private func tick() {
        guard let view else { return }
        if anchor.scene == nil { view.scene.addAnchor(anchor) }
        guard !busy, let frame = view.session.currentFrame, frame.timestamp - lastLook >= 0.066 else { return }
        lastLook = frame.timestamp
        busy = true
        let box = FrameBox(frame: frame)
        let detector = self.detector
        queue.async { [weak self] in
            let reading = detector.read(box.frame) ?? nil
            Task { @MainActor in
                self?.busy = false
                self?.handle(reading)
            }
        }
    }

    private func handle(_ reading: HandSkeletonReading?) {
        guard let view else { return }
        rig.update(reading, in: view)
        guard grabs else { return }
        guard rig.pinched, let screen = rig.pinchOnScreen else {
            release()
            return
        }
        if pinchStarted == nil {
            pinchStarted = Date()
            pinchStart = screen
        }
        if held == nil, let piece = RealityTouch.piece(in: view, at: screen) {
            // Take hold of it where it is.
            held = piece
            let position = piece.position(relativeTo: nil)
            heldDistance = simd_distance(position, view.cameraTransform.translation)
            heldHand = rig.handDistance
            if let ray = view.ray(through: screen) {
                heldOffset = position - (ray.origin + normalize(ray.direction) * heldDistance)
            }
            UISelectionFeedbackGenerator().selectionChanged()
        }
        if let held, let ray = view.ray(through: screen) {
            let reach = min(max(heldDistance + (rig.handDistance - heldHand) * 2, 0.2), 4)
            let target = ray.origin + normalize(ray.direction) * reach + heldOffset
            let now = held.position(relativeTo: nil)
            held.setPosition(now + (target - now) * 0.6, relativeTo: nil)
        }
    }

    private func release() {
        defer {
            held = nil
            pinchStarted = nil
            pinchStart = nil
        }
        guard let started = pinchStarted else { return }
        // A quick pinch that barely moved: a tap in the air.
        let quick = Date().timeIntervalSince(started) < 0.4
        if quick, let view, let start = pinchStart, let piece = held ?? RealityTouch.piece(in: view, at: start) {
            RealityTouch.bounce(piece)
        } else if held != nil {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }
}

/// An ARFrame handed to the hand queue (read there only, and let go straight after).
private nonisolated struct FrameBox: @unchecked Sendable {
    let frame: ARFrame
}
