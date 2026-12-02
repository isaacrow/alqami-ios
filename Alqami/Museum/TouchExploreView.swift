import CoreHaptics
import SwiftUI
import UIKit

/// "Touch to feel": for blind and low-vision visitors, the object's photograph becomes something to feel. Run a finger
/// over it: the parts nearer to you buzz stronger, its edges tick sharply, and empty background is silent. The shape
/// comes from the same on-device depth model Memories uses (Depth Anything V2), so it works for any photographed object.
struct TouchExploreView: View {
    let artifact: Artifact
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var image: UIImage?
    @State private var depth: MemoryScene.DepthGrid?
    @State private var haptics = TouchHaptics()
    @State private var finger: CGPoint?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image {
                GeometryReader { geometry in
                    let fitted = fit(image.size, in: geometry.size)
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: fitted.width, height: fitted.height)
                        .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                        .overlay {
                            if let finger {
                                Circle().strokeBorder(Theme.gold, lineWidth: 3).frame(width: 64, height: 64)
                                    .position(finger)
                            }
                        }
                        .contentShape(.rect)
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                finger = value.location
                                let origin = CGPoint(x: (geometry.size.width - fitted.width) / 2, y: (geometry.size.height - fitted.height) / 2)
                                let u = (value.location.x - origin.x) / fitted.width
                                let v = (value.location.y - origin.y) / fitted.height
                                feel(u: u, v: v)
                            }
                            .onEnded { _ in
                                finger = nil
                                haptics.stop()
                            })
                        .accessibilityElement()
                        .accessibilityLabel(settings.t("صورة القطعة للمس", "The object's photograph, to feel"))
                        .accessibilityHint(settings.t("مرّر إصبعك ببطء: يقوى الاهتزاز حيث تبرز القطعة، وتنقر الحواف.",
                                                      "Move a finger slowly: the vibration grows where the object stands out, and its edges tick."))
                        .accessibilityAddTraits(.allowsDirectInteraction)
                }
                .environment(\.layoutDirection, .leftToRight)
            } else {
                ProgressView(settings.t("يجهّز الشكل…", "Preparing the shape…")).tint(Theme.gold)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(artifact.title.text(settings.language)).font(.headline)
                    Text(depth == nil && image != nil
                         ? settings.t("لا عمق لهذه الصورة: تُحسّ الحواف فقط.", "No depth for this photo: only its edges can be felt.")
                         : settings.t("مرّر إصبعك على الصورة لتحسّ شكلها.", "Run a finger over the photo to feel its shape."))
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .task {
            guard let url = artifact.imageURL, let (data, _) = try? await URLSession.shared.data(from: url) else { return }
            image = UIImage(data: data)
            depth = await MemoryScene.prepare(photo: data)?.depth
            haptics.start()
            AccessibilityPrefs.describe(ar: "مرّر إصبعك على الصورة لتحسّ شكل \(artifact.title.ar).",
                                        en: "Run a finger over the photo to feel the shape of \(artifact.title.text(.en)).")
        }
        .onDisappear { haptics.stop() }
        .statusBarHidden()
    }

    /// Nearness (0 far … 1 nearest) and edge strength at a point of the photo.
    private func feel(u: CGFloat, v: CGFloat) {
        guard u >= 0, v >= 0, u <= 1, v <= 1 else { haptics.stop(); return }
        guard let depth else { haptics.play(intensity: 0.3, sharpness: 0.5); return }
        let x = min(depth.width - 1, Int(u * CGFloat(depth.width)))
        let y = min(depth.height - 1, Int(v * CGFloat(depth.height)))
        func at(_ x: Int, _ y: Int) -> Float { depth.meters[min(max(y, 0), depth.height - 1) * depth.width + min(max(x, 0), depth.width - 1)] }
        let near = depth.meters.min() ?? 1, far = min(depth.meters.max() ?? 10, 12)
        let d = at(x, y)
        let nearness = max(0, min(1, 1 - (d - near) / max(far - near, 0.01)))
        let gradient = abs(at(x + 2, y) - at(x - 2, y)) + abs(at(x, y + 2) - at(x, y - 2))
        let edge = min(1, gradient / max(d, 0.1) * 2)
        if d >= 30 { haptics.stop(); return } // sky or empty background: silent
        haptics.play(intensity: 0.15 + nearness * 0.85, sharpness: 0.2 + edge * 0.8)
        if edge > 0.6 { haptics.tick() }
    }

    private func fit(_ size: CGSize, in box: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else { return box }
        let scale = min(box.width / size.width, box.height / size.height)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }
}

/// A continuous vibration whose strength and crispness follow the finger, plus sharp ticks at edges.
@Observable
final class TouchHaptics {
    @ObservationIgnored private var engine: CHHapticEngine?
    @ObservationIgnored private var player: CHHapticAdvancedPatternPlayer?
    @ObservationIgnored private var running = false
    @ObservationIgnored private var lastTick = Date.distantPast
    @ObservationIgnored private let ticker = UIImpactFeedbackGenerator(style: .rigid)

    func start() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics, engine == nil else { return }
        engine = try? CHHapticEngine()
        engine?.isAutoShutdownEnabled = true
        try? engine?.start()
    }

    func play(intensity: Float, sharpness: Float) {
        guard let engine else { return }
        if player == nil {
            let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5),
            ], relativeTime: 0, duration: 100)
            if let pattern = try? CHHapticPattern(events: [event], parameters: []) {
                player = try? engine.makeAdvancedPlayer(with: pattern)
            }
        }
        if !running {
            try? engine.start()
            try? player?.start(atTime: CHHapticTimeImmediate)
            running = true
        }
        try? player?.sendParameters([
            CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: intensity, relativeTime: 0),
            CHHapticDynamicParameter(parameterID: .hapticSharpnessControl, value: sharpness - 0.5, relativeTime: 0),
        ], atTime: CHHapticTimeImmediate)
    }

    func tick() {
        guard Date().timeIntervalSince(lastTick) > 0.09 else { return }
        lastTick = Date()
        ticker.impactOccurred(intensity: 1)
    }

    func stop() {
        guard running else { return }
        try? player?.stop(atTime: CHHapticTimeImmediate)
        running = false
    }
}
