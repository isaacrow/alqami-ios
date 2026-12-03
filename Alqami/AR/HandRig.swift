import ARKit
import RealityKit
import UIKit
import Vision

/// Your real hand in 3D, for iPhone (which has no hand-tracking API of its own): Vision finds the hand's 21 joints in
/// the camera picture 20 times a second, each joint is placed in the room at the hand's real distance (LiDAR depth
/// where the phone has it, else worked out from the hand's size in the picture and the camera's focal length), and a
/// skeleton of RealityKit entities follows it. The fingertips are physics bodies, so they push real objects in the
/// scene, and a pinch grabs.

/// The hand's 21 joints, by number: 0 the wrist, then four per finger from the knuckle out (thumb, index, middle,
/// ring, little).
nonisolated enum HandJoint {
    nonisolated(unsafe) static let names: [VNHumanHandPoseObservation.JointName] = [
        .wrist,
        .thumbCMC, .thumbMP, .thumbIP, .thumbTip,
        .indexMCP, .indexPIP, .indexDIP, .indexTip,
        .middleMCP, .middlePIP, .middleDIP, .middleTip,
        .ringMCP, .ringPIP, .ringDIP, .ringTip,
        .littleMCP, .littlePIP, .littleDIP, .littleTip,
    ]
    static let wrist = 0, thumbTip = 4, indexMCP = 5, indexTip = 8, middleMCP = 9
    static let tips = [4, 8, 12, 16, 20]
    /// Each finger's chain from the wrist out.
    static let fingers: [[Int]] = (0..<5).map { f in [0] + (1...4).map { f * 4 + $0 } }
}

/// One reading of the hand, in the upright (portrait) camera picture: 0…1 from the top-left.
nonisolated struct HandSkeletonReading: Sendable {
    var joints: [Int: CGPoint]
    /// LiDAR depth in metres at a few joints, where the phone has LiDAR.
    var depth: Float?
    var pinched: Bool
    /// Fingertip gap over hand size: small when pinched.
    var pinchRatio: Float
    /// The camera's focal length in pixels, and the upright picture's size in pixels.
    var focal: Float
    var pictureSize: CGSize
}

/// Finds the hand's joints in camera frames. Call from the AR session's delegate queue only.
nonisolated final class HandSkeletonDetector: @unchecked Sendable {
    private let request: VNDetectHumanHandPoseRequest = {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 1
        return request
    }()
    private var last: TimeInterval = 0

    func read(_ frame: ARFrame) -> HandSkeletonReading?? {
        guard frame.timestamp - last >= 0.05 else { return .none }
        last = frame.timestamp
        let handler = VNImageRequestHandler(cvPixelBuffer: frame.capturedImage, orientation: .right)
        guard (try? handler.perform([request])) != nil, let observation = request.results?.first else { return .some(nil) }
        var joints: [Int: CGPoint] = [:]
        for (number, name) in HandJoint.names.enumerated() {
            // Vision counts y from the bottom.
            if let point = try? observation.recognizedPoint(name), point.confidence > 0.3 {
                joints[number] = CGPoint(x: point.location.x, y: 1 - point.location.y)
            }
        }
        guard let wrist = joints[HandJoint.wrist], let thumb = joints[HandJoint.thumbTip], let index = joints[HandJoint.indexTip] else { return .some(nil) }
        let width = CGFloat(CVPixelBufferGetWidth(frame.capturedImage)), height = CGFloat(CVPixelBufferGetHeight(frame.capturedImage))
        let size = CGSize(width: height, height: width) // upright
        func pixels(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot((a.x - b.x) * size.width, (a.y - b.y) * size.height) }
        let span = max(pixels(index, wrist), 1)
        let ratio = Float(pixels(thumb, index) / span)
        let pinched = ratio < 0.3

        // LiDAR: the median depth over the palm (wrist to the middle finger's knuckle).
        var depth: Float?
        if let map = frame.smoothedSceneDepth?.depthMap ?? frame.sceneDepth?.depthMap {
            let knuckle = joints[HandJoint.middleMCP] ?? index
            var samples: [Float] = []
            for t in stride(from: 0.0, through: 1.0, by: 0.25) {
                let p = CGPoint(x: wrist.x + (knuckle.x - wrist.x) * t, y: wrist.y + (knuckle.y - wrist.y) * t)
                if let d = Self.depth(map, at: p), d > 0.1, d < 1.5 { samples.append(d) }
            }
            if !samples.isEmpty { depth = samples.sorted()[samples.count / 2] }
        }
        return .some(HandSkeletonReading(joints: joints, depth: depth, pinched: pinched, pinchRatio: ratio,
                                         focal: frame.camera.intrinsics[0][0], pictureSize: size))
    }

    /// Depth at an upright-picture point (the depth map is in the sensor's landscape orientation).
    private static func depth(_ map: CVPixelBuffer, at upright: CGPoint) -> Float? {
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        let width = CVPixelBufferGetWidth(map), height = CVPixelBufferGetHeight(map)
        guard let base = CVPixelBufferGetBaseAddress(map) else { return nil }
        // Upright (x, y) → sensor (y, 1 - x).
        let x = Int(upright.y * CGFloat(width)), y = Int((1 - upright.x) * CGFloat(height))
        guard x >= 0, x < width, y >= 0, y < height else { return nil }
        let row = base.advanced(by: y * CVPixelBufferGetBytesPerRow(map)).assumingMemoryBound(to: Float32.self)
        return row[x]
    }
}

/// Feeds camera frames to the hand detector, on its own queue.
final class HandRigDelegate: NSObject, ARSessionDelegate {
    var onReading: (HandSkeletonReading?) -> Void = { _ in }
    private let queue = DispatchQueue(label: "net.alqami.hand-rig", qos: .userInitiated)
    private nonisolated let detector = HandSkeletonDetector()

    func attach(to session: ARSession) {
        session.delegateQueue = queue
        session.delegate = self
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard let result = detector.read(frame) else { return }
        Task { @MainActor in self.onReading(result) }
    }
}

/// The hand's skeleton in the scene: joints, bones, and fingertips that push things.
final class HandRig {
    typealias Joint = Int
    static let fingers = HandJoint.fingers
    static let tips = HandJoint.tips

    let root = Entity()
    /// Where the pinch is in the world, and whether the fingers are pinched.
    private(set) var pinch: SIMD3<Float>?
    private(set) var pinched = false
    /// Every joint's place in the world, for things that react to the whole hand.
    private(set) var points: [Joint: SIMD3<Float>] = [:]
    /// The pinch on screen, and how far away the hand is (metres).
    private(set) var pinchOnScreen: CGPoint?
    private(set) var handDistance: Float = 0.4

    private var spheres: [Joint: ModelEntity] = [:]
    private var bones: [ModelEntity] = []
    private var smoothed: [Joint: SIMD3<Float>] = [:]
    private var lastSeen = Date.distantPast
    private var lastTime = Date()
    private var distance: Float = 0.4

    init(pushes: Bool) {
        var glow = UnlitMaterial(color: .white)
        glow.blending = .transparent(opacity: 0.9)
        var soft = UnlitMaterial(color: .white)
        soft.blending = .transparent(opacity: 0.45)
        // Only the five fingertips show, as small soft lights; the rest of the hand is tracked but not drawn.
        for finger in Self.fingers {
            for joint in finger where spheres[joint] == nil && Self.tips.contains(joint) {
                let tip = true
                let sphere = ModelEntity(mesh: .generateSphere(radius: 0.0035), materials: [glow])
                if pushes, tip {
                    // A fingertip is a moving (kinematic) body: it shoves what it touches.
                    sphere.components.set(CollisionComponent(shapes: [.generateSphere(radius: 0.012)]))
                    sphere.components.set(PhysicsBodyComponent(massProperties: .init(mass: 0.4),
                                                                material: .generate(friction: 0.9, restitution: 0.1), mode: .kinematic))
                }
                root.addChild(sphere)
                spheres[joint] = sphere
            }
        }
        _ = soft
        root.isEnabled = false
        root.name = RealityTouch.handName
    }

    /// A new reading: every joint into the room, smoothed, and the skeleton redrawn.
    func update(_ reading: HandSkeletonReading?, in view: ARView) {
        guard let reading, let frame = view.session.currentFrame else {
            // Brief misses keep the hand; a longer one hides it.
            if Date().timeIntervalSince(lastSeen) > 0.35 {
                root.isEnabled = false
        root.name = RealityTouch.handName
                pinch = nil
                pinchOnScreen = nil
                pinched = false
                points = [:]
            }
            return
        }
        lastSeen = Date()
        let now = Date()
        let dt = Float(max(now.timeIntervalSince(lastTime), 1.0 / 60))
        lastTime = now

        // How far the hand is: LiDAR, else from its size (a palm is about 9 cm from the wrist to the knuckles).
        if let wrist = reading.joints[HandJoint.wrist], let knuckle = reading.joints[HandJoint.middleMCP] ?? reading.joints[HandJoint.indexMCP] {
            let span = Float(hypot((wrist.x - knuckle.x) * reading.pictureSize.width, (wrist.y - knuckle.y) * reading.pictureSize.height))
            var estimate = span > 4 ? 0.09 * reading.focal / span : distance
            if let lidar = reading.depth { estimate = lidar }
            estimate = min(max(estimate, 0.15), 1.2)
            distance += (estimate - distance) * 0.35
            handDistance = distance
        }

        let transform = frame.displayTransform(for: .portrait, viewportSize: view.bounds.size)
        var placed: [Joint: SIMD3<Float>] = [:]
        for (joint, upright) in reading.joints {
            let sensor = CGPoint(x: upright.y, y: 1 - upright.x).applying(transform)
            let screen = CGPoint(x: sensor.x * view.bounds.width, y: sensor.y * view.bounds.height)
            guard let ray = view.ray(through: screen) else { continue }
            let target = ray.origin + normalize(ray.direction) * distance
            let previous = smoothed[joint] ?? target
            placed[joint] = previous + (target - previous) * 0.55
        }
        smoothed = placed
        points = placed
        root.isEnabled = true

        for (joint, sphere) in spheres {
            guard let position = placed[joint] else { sphere.isEnabled = false; continue }
            sphere.isEnabled = true
            let old = sphere.position(relativeTo: nil)
            sphere.setPosition(position, relativeTo: nil)
            if sphere.components.has(PhysicsBodyComponent.self) {
                // The tip's speed, so what it hits is pushed as hard as it was struck.
                sphere.components.set(PhysicsMotionComponent(linearVelocity: (position - old) / dt))
            }
        }
        if let thumb = placed[HandJoint.thumbTip], let finger = placed[HandJoint.indexTip] {
            pinch = (thumb + finger) / 2
        }
        if let thumb = reading.joints[HandJoint.thumbTip], let finger = reading.joints[HandJoint.indexTip] {
            let upright = CGPoint(x: (thumb.x + finger.x) / 2, y: (thumb.y + finger.y) / 2)
            let sensor = CGPoint(x: upright.y, y: 1 - upright.x).applying(transform)
            pinchOnScreen = CGPoint(x: sensor.x * view.bounds.width, y: sensor.y * view.bounds.height)
        }
        // Held until the fingers clearly open (so a hold doesn't flicker).
        let wasPinched = pinched
        pinched = wasPinched ? reading.pinchRatio < 0.45 : reading.pinchRatio < 0.3
        if pinched != wasPinched {
            for tip in [HandJoint.thumbTip, HandJoint.indexTip] {
                spheres[tip]?.model?.materials = [UnlitMaterial(color: pinched ? UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1) : .white)]
            }
        }
    }
}
