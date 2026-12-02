import QuickLook
import RealityKit
import SwiftUI

/// Full-screen AR: a monument, statue or artifact standing in the room at its real size.
struct LifeSizeARView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(LocationService.self) private var location
    @State private var model: LifeSizeARModel
    @State private var dragStartCorrection: Double?
    @State private var showDiagnostics = false
    /// How many times the screen rebuilt itself on a fresh AR view after a black picture.
    @State private var attempt = 0
    /// The model file for Apple's own AR viewer (AR Quick Look), which always shows the camera.
    @State private var quickLook: URL?

    init(item: Placeable) {
        _model = State(initialValue: LifeSizeARModel(item: item))
    }

    var body: some View {
        ZStack {
            if let backdrop = model.backdrop {
                Image(uiImage: backdrop).resizable().scaledToFill().ignoresSafeArea().allowsHitTesting(false)
            }
            LifeSizeContainer(model: model, fresh: attempt > 0)
                .id(attempt)
                .arSurface()
                .onTapGesture(coordinateSpace: .local) { point in model.place(at: point) }
                .simultaneousGesture(alignGesture, including: model.isGeo ? .all : .subviews)
            HandIndicator(hand: model.hands.hand)
            if model.flash {
                Color.white.ignoresSafeArea().transition(.opacity)
            }
        }
        .overlay(alignment: .top) { header }
        .overlay(alignment: .bottom) { controls }
        .overlay {
            if model.cameraStuck {
                VStack(spacing: Theme.Spacing.m) {
                    CameraStuckBanner { model.retryCamera() }
                    // What the camera reports, so a screenshot shows the cause.
                    Text(model.diagnostics.isEmpty ? "no camera frames" : model.diagnostics)
                        .font(.caption2.monospaced())
                        .environment(\.layoutDirection, .leftToRight)
                        .padding(8)
                        .background(.black.opacity(0.75), in: .rect(cornerRadius: 10))
                        .padding(.horizontal)
                    Button(settings.t("افتحه في عارض Apple", "Open in Apple's AR viewer"), systemImage: "arkit") { openQuickLook() }
                        .buttonStyle(.glassProminent)
                }
            }
        }
        .quickLookPreview($quickLook)
        .animation(.smooth, value: model.status)
        .animation(.easeOut(duration: 0.15), value: model.flash)
        .onAppear { if model.item.site != nil { location.start() } }
        .onChange(of: location.location, initial: true) { _, newValue in
            if let newValue { model.update(location: newValue) }
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private func rebuild() {
        model.stop()
        model = LifeSizeARModel(item: model.item)
        attempt += 1
    }

    private func openQuickLook() {
        Task { quickLook = try? await model.item.load() }
    }

    /// On site, dragging sideways turns the scene around the visitor to fix compass error.
    private var alignGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                let start = dragStartCorrection ?? model.headingCorrection
                dragStartCorrection = start
                model.headingCorrection = start + Double(value.translation.width) * 0.08
            }
            .onEnded { _ in dragStartCorrection = nil }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.item.title).font(.headline).lineLimit(2)
                if let subtitle = model.item.subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                if let note = model.item.note {
                    Text(note).font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel()
            .onLongPressGesture { showDiagnostics.toggle() }
            .overlay(alignment: .bottom) {
                if showDiagnostics {
                    Text(model.diagnostics.isEmpty ? "no camera frames yet" : model.diagnostics)
                        .font(.caption2.monospaced())
                        .environment(\.layoutDirection, .leftToRight)
                        .padding(8)
                        .background(.black.opacity(0.75), in: .rect(cornerRadius: 10))
                        .offset(y: 44)
                        .textSelection(.enabled)
                }
            }
            // Apple's own AR viewer, always at hand in case this screen's camera stays black.
            GlassIconButton(systemImage: "arkit", label: settings.t("عارض Apple للواقع المعزز", "Apple's AR viewer")) { openQuickLook() }
            GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
        }
        .padding(.horizontal, Theme.Spacing.l)
    }

    @ViewBuilder
    private var controls: some View {
        VStack(spacing: Theme.Spacing.m) {
            Text(message)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .glassPanel()

            if model.status == .placed || model.status == .onSite {
                HStack(spacing: Theme.Spacing.s) {
                    Image(systemName: "sun.max")
                    Slider(value: $model.sunHour, in: 5...19)
                    Text(sunLabel).font(.caption.monospacedDigit()).frame(width: 44)
                }
                .glassPanel()
            }

            // One even row of round buttons; the big one is the main action for this moment.
            HStack(spacing: Theme.Spacing.m) {
                if model.status == .aim {
                    Button { model.placeInCenter() } label: {
                        Label(settings.t("ضعه هنا", "Place here"), systemImage: "plus.viewfinder")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: Theme.controlSize - 8)
                    }
                    .buttonStyle(.glassProminent)
                } else {
                    Spacer(minLength: 0)
                }
                if model.status == .placed {
                    GlassIconButton(systemImage: model.scale == .real ? "cube" : "arrow.up.left.and.arrow.down.right",
                                    label: model.scale == .real ? settings.t("على الطاولة", "Tabletop") : settings.t("الحجم الحقيقي", "Real size")) {
                        model.toggleScale()
                    }
                    GlassIconButton(systemImage: "arrow.counterclockwise", label: settings.t("إعادة", "Reset")) { model.resetSize() }
                    GlassIconButton(systemImage: model.scale == .giant ? "arrow.down.right.and.arrow.up.left" : "mountain.2",
                                    label: model.scale == .giant ? settings.t("الحجم الحقيقي", "Real size") : settings.t("عملاق ×١٠", "Giant ×10")) {
                        model.toggleGiant()
                    }
                }
                if !model.isGeo, model.canGoOnSite(from: location.location) {
                    GlassIconButton(systemImage: "location.north.line", label: settings.t("في موقعه الحقيقي", "At the real site")) {
                        model.goOnSite()
                    }
                }
                GlassIconButton(systemImage: "camera", label: settings.t("التقاط صورة", "Take photo")) { model.takePhoto() }
            }
            if model.status == .placed || model.status == .onSite {
                HStack(spacing: Theme.Spacing.m) {
                    GlassIconButton(systemImage: model.recording ? "stop.circle.fill" : "record.circle",
                                    label: model.recording ? settings.t("أوقف التسجيل", "Stop recording") : settings.t("سجّل مقطعاً", "Record a clip")) {
                        model.toggleRecording(savedMessage: settings.t("حُفظ المقطع في الصور", "Clip saved to Photos"))
                    }
                    .tint(model.recording ? .red : nil)
                    GlassIconButton(systemImage: model.speaking ? "speaker.slash" : "speaker.wave.2",
                                    label: settings.t("اسمعه من القطعة نفسها", "Hear it from the object")) { model.toggleVoice() }
                    if model.canOcclude {
                        GlassIconButton(systemImage: model.occlusion ? "person.fill.viewfinder" : "person.viewfinder",
                                        label: settings.t("الناس أمام النموذج", "People in front of the model")) { model.toggleOcclusion() }
                    }
                    if model.scale == .real, !model.isGeo {
                        GlassIconButton(systemImage: model.scaleFigure ? "figure.stand.line.dotted.figure.stand" : "figure.stand",
                                        label: settings.t("شخص للمقارنة", "A person for scale")) { model.toggleFigure() }
                    }
                }
            }
            if let toast = model.toast {
                Text(toast).font(.footnote.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
            }
            if model.status == .placed {
                Text(model.scale == .real ? settings.t("الحجم الحقيقي ١:١", "Real size 1:1")
                     : model.scale == .giant ? settings.t("عملاق ×١٠", "Giant ×10") : settings.t("على الطاولة", "Tabletop"))
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .glassEffect(.regular, in: .capsule)
            }
        }
        .padding(Theme.Spacing.l)
    }

    private var sunLabel: String {
        let hour = Int(model.sunHour)
        let minute = Int((model.sunHour - Double(hour)) * 60)
        return String(format: "%02d:%02d", hour, minute)
    }

    private var message: String {
        switch model.status {
        case .starting: return settings.t("تشغيل الكاميرا…", "Starting the camera…")
        case .loading: return settings.t("تحميل النموذج ثلاثي الأبعاد…", "Loading the 3D model…")
        case .aim: return settings.t("وجّه الكاميرا نحو الأرض واضغط لوضعه بحجمه الحقيقي.",
                                     "Point at the floor and tap to stand it at its real size.")
        case .placed:
            if let meters = model.stepBackMeters {
                return settings.t("بحجمه الحقيقي. ابتعد نحو \(meters) م لتراه كاملاً، أو تجوّل حوله.",
                                  "Real size. Step back about \(meters) m to see it whole, or walk around it.")
            }
            return settings.t("بحجمه الحقيقي. تجوّل حوله، أو اسحب لتحريكه وأدره بإصبعين.",
                              "Real size. Walk around it, drag to move, twist with two fingers to turn.")
        case .onSite:
            let distance = model.distanceToSite.map { Int($0) } ?? 0
            return settings.t("في مكانه الحقيقي على بُعد \(distance) م. اسحب جانباً إن لم يطابق اتجاه البوصلة.",
                              "Where it really stands, \(distance) m away. Drag sideways if the compass is off.")
        case .failed(let reason): return reason
        case .unsupported: return settings.t("هذا الجهاز لا يدعم الواقع المعزز.", "This device doesn't support AR.")
        case .cameraDenied: return settings.t("اسمح لعلقمي باستخدام الكاميرا من الإعدادات.", "Allow Alqami to use the camera in Settings.")
        }
    }
}

private struct LifeSizeContainer: UIViewRepresentable {
    let model: LifeSizeARModel
    /// A brand-new AR view instead of the shared one.
    var fresh = false

    func makeUIView(context: Context) -> ARView {
        let view = fresh ? ARViewPool.fresh() : ARViewPool.take()
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
