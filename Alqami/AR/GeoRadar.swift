import AVFoundation
import SpriteKit
import UIKit

/// The radar in the corner of "Iraq around you", drawn with SpriteKit: you in the middle, north marked, each place a
/// dot at its true bearing (turning with the phone), nearer ones nearer the middle, the one you aim at bright.
final class GeoRadarScene: SKScene {
    /// (id, bearing in degrees, distance in metres), the phone's heading, and the id aimed at: set by the model.
    var places: [(String, Double, Double)] = []
    var heading: Double = 0
    var aimed: String?
    private var dots: [String: SKShapeNode] = [:]
    private let north = SKLabelNode(text: "N")
    private var built = false

    override func didMove(to view: SKView) {
        // Updates on the main thread, where the rest of the app is.
        view.isAsynchronous = false
        guard !built else { return }
        built = true
        backgroundColor = .clear
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        for radius in [22.0, 42.0, 62.0] {
            let ring = SKShapeNode(circleOfRadius: radius)
            ring.strokeColor = UIColor(white: 1, alpha: 0.18)
            ring.lineWidth = 1
            addChild(ring)
        }
        let me = SKShapeNode(circleOfRadius: 4)
        me.fillColor = .white
        me.strokeColor = .clear
        addChild(me)
        north.fontName = "SFProText-Bold"
        north.fontSize = 11
        north.fontColor = .white
        north.verticalAlignmentMode = .center
        addChild(north)
    }

    override func update(_ currentTime: TimeInterval) {
        guard built else { return }
        let turn = -heading * .pi / 180
        north.position = CGPoint(x: 56 * sin(turn), y: 56 * cos(turn))
        var seen = Set<String>()
        for (id, bearing, distance) in places {
            seen.insert(id)
            let dot = dots[id] ?? {
                let dot = SKShapeNode(circleOfRadius: 3)
                dot.strokeColor = .clear
                addChild(dot)
                dots[id] = dot
                return dot
            }()
            // 10 m at the middle, 300 km at the edge, on a log scale.
            let reach = min(1, max(0, log10(max(distance, 10) / 10) / log10(30_000)))
            let radius = 8 + 54 * reach
            let angle = (bearing - heading) * .pi / 180
            dot.position = CGPoint(x: radius * sin(angle), y: radius * cos(angle))
            dot.fillColor = id == aimed ? .white : UIColor(white: 1, alpha: 0.45)
            dot.setScale(id == aimed ? 1.7 : 1)
        }
        for (id, dot) in dots where !seen.contains(id) {
            dot.removeFromParent()
            dots[id] = nil
        }
    }
}

/// A short ping placed in 3D around your head (AVAudioEnvironmentNode, HRTF): it comes from where the place is.
nonisolated final class GeoPing: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let environment = AVAudioEnvironmentNode()
    private let player = AVAudioPlayerNode()
    private var buffer: AVAudioPCMBuffer?
    private var running = false

    private var prepared = false

    private func prepare() {
        guard !prepared else { return }
        prepared = true
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 13_000) else { return }
        buffer.frameLength = 13_000
        if let samples = buffer.floatChannelData?[0] {
            for index in 0..<13_000 {
                let t = Float(index) / 44_100
                samples[index] = sin(2 * .pi * 1_320 * t) * exp(-t * 14) * 0.5 + sin(2 * .pi * 1_980 * t) * exp(-t * 22) * 0.2
            }
        }
        self.buffer = buffer
        engine.attach(environment)
        engine.attach(player)
        engine.connect(player, to: environment, format: format)
        engine.connect(environment, to: engine.mainMixerNode, format: nil)
        player.renderingAlgorithm = .HRTFHQ
        player.reverbBlend = 0.2
        environment.reverbParameters.enable = true
        environment.reverbParameters.loadFactoryReverbPreset(.mediumHall)
        environment.listenerPosition = AVAudio3DPoint(x: 0, y: 0, z: 0)
    }

    /// `angle`: radians clockwise from straight ahead.
    func play(towards angle: Double) {
        prepare()
        guard let buffer else { return }
        if !running {
            try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            try? engine.start()
            running = engine.isRunning
        }
        guard running else { return }
        player.position = AVAudio3DPoint(x: Float(sin(angle) * 2), y: 0, z: Float(-cos(angle) * 2))
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    func stop() {
        player.stop()
        engine.stop()
        running = false
    }
}
