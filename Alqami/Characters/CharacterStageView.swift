import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Talk with al-Jawahiri, al-Mutanabbi or al-Waili in your room: the photo-scanned bust stands life-size on a
/// table, turns to look at you, listens, and answers aloud with its mouth moving to its own voice.
/// Face tracking (front camera) lets it mirror your head and mouth; your pinching hand turns it.
struct CharacterStageView: View {
    let persona: Persona
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @State private var model: CharacterStageModel?
    @State private var listener = SpeechListener()
    @State private var typing = false
    @State private var draft = ""

    var body: some View {
        ZStack {
            if let model {
                StageContainer(model: model)
                    .ignoresSafeArea()
                    .onTapGesture(coordinateSpace: .local) { point in model.place(at: point) }
                HandIndicator(hand: model.hands.hand)
            }
        }
        .overlay(alignment: .top) { header }
        .overlay(alignment: .bottom) { controls }
        .overlay { if model?.cameraStuck == true { CameraStuckBanner { model?.retryCamera() } } }
        .onAppear {
            if model == nil {
                let chat = GuideChat(persona: persona, topic: .none, artifacts: artifacts, monuments: monuments, language: settings.language)
                model = CharacterStageModel(persona: persona, chat: chat, language: settings.language)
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

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(persona.name(settings.language)).font(.headline)
                Text(persona.about(settings.language)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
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
                    .frame(maxHeight: 120)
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
                    .buttonStyle(.glassProminent)
                    .clipShape(.circle)
                    .disabled(model.status != .ready)
                    .accessibilityLabel(settings.t("تحدّث", "Speak"))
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
        case .aim: return settings.t("وجّه الكاميرا نحو طاولة أو الأرض واضغط ليظهر.", "Point at a table or the floor and tap to bring him in.")
        case .failed(let reason): return reason
        case .ready: return model.thinking ? settings.t("يفكّر…", "Thinking…") : model.subtitle
        }
    }
}

@Observable
final class CharacterStageModel {
    enum Status: Equatable { case loading, aim, ready, failed(String) }

    let persona: Persona
    private(set) var status: Status = .loading
    private(set) var subtitle = ""
    private(set) var thinking = false
    private(set) var cameraStuck = false
    let supportsFace = ARWorldTrackingConfiguration.supportsUserFaceTracking
    /// Copy the visitor's head and mouth (front-camera face tracking) instead of speaking.
    var mirror = false
    let hands = HandGestures()

    @ObservationIgnored private let chat: GuideChat
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let voice = CharacterVoice()
    @ObservationIgnored private let delegate = StageSessionDelegate()
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private var bust: CharacterBust?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private var frameUpdates: (any Cancellable)?
    @ObservationIgnored private var jaw: Float = 0
    @ObservationIgnored private var turn: Float = 0
    @ObservationIgnored private var face: FaceReading?
    @ObservationIgnored private var clock: Float = 0

    init(persona: Persona, chat: GuideChat, language: AppLanguage) {
        self.persona = persona
        self.chat = chat
        self.language = language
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

        let coaching = ARCoachingOverlayView()
        coaching.session = view.session
        coaching.goal = .horizontalPlane
        coaching.activatesAutomatically = true
        coaching.frame = view.bounds
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(coaching)

        let light = AnchorEntity(world: .zero)
        light.addChild(RealityToolkit.makeSun(hour: 11))
        view.scene.addAnchor(light)

        delegate.onFace = { [weak self] reading in self?.face = reading }
        delegate.onHand = { [weak self] reading in self?.hands.handle(reading) }
        delegate.attach(to: view.session)
        hands.onDrag = { [weak self] delta in self?.turn += Float(delta.dx) * 4 }

        frameUpdates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.animate(Float(event.deltaTime))
        }
        loadBust()
    }

    func stop() {
        voice.stop()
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
            bust = try CharacterBust(rig: rig, data: data)
            status = .aim
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    /// Stands the bust where the visitor tapped, turned to face them, and greets them.
    func place(at point: CGPoint) {
        guard let view, let bust, status == .aim || status == .ready,
              let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        anchor?.removeFromParent()
        let anchor = AnchorEntity(world: hit.worldTransform)
        anchor.addChild(bust.entity)
        view.scene.addAnchor(anchor)
        self.anchor = anchor
        turn = 0
        let firstTime = status == .aim
        status = .ready
        if firstTime {
            let greeting = chat.unavailable.map { "\(persona.about(language)). \($0)" } ?? chat.lines.first?.text ?? ""
            say(greeting)
        }
    }

    func ask(_ question: String) {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, status == .ready else { return }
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
        guard let bust, let view, let anchor else { return }
        clock += delta

        // The mouth: the voice's loudness, or the visitor's own jaw in mirror mode.
        let target: Float
        if mirror, let face {
            target = face.jawOpen * 1.2
        } else {
            target = voice.isSpeaking ? min(1, voice.level * 1.6) : 0
        }
        // Opens quickly, closes a little slower, like a real jaw.
        jaw += (target - jaw) * min(1, delta * (target > jaw ? 28 : 14))
        bust.setJaw(jaw)

        // The head: turned towards the visitor (plus their pinch), breathing gently; in mirror mode it copies them.
        let camera = view.cameraTransform.translation
        let here = anchor.position(relativeTo: nil)
        var yaw = atan2(camera.x - here.x, camera.z - here.z) + turn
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
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.renderOptions.insert(.disableMotionBlur)
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
    }
}
