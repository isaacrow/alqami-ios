import ARKit
import Observation
import RealityKit
import SwiftUI
import UIKit

/// "Pose like the statue": point the camera at a friend; ARKit body tracking reads their skeleton and scores how
/// closely they hold the pose of a famous kind of ancient statue. A family game from the museum-AR playbook.
struct PoseGameView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = PoseGameModel()

    var body: some View {
        ZStack {
            PoseContainer(model: model).arSurface()
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.pose.name(settings.language)).font(.headline).foregroundStyle(Theme.gold)
                    Text(model.pose.how(settings.language)).font(.caption).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay {
            if !ARBodyTrackingConfiguration.isSupported {
                ContentUnavailableView(settings.t("يحتاج iPhone أحدث", "Needs a newer iPhone"), systemImage: "figure.stand",
                                       description: Text(settings.t("تتبع الجسم يعمل على iPhone XS وما بعده.", "Body tracking works on iPhone XS and later.")))
            }
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                if model.seesPerson {
                    Text("\(model.score)%")
                        .font(.system(size: 64, weight: .bold).monospacedDigit())
                        .foregroundStyle(model.score >= 80 ? Theme.gold : .white)
                        .contentTransition(.numericText())
                        .animation(.smooth, value: model.score)
                    if model.score >= 80 {
                        Text(settings.t("ممتاز! هكذا وقف التمثال.", "Perfect! That's how the statue stands.")).font(.headline)
                    }
                } else {
                    Text(settings.t("وجّه الكاميرا نحو شخص يقف كاملاً أمامك.", "Point the camera at a person standing fully in view."))
                        .font(.subheadline).glassPanel()
                }
                Button(settings.t("الوضعية التالية", "Next pose"), systemImage: "arrow.forward") { model.nextPose() }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
                    .controlSize(.large)
            }
            .padding(Theme.Spacing.l)
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }
}

/// Poses described by where the hands are relative to the body, the way the statues hold them.
enum StatuePose: CaseIterable {
    case worshipper, kingWithOffering, protector, scribe

    func name(_ language: AppLanguage) -> String {
        switch self {
        case .worshipper: language == .ar ? "المتعبّد السومري" : "The Sumerian worshipper"
        case .kingWithOffering: language == .ar ? "الملك حامل القربان" : "The king with an offering"
        case .protector: language == .ar ? "الحارس الحامي" : "The protector"
        case .scribe: language == .ar ? "الكاتب" : "The scribe"
        }
    }

    func how(_ language: AppLanguage) -> String {
        switch self {
        case .worshipper:
            language == .ar ? "تماثيل تل أسمر: اليدان متشابكتان أمام الصدر، والوقوف مستقيم."
                            : "Like the Tell Asmar statues: hands clasped in front of the chest, standing straight."
        case .kingWithOffering:
            language == .ar ? "مثل تمثال حامل السلة: يد مرفوعة فوق الرأس، والأخرى إلى جانبك."
                            : "Like the basket-bearer figures: one hand raised above the head, the other by your side."
        case .protector:
            language == .ar ? "ذراعان ممدودتان إلى الجانبين كجناحين."
                            : "Both arms stretched out to the sides, like wings."
        case .scribe:
            language == .ar ? "يد أمام الصدر كأنها تحمل لوحاً، والأخرى تكتب عليه."
                            : "One hand in front of the chest as if holding a tablet, the other writing on it."
        }
    }

    /// 0...1: how well the joints (in the body's own space, metres, y up) match.
    func score(hipsToLeft left: SIMD3<Float>, right: SIMD3<Float>, head: SIMD3<Float>, chest: SIMD3<Float>) -> Float {
        func near(_ a: SIMD3<Float>, _ b: SIMD3<Float>, within: Float) -> Float { max(0, 1 - simd_distance(a, b) / within) }
        switch self {
        case .worshipper:
            let together = near(left, right, within: 0.35)
            let atChest = (near(left, chest, within: 0.4) + near(right, chest, within: 0.4)) / 2
            return together * 0.5 + atChest * 0.5
        case .kingWithOffering:
            let raisedLeft: Float = left.y > head.y ? 1 : max(0, 1 - (head.y - left.y) / 0.5)
            let raisedRight: Float = right.y > head.y ? 1 : max(0, 1 - (head.y - right.y) / 0.5)
            let lowLeft: Float = max(0, 1 - abs(left.y - (chest.y - 0.6)) / 0.4)
            let lowRight: Float = max(0, 1 - abs(right.y - (chest.y - 0.6)) / 0.4)
            return max(raisedLeft * lowRight, raisedRight * lowLeft)
        case .protector:
            let spread: Float = min(1, abs(left.x - right.x) / 1.4)
            let levelLeft: Float = max(0, 1 - abs(left.y - chest.y) / 0.35)
            let levelRight: Float = max(0, 1 - abs(right.y - chest.y) / 0.35)
            let level = (levelLeft + levelRight) / 2
            return spread * 0.6 + level * 0.4
        case .scribe:
            let atChest = max(near(left, chest, within: 0.45), near(right, chest, within: 0.45))
            let close = near(left, right, within: 0.4)
            let apart: Float = min(1, simd_distance(left, right) / 0.12)
            return atChest * 0.5 + close * apart * 0.5
        }
    }
}

@Observable
final class PoseGameModel: NSObject, ARSessionDelegate {
    private(set) var pose: StatuePose = .worshipper
    private(set) var score = 0
    private(set) var seesPerson = false

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var cheered = false

    func start(in view: ARView) {
        self.view = view
        guard ARBodyTrackingConfiguration.isSupported else { return }
        view.session.delegate = self
        view.session.run(ARBodyTrackingConfiguration())
    }

    func stop() { view?.session.pause() }

    func nextPose() {
        let all = StatuePose.allCases
        pose = all[((all.firstIndex(of: pose) ?? 0) + 1) % all.count]
        score = 0
        cheered = false
    }

    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        guard let body = anchors.compactMap({ $0 as? ARBodyAnchor }).first else { return }
        let skeleton = body.skeleton
        func joint(_ name: ARSkeleton.JointName) -> SIMD3<Float>? {
            skeleton.modelTransform(for: name).map { SIMD3($0.columns.3.x, $0.columns.3.y, $0.columns.3.z) }
        }
        guard let left = joint(.leftHand), let right = joint(.rightHand), let head = joint(.head),
              let chest = joint(ARSkeleton.JointName(rawValue: "spine_7_joint")) else { return }
        let tracked = body.isTracked
        Task { @MainActor in
            self.seesPerson = tracked
            let value = Int((self.pose.score(hipsToLeft: left, right: right, head: head, chest: chest) * 100).rounded())
            self.score = Int(Double(self.score) * 0.7 + Double(value) * 0.3) // steadier
            if self.score >= 80, !self.cheered {
                self.cheered = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
    }
}

private struct PoseContainer: UIViewRepresentable {
    let model: PoseGameModel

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
