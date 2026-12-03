import CoreImage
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
    /// A line for the diagnostics panel: tracking, frames and picture brightness, and any ARKit error.
    var onStatus: (String) -> Void = { _ in }
    /// The camera picture, for screens that draw it themselves when RealityKit's own camera picture stays black.
    var onCamera: (CGImage) -> Void = { _ in }
    /// Turns the camera picture on (see `onCamera`).
    nonisolated let backdrop = CameraBackdrop()
    private let queue = DispatchQueue(label: "net.alqami.hands", qos: .userInitiated)
    private nonisolated let detector = HandDetector()
    private nonisolated let meter = FrameMeter()

    func attach(to session: ARSession) {
        session.delegateQueue = queue
        session.delegate = self
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        if let line = meter.note(frame) { Task { @MainActor in self.onStatus(line) } }
        if let picture = backdrop.render(frame) { Task { @MainActor in self.onCamera(picture) } }
        guard detector.shouldProcess(frame.timestamp) else { return }
        let hand = detector.hand(in: frame.capturedImage)
        Task { @MainActor in self.onHand(hand) }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: any Error) {
        let line = "ARKit error: \(error.localizedDescription)"
        Task { @MainActor in self.onStatus(line) }
    }
}

/// The camera's own picture as an image, upright for a portrait screen, about 30 times a second while on: what
/// Reality mode does (it draws the camera itself), used when RealityKit's camera background shows black.
nonisolated final class CameraBackdrop: @unchecked Sendable {
    private let lock = NSLock()
    private var on = false
    private var last: TimeInterval = 0
    private let context = CIContext()

    var isOn: Bool {
        get { lock.withLock { on } }
        set { lock.withLock { on = newValue } }
    }

    func render(_ frame: ARFrame) -> CGImage? {
        let due = lock.withLock { () -> Bool in
            guard on, frame.timestamp - last >= 1.0 / 30 else { return false }
            last = frame.timestamp
            return true
        }
        guard due else { return nil }
        let image = CIImage(cvPixelBuffer: frame.capturedImage).oriented(.right)
        let scale = min(1, 1170 / image.extent.width)
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return context.createCGImage(scaled, from: scaled.extent)
    }
}

/// Once a second: how many camera frames arrived, how bright they are (0 = black, 1 = white), and the tracking state.
nonisolated final class FrameMeter: @unchecked Sendable {
    private var count = 0
    private var last: TimeInterval = 0

    func note(_ frame: ARFrame) -> String? {
        count += 1
        guard frame.timestamp - last >= 1 else { return nil }
        let rate = last == 0 ? 0 : Double(count) / (frame.timestamp - last)
        last = frame.timestamp
        count = 0
        let state: String
        switch frame.camera.trackingState {
        case .normal: state = "normal"
        case .notAvailable: state = "not available"
        case .limited(let reason): state = "limited (\(reason))"
        }
        return String(format: "camera %.0f fps · brightness %.2f · tracking %@ · %ldx%ld", rate,
                      Self.brightness(frame.capturedImage), state,
                      CVPixelBufferGetWidth(frame.capturedImage), CVPixelBufferGetHeight(frame.capturedImage))
    }

    /// Mean of a sparse grid of the luma plane.
    static func brightness(_ buffer: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard CVPixelBufferGetPlaneCount(buffer) > 0, let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) else { return -1 }
        let width = CVPixelBufferGetWidthOfPlane(buffer, 0), height = CVPixelBufferGetHeightOfPlane(buffer, 0)
        let row = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let pixels = base.assumingMemoryBound(to: UInt8.self)
        var sum = 0, n = 0
        for y in stride(from: 0, to: height, by: max(1, height / 24)) {
            for x in stride(from: 0, to: width, by: max(1, width / 32)) { sum += Int(pixels[y * row + x]); n += 1 }
        }
        return n > 0 ? Double(sum) / Double(n) / 255 : -1
    }
}

/// A dot that follows the visitor's fingers over the camera view; gold while they pinch.
struct HandIndicator: View {
    let hand: HandReading?

    var body: some View {
        // The fingertips now glow in the room itself (HandEverywhere), so the flat dot isn't drawn.
        GeometryReader { geometry in
            if let hand, false {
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
