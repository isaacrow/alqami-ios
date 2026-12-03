import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Talk with al-Jawahiri, al-Mutanabbi or al-Waili in your room, as in Alqami 8: the scanned bust hovers in the air
/// about 1.3 m away over a soft glow, turns to look at you, and answers aloud with his mouth moving to his voice.
///
/// - Voice: Gemini Live when it's set up in the Guide's settings (a live conversation; you can interrupt him), else
///   on-device speech recognition, Apple Intelligence and the best installed voice.
/// - Move him with one finger, spin him with two (or pinch in the air and move your hand), pinch to resize; tap to
///   bring him back in front of you. Mirror mode copies your head and mouth (front-camera face tracking).
struct CharacterStageView: View {
    let persona: Persona
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @Environment(GeminiSettings.self) private var gemini
    @State private var model: CharacterStageModel?
    @State private var listener = SpeechListener()
    @State private var typing = false
    @State private var draft = ""
    @State private var dragLast: CGSize = .zero
    @State private var zoomLast: CGFloat = 1
    @State private var twistLast: Angle = .zero

    var body: some View {
        ZStack {
            if let model {
                StageContainer(model: model)
                    .arSurface()
                    .onTapGesture { model.summon() }
                    .gesture(moveGesture(model))
                    .simultaneousGesture(zoomGesture(model))
                    .simultaneousGesture(twistGesture(model))
                HandIndicator(hand: model.hands.hand)
            }
        }
        .overlay(alignment: .top) { header }
        .overlay(alignment: .bottom) { controls }
        .overlay { if model?.cameraStuck == true { CameraStuckBanner { model?.retryCamera() } } }
        .onAppear {
            if model == nil {
                let chat = GuideChat(persona: persona, topic: .none, artifacts: artifacts, monuments: monuments, language: settings.language, gemini: gemini)
                model = CharacterStageModel(persona: persona, chat: chat, language: settings.language, gemini: gemini)
            }
        }
        .onDisappear {
            listener.finish()
            model?.stop()
        }
        .alert(settings.t("اكتب سؤالك", "Type your question"), isPresented: $typing) {
            TextField(settings.t("سؤالك", "Your question"), text: $draft)
            Button(settings.t("إرسال", "Send")) {
                let question = draft
                draft = ""
                model?.ask(question)
            }
            Button(settings.t("إلغاء", "Cancel"), role: .cancel) {}
        }
        .statusBarHidden()
    }

    // MARK: Gestures

    private func moveGesture(_ model: CharacterStageModel) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                let delta = CGSize(width: value.translation.width - dragLast.width, height: value.translation.height - dragLast.height)
                dragLast = value.translation
                model.move(by: delta)
            }
            .onEnded { _ in dragLast = .zero }
    }

    private func zoomGesture(_ model: CharacterStageModel) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                model.resize(by: Float(value.magnification / zoomLast))
                zoomLast = value.magnification
            }
            .onEnded { _ in zoomLast = 1 }
    }

    private func twistGesture(_ model: CharacterStageModel) -> some Gesture {
        RotateGesture()
            .onChanged { value in
                model.spin(by: Float((value.rotation - twistLast).radians))
                twistLast = value.rotation
            }
            .onEnded { _ in twistLast = .zero }
    }

    // MARK: Panels

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(persona.name(settings.language)).font(.headline)
                Text(persona.about(settings.language)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                HStack(spacing: Theme.Spacing.s) {
                    // Always on screen: this is a recreation, not the person (EU AI Act Art. 50 practice).
                    Label(settings.t("محاكاة بالذكاء الاصطناعي", "AI recreation"), systemImage: "sparkles")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.gold.opacity(0.2), in: .capsule)
                    if let model {
                        Label(model.usesGemini ? "Gemini Live" : settings.t("على الجهاز", "On device"),
                              systemImage: model.usesGemini ? "waveform.circle" : "iphone")
                            .font(.caption2).foregroundStyle(Theme.gold)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel()
            GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
        }
        .padding(.horizontal, Theme.Spacing.l)
    }

    @ViewBuilder
    private var controls: some View {
        if let model {
            VStack(spacing: Theme.Spacing.m) {
                if !caption(model).isEmpty {
                    ScrollView {
                        Text(caption(model))
                            .font(.callout)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }
                    .frame(maxHeight: 130)
                    .fixedSize(horizontal: false, vertical: true)
                    .glassPanel()
                }
                HStack(spacing: Theme.Spacing.xl) {
                    if model.supportsFace {
                        GlassIconButton(systemImage: model.mirror ? "face.smiling.inverse" : "face.smiling",
                                        label: settings.t("قلّد وجهي", "Mirror my face")) { model.mirror.toggle() }
                    } else {
                        Color.clear.frame(width: Theme.controlSize, height: Theme.controlSize)
                    }
                    if model.usesGemini {
                        // A live conversation: he's always listening; the button pauses and resumes him.
                        Button {
                            model.toggleLive()
                        } label: {
                            Image(systemName: model.liveActive ? "waveform" : "mic.slash.fill")
                                .font(.title.weight(.semibold))
                                .symbolEffect(.variableColor.iterative, isActive: model.liveActive)
                                .frame(width: 76, height: 76)
                        }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                        .clipShape(.circle)
                        .accessibilityLabel(model.liveActive ? settings.t("إيقاف المحادثة", "Pause the conversation") : settings.t("تحدّث", "Talk"))
                    } else {
                        Button {
                            if listener.isListening {
                                listener.finish()
                            } else {
                                model.stopSpeaking()
                                listener.start(language: settings.language) { question in model.ask(question) }
                            }
                        } label: {
                            Image(systemName: listener.isListening ? "waveform" : "mic.fill")
                                .font(.title.weight(.semibold))
                                .symbolEffect(.variableColor.iterative, isActive: listener.isListening)
                                .frame(width: 76, height: 76)
                        }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                        .clipShape(.circle)
                        .disabled(model.status != .ready)
                        .accessibilityLabel(settings.t("تحدّث", "Speak"))
                    }
                    GlassIconButton(systemImage: "keyboard", label: settings.t("اكتب", "Type")) { typing = true }
                        .disabled(model.status != .ready)
                }
            }
            .padding(Theme.Spacing.l)
        }
    }

    private func caption(_ model: CharacterStageModel) -> String {
        if listener.isListening { return listener.heard.isEmpty ? settings.t("أستمع…", "Listening…") : listener.heard }
        if let problem = listener.problem { return problem }
        switch model.status {
        case .loading: return settings.t("تحضير الشخصية…", "Preparing the character…")
        case .failed(let reason): return reason
        case .ready:
            if model.thinking { return settings.t("يفكّر…", "Thinking…") }
            if !model.visitorWords.isEmpty, model.subtitle.isEmpty { return "« \(model.visitorWords) »" }
            return model.subtitle
        }
    }
}

@Observable
final class CharacterStageModel {
    enum Status: Equatable { case loading, ready, failed(String) }

    let persona: Persona
    private(set) var status: Status = .loading
    private(set) var subtitle = ""
    private(set) var visitorWords = ""
    private(set) var thinking = false
    private(set) var cameraStuck = false
    private(set) var liveActive = false
    let usesGemini: Bool
    let supportsFace = ARWorldTrackingConfiguration.supportsUserFaceTracking
    /// Copy the visitor's head and mouth (front-camera face tracking) instead of speaking.
    var mirror = false
    let hands = HandGestures()

    @ObservationIgnored private let chat: GuideChat
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let gemini: GeminiSettings
    @ObservationIgnored private let voice = CharacterVoice()
    @ObservationIgnored private var live: GeminiLive?
    @ObservationIgnored private let delegate = StageSessionDelegate()
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private var bust: CharacterBust?
    /// Hovers in the air: the anchor sits where he floats; the glow below him.
    @ObservationIgnored private let anchor = AnchorEntity(world: .zero)
    @ObservationIgnored private let floater = Entity()
    @ObservationIgnored private var frameUpdates: (any Cancellable)?
    @ObservationIgnored private var jaw: Float = 0
    @ObservationIgnored private var spinOffset: Float = 0
    @ObservationIgnored private var size: Float = 1
    @ObservationIgnored private var face: FaceReading?
    @ObservationIgnored private var clock: Float = 0
    @ObservationIgnored private var greeted = false

    init(persona: Persona, chat: GuideChat, language: AppLanguage, gemini: GeminiSettings) {
        self.persona = persona
        self.chat = chat
        self.language = language
        self.gemini = gemini
        usesGemini = gemini.isConfigured
    }

    func start(in view: ARView) {
        self.view = view
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        if supportsFace { config.userFaceTrackingEnabled = true }
        self.config = config
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }

        let light = AnchorEntity(world: .zero)
        light.addChild(RealityToolkit.makeSun(hour: 11))
        view.scene.addAnchor(light)
        anchor.addChild(floater)
        floater.addChild(Self.glow())
        view.scene.addAnchor(anchor)

        delegate.onFace = { [weak self] reading in self?.face = reading }
        delegate.onHand = { [weak self] reading in self?.hands.handle(reading) }
        delegate.attach(to: view.session)
        hands.onDrag = { [weak self] delta in
            self?.spin(by: Float(delta.dx) * 5)
            self?.move(by: CGSize(width: 0, height: delta.dy * 500))
        }
        hands.onTap = { [weak self] in self?.summon() }

        frameUpdates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.animate(Float(event.deltaTime))
        }
        loadBust()
    }

    func stop() {
        voice.stop()
        live?.stop()
        frameUpdates?.cancel()
        view?.session.pause()
    }

    func retryCamera() {
        guard let view, let config else { return }
        cameraStuck = false
        ARCameraWatchdog.restart(view.session, with: config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
    }

    private func loadBust() {
        guard let rig = CharacterRig.rig(for: persona),
              let url = Bundle.main.url(forResource: rig.file, withExtension: "glb"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            status = .failed("This character's bust isn't in the app.")
            return
        }
        do {
            let bust = try CharacterBust(rig: rig, data: data)
            floater.addChild(bust.entity)
            // The bust's base sits a little above the glow.
            bust.entity.position = [0, 0.04, 0]
            self.bust = bust
            status = .ready
            Task {
                try? await Task.sleep(for: .milliseconds(600)) // let tracking settle before placing him
                summon()
                greet()
            }
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    // MARK: Placing and handling

    /// Brings him to hover about 1.3 m in front of the visitor, his face at their eye level.
    func summon() {
        guard let view, bust != nil else { return }
        let camera = view.cameraTransform
        var forward = camera.rotation.act([0, 0, -1])
        forward.y = 0
        forward = simd_length(forward) > 0.01 ? simd_normalize(forward) : [0, 0, -1]
        let height = (bust?.height ?? 0.5)
        let target = camera.translation + forward * 1.3 + [0, -height * 0.75, 0]
        anchor.move(to: Transform(translation: target), relativeTo: nil, duration: 0.5, timingFunction: .easeInOut)
        spinOffset = 0
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    /// One-finger drag: sideways and up/down in front of the visitor.
    func move(by screen: CGSize) {
        guard let view else { return }
        let rotation = view.cameraTransform.rotation
        let right = rotation.act([1, 0, 0])
        let delta = right * Float(screen.width) * 0.003 + SIMD3<Float>(0, -Float(screen.height) * 0.003, 0)
        anchor.position += delta
    }

    func spin(by radians: Float) { spinOffset += radians }

    func resize(by factor: Float) {
        size = min(max(size * factor, 0.3), 3)
        floater.scale = SIMD3(repeating: size)
    }

    // MARK: Talking

    private func greet() {
        guard !greeted else { return }
        greeted = true
        if usesGemini {
            startLive()
        } else {
            let notice = language == .ar
                ? "تنبيه: هذا صوت محاكاة بالذكاء الاصطناعي لـ\(persona.name(.ar))، وليس الشخص نفسه. "
                : "Note: this is an AI recreation of \(persona.name(.en)), not the person. "
            let greeting = chat.unavailable.map { "\(persona.about(language)). \($0)" } ?? chat.lines.first?.text ?? ""
            say(notice + greeting)
        }
    }

    private func startLive() {
        guard let rig = CharacterRig.rig(for: persona) else { return }
        let ar = language == .ar
        let greeting = ar
            ? "[الزائر وصل للتو. ابدأ بقول إنك محاكاة بالذكاء الاصطناعي ولست الشخص نفسه، ثم حيّه بجملة قصيرة وعرّف بنفسك.]"
            : "[A visitor has just arrived. First say that you are an AI recreation, not the person himself, then greet them in one short sentence and introduce yourself.]"
        let callbacks = GeminiLive.Callbacks(
            onState: { [weak self] state in self?.liveActive = state == "listening" },
            onVisitorWords: { [weak self] words in
                self?.visitorWords = words
                self?.subtitle = ""
            },
            onHisWords: { [weak self] words, _ in self?.subtitle = words },
            onError: { [weak self] message in
                self?.liveActive = false
                self?.subtitle = (self?.language == .ar ? "تعذّر الاتصال بـ Gemini: " : "Couldn't reach Gemini: ") + message
            })
        let live = GeminiLive(voice: rig.geminiVoice, instruction: persona.instructions, greeting: greeting, callbacks: callbacks)
        self.live = live
        let keeper = gemini.keeperURL
        let key = Keychain.read("gemini.key")
        Task { await live.start(keeper: keeper, key: key) }
    }

    func toggleLive() {
        if liveActive {
            live?.stop()
            live = nil
            liveActive = false
        } else {
            startLive()
        }
    }

    func ask(_ question: String) {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, status == .ready else { return }
        visitorWords = question
        if let live {
            live.sendText(question)
            return
        }
        guard chat.unavailable == nil else {
            say(chat.unavailable ?? "")
            return
        }
        thinking = true
        subtitle = ""
        Task {
            await chat.ask(question)
            thinking = false
            if let reply = chat.lines.last, !reply.fromVisitor { say(reply.text) }
        }
    }

    func stopSpeaking() { voice.stop() }

    private func say(_ text: String) {
        subtitle = text
        guard !text.isEmpty else { return }
        voice.speak(text, language: language)
    }

    // MARK: Every frame

    private func animate(_ delta: Float) {
        guard let bust, let view else { return }
        clock += delta

        // The mouth: his voice's loudness (Gemini or on-device), or the visitor's own jaw in mirror mode.
        let level = live?.level ?? (voice.isSpeaking ? voice.level : 0)
        let target: Float = mirror ? (face?.jawOpen ?? 0) * 1.2 : min(1, level * 1.6)
        jaw += (target - jaw) * min(1, delta * (target > jaw ? 28 : 14))
        bust.setJaw(jaw)

        // Hovering: a slow rise and fall.
        floater.position.y = AccessibilityPrefs.comfort ? 0 : 0.025 * sin(clock * 1.1)

        // Facing the visitor plus any spin they gave him; breathing; mirror mode copies their head.
        let camera = view.cameraTransform.translation
        let here = anchor.position(relativeTo: nil)
        var yaw = atan2(camera.x - here.x, camera.z - here.z) + spinOffset
        var pitch: Float = 0.02 * sin(clock * 0.9)
        var roll: Float = 0.015 * sin(clock * 0.6)
        if mirror, let face {
            yaw += face.yaw
            pitch += face.pitch
            roll += face.roll
        } else {
            yaw += 0.04 * sin(clock * 0.45)
        }
        let target3 = simd_quatf(angle: yaw, axis: [0, 1, 0]) * simd_quatf(angle: pitch, axis: [1, 0, 0]) * simd_quatf(angle: roll, axis: [0, 0, 1])
        bust.entity.orientation = simd_slerp(bust.entity.orientation, target3, min(1, delta * 4))
    }

    /// The soft glow he hovers above (as in Alqami 8).
    private static func glow() -> Entity {
        let glow = Entity()
        for (radius, alpha) in [(Float(0.16), 0.35), (0.24, 0.18), (0.34, 0.08)] {
            let disc = ModelEntity(mesh: .generatePlane(width: radius * 2, depth: radius * 2, cornerRadius: radius),
                                   materials: [UnlitMaterial(color: UIColor(red: 1, green: 0.8, blue: 0.45, alpha: CGFloat(alpha)))])
            glow.addChild(disc)
        }
        return glow
    }
}

/// The visitor's face from the front camera (ARKit user face tracking): how open their mouth is and how their
/// head is turned, mirrored so the character moves like a reflection.
nonisolated struct FaceReading: Sendable {
    let jawOpen: Float
    let yaw: Float
    let pitch: Float
    let roll: Float
}

/// Face anchors and camera frames (for the hand) on a background queue; results on the main actor.
final class StageSessionDelegate: NSObject, ARSessionDelegate {
    var onFace: (FaceReading?) -> Void = { _ in }
    var onHand: (HandReading?) -> Void = { _ in }
    private let queue = DispatchQueue(label: "net.alqami.stage", qos: .userInitiated)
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

    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        guard let face = anchors.compactMap({ $0 as? ARFaceAnchor }).first else { return }
        let jaw = face.blendShapes[.jawOpen]?.floatValue ?? 0
        // Head angles relative to the phone (the front camera looks at the visitor): the face's pose in camera space.
        let camera = session.currentFrame?.camera.transform ?? matrix_identity_float4x4
        let m = camera.inverse * face.transform
        let yaw = atan2(m.columns.2.x, m.columns.2.z)
        let pitch = asin(max(-1, min(1, -m.columns.2.y)))
        let roll = atan2(m.columns.0.y, m.columns.1.y)
        let reading = face.isTracked ? FaceReading(jawOpen: jaw, yaw: -yaw * 0.8, pitch: pitch * 0.8, roll: -roll * 0.6) : nil
        Task { @MainActor in self.onFace(reading) }
    }
}

private struct StageContainer: UIViewRepresentable {
    let model: CharacterStageModel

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
