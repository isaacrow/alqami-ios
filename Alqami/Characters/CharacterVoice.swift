import AVFoundation
import Observation
import Speech

/// The character's voice. The speech is synthesised into an audio engine rather than played directly, so the app
/// hears its own loudness and the jaw opens with every syllable, as Alqami 8's lip-sync does.
/// All audio callbacks run off the main thread, so this class is built outside the main actor.
nonisolated final class CharacterVoice: @unchecked Sendable {
    private let lock = NSLock()
    private let synthesizer = AVSpeechSynthesizer()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var format: AVAudioFormat?
    private var pending = 0
    private var _level: Float = 0

    init() {
        engine.attach(player)
    }

    /// Loudness of what is playing now, 0…1.
    var level: Float { lock.withLock { _level } }
    var isSpeaking: Bool { lock.withLock { pending > 0 } }

    func speak(_ text: String, language: AppLanguage, male: Bool = true) {
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = VoiceLibrary.chosenIdentifier(language) == nil ? VoiceLibrary.best(for: language, male: male) : VoiceLibrary.best(for: language)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * (language == .ar ? 0.9 : 0.97)
        utterance.pitchMultiplier = male ? 0.9 : 1
        try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try? AVAudioSession.sharedInstance().setActive(true)
        synthesizer.write(utterance) { [weak self] buffer in
            guard let self, let pcm = buffer as? AVAudioPCMBuffer, pcm.frameLength > 0 else { return }
            self.play(pcm)
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        player.stop()
        lock.withLock {
            pending = 0
            _level = 0
        }
    }

    private func play(_ incoming: AVAudioPCMBuffer) {
        guard let buffer = Self.floatBuffer(incoming) else { return }
        if format != buffer.format {
            engine.stop()
            engine.mainMixerNode.removeTap(onBus: 0)
            engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
            engine.mainMixerNode.installTap(onBus: 0, bufferSize: 512, format: nil) { [weak self] tapped, _ in
                self?.measure(tapped)
            }
            format = buffer.format
        }
        if !engine.isRunning { try? engine.start() }
        lock.withLock { pending += 1 }
        player.scheduleBuffer(buffer) { [weak self] in
            guard let self else { return }
            self.lock.withLock {
                self.pending = max(0, self.pending - 1)
                if self.pending == 0 { self._level = 0 }
            }
        }
        if !player.isPlaying { player.play() }
    }

    /// The synthesiser often hands out 16-bit samples; the engine and the level meter want 32-bit float.
    private static func floatBuffer(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        if buffer.format.commonFormat == .pcmFormatFloat32 { return buffer }
        guard let target = AVAudioFormat(standardFormatWithSampleRate: buffer.format.sampleRate,
                                         channels: buffer.format.channelCount),
              let converter = AVAudioConverter(from: buffer.format, to: target),
              let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: buffer.frameLength) else { return nil }
        do { try converter.convert(to: out, from: buffer) } catch { return nil }
        return out
    }

    private func measure(_ buffer: AVAudioPCMBuffer) {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        var sum: Float = 0
        for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
        let rms = sqrt(sum / Float(buffer.frameLength))
        lock.withLock { _level = min(1, rms * 9) }
    }

    /// A deep voice when there is one: premium, then enhanced, then any for the language.
    private static func voice(for language: AppLanguage, male: Bool) -> AVSpeechSynthesisVoice? {
        let prefix = language == .ar ? "ar" : "en"
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(prefix) }
        let gendered = voices.filter { $0.gender == (male ? .male : .female) }
        for pool in [gendered, voices] {
            if let best = pool.first(where: { $0.quality == .premium }) ?? pool.first(where: { $0.quality == .enhanced }) ?? pool.first {
                return best
            }
        }
        return AVSpeechSynthesisVoice(language: language.speechCode)
    }
}

/// Listens to the visitor's question on the device (Arabic or English), from Daldal's assistant.
@Observable
final class SpeechListener {
    private(set) var isListening = false
    private(set) var heard = ""
    private(set) var problem: String?

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var onFinish: (String) -> Void = { _ in }

    func start(language: AppLanguage, onFinish: @escaping (String) -> Void) {
        guard !isListening else { return }
        self.onFinish = onFinish
        Task {
            let speech = await Self.authorizeSpeech()
            let microphone = await AVAudioApplication.requestRecordPermission()
            guard speech == .authorized, microphone else {
                problem = language == .ar ? "اسمح بالتعرّف على الكلام والميكروفون من الإعدادات." : "Allow speech recognition and the microphone in Settings."
                return
            }
            guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language.speechCode)), recognizer.isAvailable else {
                problem = language == .ar ? "التعرّف على الكلام غير متاح الآن." : "Speech recognition isn't available right now."
                return
            }
            do { try begin(with: recognizer) } catch { problem = error.localizedDescription }
        }
    }

    func finish() {
        guard isListening else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil
        task?.cancel()
        task = nil
        isListening = false
        let text = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { onFinish(text) }
    }

    private func begin(with recognizer: SFSpeechRecognizer) throws {
        problem = nil
        heard = ""
        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try audio.setActive(true, options: .notifyOthersOnDeactivation)
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        self.request = request
        task = recognizer.recognitionTask(with: request, resultHandler: Self.handler { [weak self] text, done in
            Task { @MainActor in
                guard let self else { return }
                if let text { self.heard = text }
                if done { self.finish() }
            }
        })
        let input = engine.inputNode
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0), block: Self.tap(into: request))
        engine.prepare()
        try engine.start()
        isListening = true
    }

    // Speech and audio callbacks arrive on background queues, so they're built outside the main actor.
    nonisolated private static func authorizeSpeech() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { done in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0) }
        }
    }

    nonisolated private static func tap(into request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        nonisolated(unsafe) let request = request
        return { buffer, _ in request.append(buffer) }
    }

    nonisolated private static func handler(_ deliver: @escaping @Sendable (String?, Bool) -> Void)
        -> (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        { result, error in deliver(result?.bestTranscription.formattedString, result?.isFinal == true || error != nil) }
    }
}
