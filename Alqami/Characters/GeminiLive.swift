import AVFoundation
import Foundation
import Observation
import Security

/// Where the characters' Gemini Live voice comes from, set in the Guide's settings: Alqami 8's key keeper (a
/// Cloudflare worker that hands out short-lived tokens, worker/token-worker.js), or a Gemini API key kept in the
/// iPhone's Keychain. With neither, the characters use the on-device voice and Apple Intelligence.
@Observable
final class GeminiSettings {
    var keeperURL: String { didSet { UserDefaults.standard.set(keeperURL, forKey: "gemini.keeper") } }
    private(set) var hasKey: Bool

    init() {
        keeperURL = UserDefaults.standard.string(forKey: "gemini.keeper") ?? ""
        hasKey = Keychain.read("gemini.key") != nil
    }

    var isConfigured: Bool { !keeperURL.trimmingCharacters(in: .whitespaces).isEmpty || hasKey }

    func setKey(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { Keychain.delete("gemini.key") } else { Keychain.write("gemini.key", trimmed) }
        hasKey = !trimmed.isEmpty
    }

    /// The Live socket's address: a fresh one-session token from the keeper when there is one, else the key.
    nonisolated static func liveURL(keeper: String, key: String?) async throws -> URL {
        let base = "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent"
        let keeper = keeper.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        if !keeper.isEmpty, let tokenURL = URL(string: "\(keeper)/token") {
            var request = URLRequest(url: tokenURL)
            // The keeper only answers Alqami's own site.
            request.setValue("https://isaacrow.github.io", forHTTPHeaderField: "Origin")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let token = (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["token"] as? String,
                  let encoded = token.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let url = URL(string: "\(base)Constrained?access_token=\(encoded)") else { throw URLError(.userAuthenticationRequired) }
            return url
        }
        guard let key, let url = URL(string: "\(base)?key=\(key)") else { throw URLError(.userAuthenticationRequired) }
        return url
    }
}

/// A tiny Keychain wrapper for the visitor's own API key.
nonisolated enum Keychain {
    static func write(_ account: String, _ value: String) {
        delete(account)
        let item: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: account,
                                   kSecAttrService as String: "net.alqami.app", kSecValueData as String: Data(value.utf8),
                                   kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        SecItemAdd(item as CFDictionary, nil)
    }

    static func read(_ account: String) -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: account,
                                    kSecAttrService as String: "net.alqami.app", kSecReturnData as String: true]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(_ account: String) {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: account,
                                    kSecAttrService as String: "net.alqami.app"]
        SecItemDelete(query as CFDictionary)
    }
}

/// A live spoken conversation with Gemini, as Alqami 8's characters have (src/character/liveVoice.ts): the
/// microphone streams continuously with echo cancellation, the character answers in his own voice (played
/// through an audio engine whose loudness opens the bust's jaw), and the visitor can interrupt him.
nonisolated final class GeminiLive: NSObject, @unchecked Sendable, URLSessionWebSocketDelegate {
    static let model = "models/gemini-3.8-live"

    struct Callbacks: Sendable {
        var onState: @Sendable @MainActor (String) -> Void
        var onVisitorWords: @Sendable @MainActor (String) -> Void
        var onHisWords: @Sendable @MainActor (String, Bool) -> Void
        var onError: @Sendable @MainActor (String) -> Void
    }

    private let lock = NSLock()
    private let voice: String
    private let instruction: String
    private let greeting: String
    private let callbacks: Callbacks
    private var socket: URLSessionWebSocketTask?
    private var session: URLSession?
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 24_000, channels: 1, interleaved: false)!
    private let micFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!
    private var converter: AVAudioConverter?
    private var _level: Float = 0
    private var hisWords = ""
    private var running = false

    init(voice: String, instruction: String, greeting: String, callbacks: Callbacks) {
        self.voice = voice
        self.instruction = instruction
        self.greeting = greeting
        self.callbacks = callbacks
        super.init()
    }

    /// Loudness of the character's voice now, 0…1.
    var level: Float { lock.withLock { _level } }

    func start(keeper: String, key: String?) async {
        do {
            let url = try await GeminiSettings.liveURL(keeper: keeper, key: key)
            try startAudio()
            let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
            let socket = session.webSocketTask(with: url)
            lock.withLock {
                self.session = session
                self.socket = socket
                running = true
            }
            socket.resume()
            try await send(setupMessage())
            receive()
        } catch {
            let message = error.localizedDescription
            await callbacks.onError(message)
        }
    }

    func stop() {
        lock.withLock { running = false }
        socket?.cancel(with: .normalClosure, reason: nil)
        engine.inputNode.removeTap(onBus: 0)
        engine.mainMixerNode.removeTap(onBus: 0)
        player.stop()
        engine.stop()
    }

    /// Something the visitor typed, or a cue (e.g. "greet the visitor").
    func sendText(_ text: String) {
        Task { try? await send(["realtimeInput": ["text": text]]) }
    }

    /// What the camera sees now (JPEG), so the model can talk about it: Gemini Live's real-time video input.
    func sendFrame(jpeg: Data) {
        guard lock.withLock({ running }) else { return }
        Task { try? await send(["realtimeInput": ["video": ["data": jpeg.base64EncodedString(), "mimeType": "image/jpeg"]]]) }
    }

    // MARK: Socket

    private func setupMessage() -> [String: Any] {
        [
            "setup": [
                "model": Self.model,
                "generationConfig": [
                    "responseModalities": ["AUDIO"],
                    "speechConfig": ["voiceConfig": ["prebuiltVoiceConfig": ["voiceName": voice]]],
                ],
                "systemInstruction": ["parts": [["text": instruction]]],
                "inputAudioTranscription": [String: Any](),
                "outputAudioTranscription": [String: Any](),
                // Arabic speakers pause mid-sentence: wait about a second of quiet before answering (Alqami 8's tuning).
                "realtimeInputConfig": ["automaticActivityDetection": [
                    "startOfSpeechSensitivity": "START_SENSITIVITY_LOW", "endOfSpeechSensitivity": "END_SENSITIVITY_LOW",
                    "prefixPaddingMs": 300, "silenceDurationMs": 1000,
                ]],
                "contextWindowCompression": ["slidingWindow": [String: Any]()],
            ],
        ]
    }

    private func send(_ object: [String: Any]) async throws {
        guard let socket = lock.withLock({ socket }) else { return }
        let data = try JSONSerialization.data(withJSONObject: object)
        try await socket.send(.string(String(decoding: data, as: UTF8.self)))
    }

    private func receive() {
        guard let socket = lock.withLock({ running ? socket : nil }) else { return }
        socket.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                let data: Data?
                switch message {
                case .string(let text): data = Data(text.utf8)
                case .data(let raw): data = raw
                @unknown default: data = nil
                }
                if let data { self.handle(data) }
                self.receive()
            case .failure(let error):
                if self.lock.withLock({ self.running }) {
                    let message = error.localizedDescription
                    Task { @MainActor in self.callbacks.onError(message) }
                }
            }
        }
    }

    private func handle(_ data: Data) {
        guard let message = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        if message["setupComplete"] != nil {
            Task { @MainActor in self.callbacks.onState("listening") }
            sendText(greeting)
        }
        guard let content = message["serverContent"] as? [String: Any] else { return }
        if content["interrupted"] as? Bool == true {
            player.stop()
            player.play()
            lock.withLock { _level = 0 }
        }
        if let words = (content["inputTranscription"] as? [String: Any])?["text"] as? String {
            Task { @MainActor in self.callbacks.onVisitorWords(words) }
        }
        if let words = (content["outputTranscription"] as? [String: Any])?["text"] as? String {
            let all = lock.withLock { () -> String in
                hisWords += words
                return hisWords
            }
            Task { @MainActor in self.callbacks.onHisWords(all, false) }
        }
        let parts = ((content["modelTurn"] as? [String: Any])?["parts"] as? [[String: Any]]) ?? []
        for part in parts {
            if let inline = part["inlineData"] as? [String: Any], let base64 = inline["data"] as? String,
               let pcm = Data(base64Encoded: base64) {
                play(pcm)
            }
        }
        if content["turnComplete"] as? Bool == true {
            let all = lock.withLock { () -> String in let all = hisWords; hisWords = ""; return all }
            Task { @MainActor in self.callbacks.onHisWords(all, true) }
        }
    }

    // MARK: Audio

    private func startAudio() throws {
        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try audio.setActive(true)
        let input = engine.inputNode
        try? input.setVoiceProcessingEnabled(true) // echo cancellation, so he doesn't hear himself
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: outFormat)
        engine.mainMixerNode.installTap(onBus: 0, bufferSize: 512, format: nil) { [weak self] buffer, _ in self?.measure(buffer) }

        let inputFormat = input.outputFormat(forBus: 0)
        converter = AVAudioConverter(from: inputFormat, to: micFormat)
        input.installTap(onBus: 0, bufferSize: 2048, format: inputFormat) { [weak self] buffer, _ in self?.stream(buffer) }
        engine.prepare()
        try engine.start()
        player.play()
    }

    /// Microphone → 16 kHz 16-bit mono → base64 → the socket.
    private func stream(_ buffer: AVAudioPCMBuffer) {
        guard lock.withLock({ running }), let converter else { return }
        let ratio = micFormat.sampleRate / buffer.format.sampleRate
        guard let out = AVAudioPCMBuffer(pcmFormat: micFormat, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 16) else { return }
        nonisolated(unsafe) var fed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if fed { status.pointee = .noDataNow; return nil }
            fed = true
            status.pointee = .haveData
            return buffer
        }
        guard error == nil, out.frameLength > 0, let samples = out.int16ChannelData?[0] else { return }
        let data = Data(bytes: samples, count: Int(out.frameLength) * 2)
        let message: [String: Any] = ["realtimeInput": ["audio": ["data": data.base64EncodedString(), "mimeType": "audio/pcm;rate=16000"]]]
        Task { try? await self.send(message) }
    }

    /// His voice: 24 kHz 16-bit mono from the socket.
    private func play(_ pcm: Data) {
        let count = pcm.count / 2
        guard count > 0, let buffer = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: AVAudioFrameCount(count)),
              let channel = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = AVAudioFrameCount(count)
        pcm.withUnsafeBytes { raw in
            for i in 0..<count { channel[i] = Float(raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self)) / 32768 }
        }
        player.scheduleBuffer(buffer)
        if !player.isPlaying { player.play() }
    }

    private func measure(_ buffer: AVAudioPCMBuffer) {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        var sum: Float = 0
        for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
        let rms = sqrt(sum / Float(buffer.frameLength))
        lock.withLock { _level = min(1, rms * 9) }
    }
}

/// Text answers from Gemini, for the guide and the characters when Apple Intelligence doesn't speak the visitor's
/// language (Arabic, Persian, Urdu…). With a key: the REST API. With only the key keeper: a text-only Live session
/// (the keeper's tokens open Live sessions). Returns nil on any failure, so the caller falls back to the records.
nonisolated final class GeminiText: @unchecked Sendable {
    private let lock = NSLock()
    private let instruction: String
    private let keeper: String
    private let key: String?
    private var history: [[String: Any]] = []
    private var socket: URLSessionWebSocketTask?

    init(instruction: String, keeper: String, key: String?) {
        self.instruction = instruction
        self.keeper = keeper
        self.key = key
    }

    func ask(_ prompt: String) async -> String? {
        if let key, !key.isEmpty { return await rest(prompt, key: key) }
        if !keeper.trimmingCharacters(in: .whitespaces).isEmpty { return await live(prompt) }
        return nil
    }

    /// A question about a photo (JPEG). Needs the visitor's own Gemini key (the live connection takes text only here).
    func ask(_ prompt: String, jpeg: Data) async -> String? {
        guard let key, !key.isEmpty,
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent") else { return nil }
        let body: [String: Any] = [
            "systemInstruction": ["parts": [["text": instruction]]],
            "contents": [["role": "user", "parts": [
                ["inlineData": ["mimeType": "image/jpeg", "data": jpeg.base64EncodedString()]],
                ["text": prompt],
            ]]],
            "generationConfig": ["temperature": 0.2, "maxOutputTokens": 700],
        ]
        var request = URLRequest(url: url, timeoutInterval: 45)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        request.httpBody = data
        guard let (reply, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: reply) as? [String: Any],
              let parts = ((json["candidates"] as? [[String: Any]])?.first?["content"] as? [String: Any])?["parts"] as? [[String: Any]]
        else { return nil }
        let text = parts.compactMap { $0["text"] as? String }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    // MARK: REST (generateContent)

    private func rest(_ prompt: String, key: String) async -> String? {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent") else { return nil }
        let turns: [[String: Any]] = lock.withLock { history } + [["role": "user", "parts": [["text": prompt]]]]
        let body: [String: Any] = [
            "systemInstruction": ["parts": [["text": instruction]]],
            "contents": turns,
            "generationConfig": ["temperature": 0.4, "maxOutputTokens": 400],
        ]
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        request.httpBody = data
        guard let (reply, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: reply) as? [String: Any],
              let parts = ((json["candidates"] as? [[String: Any]])?.first?["content"] as? [String: Any])?["parts"] as? [[String: Any]]
        else { return nil }
        let text = parts.compactMap { $0["text"] as? String }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        remember(prompt, text)
        return text.isEmpty ? nil : text
    }

    private func remember(_ prompt: String, _ reply: String) {
        lock.withLock {
            history.append(["role": "user", "parts": [["text": prompt]]])
            history.append(["role": "model", "parts": [["text": reply]]])
            if history.count > 12 { history.removeFirst(history.count - 12) }
        }
    }

    // MARK: Live, text only

    private func live(_ prompt: String) async -> String? {
        do {
            let socket = try await openLive()
            let turn: [String: Any] = ["clientContent": ["turns": [["role": "user", "parts": [["text": prompt]]]], "turnComplete": true]]
            let data = try JSONSerialization.data(withJSONObject: turn)
            try await socket.send(.string(String(decoding: data, as: UTF8.self)))
            var text = ""
            while true {
                let message = try await socket.receive()
                guard let json = Self.json(message), let content = json["serverContent"] as? [String: Any] else { continue }
                let parts = ((content["modelTurn"] as? [String: Any])?["parts"] as? [[String: Any]]) ?? []
                text += parts.compactMap { $0["text"] as? String }.joined()
                if content["turnComplete"] as? Bool == true { break }
            }
            let reply = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return reply.isEmpty ? nil : reply
        } catch {
            lock.withLock { socket = nil }
            return nil
        }
    }

    private func openLive() async throws -> URLSessionWebSocketTask {
        if let open = lock.withLock({ socket }), open.state == .running { return open }
        let url = try await GeminiSettings.liveURL(keeper: keeper, key: nil)
        let task = URLSession.shared.webSocketTask(with: url)
        task.resume()
        let setup: [String: Any] = ["setup": [
            "model": GeminiLive.model,
            "generationConfig": ["responseModalities": ["TEXT"]],
            "systemInstruction": ["parts": [["text": instruction]]],
        ]]
        let data = try JSONSerialization.data(withJSONObject: setup)
        try await task.send(.string(String(decoding: data, as: UTF8.self)))
        while true {
            let message = try await task.receive()
            if Self.json(message)?["setupComplete"] != nil { break }
        }
        lock.withLock { socket = task }
        return task
    }

    private static func json(_ message: URLSessionWebSocketTask.Message) -> [String: Any]? {
        let data: Data
        switch message {
        case .string(let text): data = Data(text.utf8)
        case .data(let raw): data = raw
        @unknown default: return nil
        }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}
