import RealityKit
import SwiftUI
import UIKit

/// Scans a real object into a 3D model on the iPhone with Apple's Object Capture (LiDAR iPhones and iPads):
/// guided capture with ObjectCaptureView, then on-device reconstruction with PhotogrammetrySession. The model is in
/// real metres, so it opens in AR at true size.
struct ObjectCaptureFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ScanLibrary.self) private var library

    enum Phase: Equatable {
        case capturing
        case reconstructing(Double)
        case done
        case failed(String)
    }

    @State private var session: ObjectCaptureSession?
    @State private var scan: ScannedObject?
    @State private var state: ObjectCaptureSession.CaptureState = .initializing
    @State private var phase: Phase = .capturing
    @State private var name = ""

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            switch phase {
            case .capturing:
                if let session {
                    ObjectCaptureView(session: session)
                        .ignoresSafeArea()
                }
            case .reconstructing(let fraction):
                VStack(spacing: Theme.Spacing.l) {
                    ProgressView(value: fraction)
                        .tint(Theme.gold)
                        .frame(width: 240)
                    Text(settings.t("بناء النموذج على جهازك… \(Int(fraction * 100))٪", "Building the model on your iPhone… \(Int(fraction * 100))%"))
                    Text(settings.t("أبقِ التطبيق مفتوحاً. قد يستغرق ذلك بضع دقائق.", "Keep the app open. This can take a few minutes."))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            case .done:
                VStack(spacing: Theme.Spacing.l) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(Theme.gold)
                    Text(settings.t("اكتمل النموذج", "Your model is ready")).font(.title2.weight(.bold))
                    TextField(settings.t("اسم القطعة", "Object name"), text: $name)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 280)
                    Button(settings.t("حفظ في الاستوديو", "Save to Studio")) { save() }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                }
                .padding()
            case .failed(let reason):
                ContentUnavailableView(settings.t("تعذّر المسح", "The scan didn't work"), systemImage: "exclamationmark.triangle",
                                       description: Text(reason))
            }
        }
        .overlay(alignment: .top) {
            HStack {
                if phase == .capturing { Text(instruction).font(.subheadline).glassPanel() }
                Spacer()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { close() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            if phase == .capturing { captureButtons.padding(Theme.Spacing.xl) }
        }
        .task { await begin() }
        .statusBarHidden()
    }

    private var instruction: String {
        switch state {
        case .initializing: settings.t("تشغيل الكاميرا…", "Starting the camera…")
        case .ready: settings.t("ضع القطعة على سطح مستوٍ ووجّه النقطة نحوها.", "Put the object on a plain surface and point the dot at it.")
        case .detecting: settings.t("اضبط الصندوق حول القطعة.", "Fit the box around the object.")
        case .capturing: settings.t("تجوّل ببطء حول القطعة دورة كاملة.", "Walk slowly all the way around the object.")
        case .finishing: settings.t("إنهاء الالتقاط…", "Finishing the capture…")
        case .completed: settings.t("اكتمل الالتقاط.", "Capture complete.")
        case .failed: settings.t("توقف الالتقاط.", "The capture stopped.")
        @unknown default: ""
        }
    }

    @ViewBuilder
    private var captureButtons: some View {
        switch state {
        case .ready:
            Button(settings.t("متابعة", "Continue")) { _ = session?.startDetecting() }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
        case .detecting:
            Button(settings.t("ابدأ الالتقاط", "Start capture")) { session?.startCapturing() }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
        case .capturing:
            HStack {
                Button(settings.t("دورة أخرى", "Another pass")) { session?.beginNewScanPass() }
                    .buttonStyle(.glass)
                Button(settings.t("إنهاء", "Finish")) { session?.finish() }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
            }
        default:
            EmptyView()
        }
    }

    // MARK: Flow

    private func begin() async {
        guard session == nil else { return }
        let scan = library.newScan(named: settings.t("مسح جديد", "New scan"))
        self.scan = scan
        let session = ObjectCaptureSession()
        var configuration = ObjectCaptureSession.Configuration()
        configuration.checkpointDirectory = scan.checkpointFolder
        session.start(imagesDirectory: scan.imagesFolder, configuration: configuration)
        self.session = session

        for await newState in session.stateUpdates {
            state = newState
            switch newState {
            case .completed:
                await reconstruct(scan)
                return
            case .failed(let error):
                phase = .failed(error.localizedDescription)
                return
            default:
                break
            }
        }
    }

    private func reconstruct(_ scan: ScannedObject) async {
        session = nil // release the camera before the heavy work
        phase = .reconstructing(0)
        do {
            var configuration = PhotogrammetrySession.Configuration()
            configuration.checkpointDirectory = scan.checkpointFolder
            let photogrammetry = try PhotogrammetrySession(input: scan.imagesFolder, configuration: configuration)
            try photogrammetry.process(requests: [.modelFile(url: scan.modelURL)])
            for try await output in photogrammetry.outputs {
                switch output {
                case .requestProgress(_, let fraction):
                    phase = .reconstructing(fraction)
                case .requestError(_, let error):
                    phase = .failed(error.localizedDescription)
                    return
                case .processingComplete:
                    phase = scan.hasModel ? .done : .failed(settings.t("لم يُنتج النموذج.", "No model was produced."))
                    return
                default:
                    break
                }
            }
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func save() {
        guard var scan else { return }
        scan.name = name.isEmpty ? settings.t("قطعة ممسوحة", "Scanned object") : name
        library.save(scan)
        library.discardPhotos(of: scan)
        dismiss()
    }

    private func close() {
        // Closing without saving throws the scan away (its photos can be hundreds of MB).
        session?.cancel()
        if let scan { library.delete(scan) }
        dismiss()
    }
}
