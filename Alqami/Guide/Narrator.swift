import AVFoundation
import Observation

/// Reads text aloud in Arabic or English with the best voice installed on the device.
@Observable
final class Narrator: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var isSpeaking = false
    /// Called when a reading ends by itself (not when stopped), e.g. to move a tour on.
    @ObservationIgnored var onFinish: () -> Void = {}
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
        // Headphones unplugged or disconnected mid-sentence: stop at once, so a quiet gallery isn't filled with sound.
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            guard reason == .oldDeviceUnavailable else { return }
            Task { @MainActor in self?.stop() }
        }
    }

    /// Headphones, AirPods, a hearing aid or a car: anything but the iPhone's own loudspeaker.
    static var hasPrivateAudio: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType != .builtInSpeaker && $0.portType != .builtInReceiver }
    }

    func speak(_ text: String, language: AppLanguage) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = VoiceLibrary.best(for: language)
        let speed = Float(UserDefaults.standard.object(forKey: "narration.speed") as? Double ?? 1)
        utterance.rate = min(AVSpeechUtteranceMaximumSpeechRate,
                             AVSpeechUtteranceDefaultSpeechRate * (language == .ar ? 0.92 : 1) * (0.7 + 0.3 * speed))
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        synthesizer.speak(utterance)
        isSpeaking = true
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    /// Premium, then enhanced, then any voice for the language.
    private static func bestVoice(for language: AppLanguage) -> AVSpeechSynthesisVoice? {
        let prefix = language == .ar ? "ar" : "en"
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(prefix) }
        return voices.first { $0.quality == .premium }
            ?? voices.first { $0.quality == .enhanced }
            ?? AVSpeechSynthesisVoice(language: language.speechCode)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.onFinish()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}
