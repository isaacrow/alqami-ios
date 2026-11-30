import ARKit
import SwiftUI
import Vision

/// The visitor's hand in front of the camera (from Daldal): pinch thumb and index finger to grab, move sideways to
/// turn, up and down to resize. iPhone has no hand-tracking API, so Vision finds the hand in the camera picture
/// about ten times a second.
nonisolated struct HandReading: Sendable, Equatable {
    /// Pinch point on screen: 0...1 from the left and from the top (portrait).
    let point: CGPoint
    let pinched: Bool
}

/// Hand pose on camera frames. Call from the AR session's delegate queue only.
nonisolated final class HandDetector: @unchecked Sendable {
    private let request: VNDetectHumanHandPoseRequest = {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 1
        return request
    }()
    private var last: TimeInterval = 0

    func shouldProcess(_ timestamp: TimeInterval) -> Bool {
        guard timestamp - last >= 0.1 else { return false }
        last = timestamp
        return true
    }

    func hand(in pixels: CVPixelBuffer) -> HandReading? {
        // The camera's picture is landscape; .right turns it upright for a phone held in portrait.
        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .right)
        guard (try? handler.perform([request])) != nil,
              let observation = request.results?.first,
              let thumb = try? observation.recognizedPoint(.thumbTip),
              let index = try? observation.recognizedPoint(.indexTip),
              let wrist = try? observation.recognizedPoint(.wrist),
              thumb.confidence > 0.4, index.confidence > 0.4 else { return nil }
        // Pinched when the fingertips are close compared with the hand's size (so it works near and far).
        let gap = hypot(thumb.location.x - index.location.x, thumb.location.y - index.location.y)
        let size = max(hypot(index.location.x - wrist.location.x, index.location.y - wrist.location.y), 0.01)
        let mid = CGPoint(x: (thumb.location.x + index.location.x) / 2, y: 1 - (thumb.location.y + index.location.y) / 2)
        return HandReading(point: mid, pinched: gap / size < 0.28)
    }
}

/// Turns hand readings into drags: while pinched, how far the pinch moved since the last reading.
@Observable
final class HandGestures {
    private(set) var hand: HandReading?
    var onDrag: (CGVector) -> Void = { _ in }
    /// A quick pinch and release without moving: like a tap in the air.
    var onTap: () -> Void = {}
    @ObservationIgnored private var lastPinch: CGPoint?
    @ObservationIgnored private var pinchStarted: Date?
    @ObservationIgnored private var pinchTravel: CGFloat = 0

    func handle(_ reading: HandReading?) {
        hand = reading
        guard let reading, reading.pinched else {
            if let started = pinchStarted, Date.now.timeIntervalSince(started) < 0.45, pinchTravel < 0.04 { onTap() }
            pinchStarted = nil
            lastPinch = nil
            return
        }
        if let lastPinch {
            let delta = CGVector(dx: reading.point.x - lastPinch.x, dy: reading.point.y - lastPinch.y)
            pinchTravel += hypot(delta.dx, delta.dy)
            onDrag(delta)
        } else {
            pinchStarted = .now
            pinchTravel = 0
        }
        lastPinch = reading.point
    }
}

/// Feeds camera frames to the hand detector for screens that have no session delegate of their own.
final class HandSessionDelegate: NSObject, ARSessionDelegate {
    var onHand: (HandReading?) -> Void = { _ in }
    private let queue = DispatchQueue(label: "net.alqami.hands", qos: .userInitiated)
    private nonisolated let detector = HandDetector()

    func attach(to session: ARSession) {
        session.delegateQueue = queue
        session.delegate = self
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard detector.shouldProcess(frame.timestamp) else { return }
        let hand = detector.hand(in: frame.capturedImage)
        Task { @MainActor in self.onHand(hand) }
    }
}

/// A dot that follows the visitor's fingers over the camera view; gold while they pinch.
struct HandIndicator: View {
    let hand: HandReading?

    var body: some View {
        GeometryReader { geometry in
            if let hand {
                Circle()
                    .strokeBorder(.white, lineWidth: 2)
                    .background(Circle().fill(hand.pinched ? Theme.gold.opacity(0.8) : Color.white.opacity(0.25)))
                    .frame(width: hand.pinched ? 30 : 22, height: hand.pinched ? 30 : 22)
                    .position(x: hand.point.x * geometry.size.width, y: hand.point.y * geometry.size.height)
                    .animation(.smooth(duration: 0.12), value: hand.point)
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
