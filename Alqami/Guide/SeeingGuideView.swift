import ARKit
import CoreImage
import Observation
import RealityKit
import SwiftUI
import UIKit

/// A guide that sees what you see: talk with the museum guide while it watches through your camera (Gemini Live's
/// real-time video and voice). Point at an object, an inscription, a detail of a dome, and ask "what is this?": it
/// answers aloud about what's actually in view, naming the collection's objects only when it's sure, and saying
/// plainly when it isn't. About one picture a second is sent while the conversation is open; nothing is kept.
struct SeeingGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(GeminiSettings.self) private var gemini
    @Environment(ArtifactStore.self) private var store
    @State private var model = SeeingGuideModel()

    var body: some View {
        ZStack {
            SeeingContainer(model: model).arSurface()
            if model.live {
                // A soft ring that pulses while the guide is listening and looking.
                Circle()
                    .strokeBorder(.white.opacity(0.7), lineWidth: 2)
                    .frame(width: 220, height: 220)
                    .scaleEffect(model.speaking ? 1.06 : 1)
                    .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: model.speaking)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(settings.t("المرشد يرى", "The guide sees")).font(.headline)
                        Text(settings.t("ذكاء اصطناعي", "AI")).font(.caption2.weight(.bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.white.opacity(0.2), in: .capsule)
                    }
                    Text(model.live
                         ? settings.t("وجّه الكاميرا واسأل بصوتك: «ما هذا؟»", "Point the camera and ask aloud: “What is this?”")
                         : settings.t("تحدّث مع المرشد وهو يرى ما تراه الكاميرا.", "Talk with the guide while it sees what your camera sees."))
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                if !model.visitorWords.isEmpty {
                    Text(model.visitorWords).font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                if !model.guideWords.isEmpty {
                    Text(model.guideWords).font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassPanel()
                }
                if let problem = model.problem {
                    Text(problem).font(.footnote).foregroundStyle(.secondary).glassPanel()
                }
                Button {
                    if model.live { model.end() } else { model.begin(gemini: gemini, language: settings.language, store: store) }
                } label: {
                    Label(model.live ? settings.t("أنهِ المحادثة", "End the conversation") : settings.t("ابدأ المحادثة", "Start talking"),
                          systemImage: model.live ? "stop.fill" : "waveform")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
                .controlSize(.large)
                .disabled(!gemini.isConfigured)
                if !gemini.isConfigured {
                    Text(settings.t("يحتاج Gemini: أضف المفتاح في إعدادات الصوت والذكاء.", "Needs Gemini: add the key in the voice and AI settings."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(Theme.Spacing.l)
        }
        .onDisappear { model.end(); model.stop() }
        .statusBarHidden()
    }
}

@Observable
final class SeeingGuideModel: NSObject, ARSessionDelegate {
    private(set) var live = false
    private(set) var speaking = false
    private(set) var guideWords = ""
    private(set) var visitorWords = ""
    private(set) var problem: String?

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var gemini: GeminiLive?
    @ObservationIgnored private let frames = FrameSender()

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        view.session.delegate = self
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
    }

    func stop() { view?.session.pause() }

    func begin(gemini settings: GeminiSettings, language: AppLanguage, store: ArtifactStore) {
        problem = nil
        let ar = language == .ar
        // The collection's names, so it can recognise them by sight and name them correctly.
        let names = store.artifacts.prefix(160).map { "\($0.itemCode): \($0.title.ar) / \($0.title.en)" }.joined(separator: "\n")
        let instruction = """
            You are the guide of the Al-Kafeel Museum at the shrine of al-Abbas in Karbala, inside the Alqami app. You can see \
            the visitor's camera in real time and hear them. Speak \(ar ? "Arabic" : "English") unless they speak another \
            language. Talk about what is actually in view: describe it, explain its craft, period and meaning. Name an object \
            of the collection only when you are confident it is one of these; otherwise say what you see and that you are not \
            sure which object it is. Never invent dates, owners or inscriptions. Keep answers short and warm, two or three \
            sentences, then let the visitor ask more. Never depict or impersonate the Prophet, the Imams or al-Abbas.
            The collection:
            \(names)
            """
        let greeting = ar ? "[الزائر فتح الكاميرا للتو. حيّه بجملة واحدة وقل إنك ترى ما يراه وإنك مرشد بالذكاء الاصطناعي.]"
                          : "[The visitor just opened the camera. Greet them in one sentence, saying you can see what they see and that you are an AI guide.]"
        let callbacks = GeminiLive.Callbacks(
            onState: { [weak self] state in
                self?.live = state == "listening" || state == "speaking" || state == "ready"
                self?.speaking = state == "speaking"
            },
            onVisitorWords: { [weak self] words in self?.visitorWords = words },
            onHisWords: { [weak self] words, _ in
                self?.guideWords = words
                self?.speaking = true
            },
            onError: { [weak self] message in
                self?.live = false
                self?.problem = (ar ? "تعذّر الاتصال: " : "Couldn't connect: ") + message
            })
        let live = GeminiLive(voice: "Orus", instruction: instruction, greeting: greeting, callbacks: callbacks)
        self.gemini = live
        self.live = true
        frames.target = live
        let keeper = settings.keeperURL
        let key = Keychain.read("gemini.key")
        Task { await live.start(keeper: keeper, key: key) }
        AccessibilityPrefs.describe(ar: "المرشد يرى الآن ما تراه الكاميرا.", en: "The guide can now see what your camera sees.")
    }

    func end() {
        frames.target = nil
        gemini?.stop()
        gemini = nil
        live = false
        speaking = false
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        frames.offer(UncheckedBuffer(buffer: frame.capturedImage), at: frame.timestamp)
    }
}

/// About one camera picture a second, upright, at most 768 px, as JPEG, to the live conversation.
nonisolated final class FrameSender: @unchecked Sendable {
    private let lock = NSLock()
    private var _target: GeminiLive?
    private var last: TimeInterval = 0
    private var busy = false
    private let context = CIContext()
    private let queue = DispatchQueue(label: "net.alqami.seeing", qos: .utility)

    var target: GeminiLive? {
        get { lock.withLock { _target } }
        set { lock.withLock { _target = newValue } }
    }

    func offer(_ frame: UncheckedBuffer, at time: TimeInterval) {
        let go = lock.withLock { () -> Bool in
            guard _target != nil, !busy, time - last >= 1 else { return false }
            busy = true
            last = time
            return true
        }
        guard go else { return }
        queue.async { [self] in
            defer { lock.withLock { busy = false } }
            let image = CIImage(cvPixelBuffer: frame.buffer).oriented(.right)
            let scale = min(1, 768 / max(image.extent.width, image.extent.height))
            let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let jpeg = context.jpegRepresentation(of: scaled, colorSpace: space, options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.6])
            else { return }
            target?.sendFrame(jpeg: jpeg)
        }
    }
}

private struct SeeingContainer: UIViewRepresentable {
    let model: SeeingGuideModel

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
