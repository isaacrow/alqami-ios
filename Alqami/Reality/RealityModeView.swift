import ARKit
import AVFoundation
import Observation
import RealityKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Reality mode: the camera picture redrawn live by an on-device AI model (see NeuralRealityEngine), blended over
/// the real view with a slider. Point it at ruins and see them reimagined.
struct RealityModeView: View {
    let focus: Monument?
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = RealityModeModel()
    @State private var importing = false

    var body: some View {
        ZStack {
            RealityContainer(model: model).arSurface()
            // The redrawn picture fills the screen without pushing the layout wider than it (which threw the
            // panels off the edges).
            Color.clear
                .overlay {
                    if let frame = model.frame {
                        Image(decorative: frame, scale: 1)
                            .resizable()
                            .scaledToFill()
                            .opacity(model.mix)
                    }
                }
                .clipped()
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .overlay(alignment: .top) { header }
        .overlay(alignment: .bottom) { controls }
        .overlay { if model.cameraStuck { CameraStuckBanner { model.retryCamera() } } }
        .onDisappear { model.stop() }
        .fileImporter(isPresented: $importing, allowedContentTypes: Self.modelTypes) { result in
            if case .success(let url) = result { model.install(url) }
        }
        .statusBarHidden()
    }

    private static let modelTypes: [UTType] = ["mlmodel", "mlpackage"].compactMap { UTType(filenameExtension: $0) }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(focus.map { settings.t("وضع الواقع · \($0.name(.ar))", "Reality mode · \($0.name(.en))") }
                     ?? settings.t("وضع الواقع", "Reality mode"))
                    .font(.headline)
                Text(engineLine).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel()
            Menu {
                Button(settings.t("تثبيت نموذج Core ML…", "Install a Core ML model…"), systemImage: "square.and.arrow.down") { importing = true }
                if model.stats.usingModel {
                    Button(settings.t("إزالة النموذج", "Remove the model"), systemImage: "trash", role: .destructive) { model.removeModel() }
                }
            } label: {
                Image(systemName: "cpu").font(.title3.weight(.semibold)).frame(width: Theme.controlSize - 12, height: Theme.controlSize - 12)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
        }
        .padding(.horizontal, Theme.Spacing.l)
    }

    private var engineLine: String {
        let stats = model.stats
        let rate = String(format: "%.1f fps · %.0f ms", stats.framesPerSecond, stats.milliseconds)
        if stats.usingModel {
            return "\(stats.modelName ?? "Core ML") · Neural Engine · \(rate)"
        }
        return settings.t("لا يوجد نموذج ذكاء اصطناعي: مظهر معاينة · \(rate)", "No AI model installed: preview look · \(rate)")
    }

    private var controls: some View {
        VStack(spacing: Theme.Spacing.s) {
            HStack {
                Text(settings.t("الواقع", "Real")).font(.caption)
                Slider(value: $model.mix, in: 0...1)
                Text(settings.t("المُعاد رسمه", "Redrawn")).font(.caption)
            }
            HStack {
                Text(settings.t("القوة", "Strength")).font(.caption)
                Slider(value: $model.strength, in: 0...1)
            }
            if let error = model.error { Text(error).font(.caption).foregroundStyle(.red) }
        }
        .glassPanel()
        .padding(Theme.Spacing.l)
    }
}

@Observable
final class RealityModeModel {
    private(set) var frame: CGImage?
    private(set) var stats = NeuralRealityEngine.Stats()
    private(set) var error: String?
    private(set) var cameraStuck = false
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    var mix: Double = 0.75
    var strength: Double = 0.6 { didSet { engine.strength = strength } }

    @ObservationIgnored private let engine = NeuralRealityEngine()
    @ObservationIgnored private let feeder: RealityFrameFeeder
    @ObservationIgnored private weak var view: ARView?

    init() {
        feeder = RealityFrameFeeder(engine: engine)
        let name = engine.loadModel()
        stats.usingModel = name != nil
        stats.modelName = name
    }

    func start(in view: ARView) {
        self.view = view
        guard ARWorldTrackingConfiguration.isSupported else { error = "AR isn't supported on this device."; return }
        let config = ARWorldTrackingConfiguration()
        // LiDAR depth for models with a depth input (Tesla conditions on its vision encoder's features; we have depth).
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth) {
            config.frameSemantics.insert(.smoothedSceneDepth)
        }
        self.config = config
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
        feeder.onFrame = { [weak self] frame in
            self?.frame = frame.image
            self?.stats = frame.stats
        }
        feeder.attach(to: view.session)
    }

    /// "Try again" after the camera failed to start.
    func retryCamera() {
        guard let view, let config else { return }
        cameraStuck = false
        ARCameraWatchdog.restart(view.session, with: config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
    }

    func stop() { view?.session.pause() }

    func install(_ url: URL) {
        Task {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let name = try await engine.install(from: url)
                if name == nil { error = "This model doesn't take an image and give an image (see docs/REALITY_MODE.md)." }
                stats.usingModel = name != nil
                stats.modelName = name
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func removeModel() {
        engine.removeInstalledModel()
        stats.usingModel = false
        stats.modelName = nil
    }
}

/// Hands camera frames to the engine on its own queue, dropping frames while it is busy.
final class RealityFrameFeeder: NSObject, ARSessionDelegate {
    var onFrame: (NeuralRealityEngine.Frame) -> Void = { _ in }
    private let queue = DispatchQueue(label: "net.alqami.reality", qos: .userInteractive)
    private nonisolated let engine: NeuralRealityEngine

    init(engine: NeuralRealityEngine) {
        self.engine = engine
    }

    func attach(to session: ARSession) {
        session.delegateQueue = queue
        session.delegate = self
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard engine.isReady() else { return }
        let depth = frame.smoothedSceneDepth?.depthMap ?? frame.sceneDepth?.depthMap
        guard let rendered = engine.render(camera: frame.capturedImage, depth: depth) else { return }
        Task { @MainActor in self.onFrame(rendered) }
    }
}

private struct RealityContainer: UIViewRepresentable {
    let model: RealityModeModel

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
    }
}
