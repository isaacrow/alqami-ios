import SwiftUI
import UIKit

/// Photograph versus reconstruction, wiped with a finger (as in The Met's Chroma and Belvedere's X-ray): the museum's
/// own photograph on one side of the line, the 3D model on the other, each labelled plainly so nobody mistakes the
/// reconstruction for the object. Turn the model with the other hand to match the photograph's angle.
struct CompareView: View {
    let artifact: Artifact
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    /// Where the line is, 0 (all model) to 1 (all photograph), from the leading edge.
    @State private var split: CGFloat = 0.5
    @State private var photo: UIImage?

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                ModelViewer { try await store.localModel(for: artifact) }
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFit()
                        .frame(width: width, height: geometry.size.height)
                        .background(Color(red: 0.05, green: 0.045, blue: 0.035))
                        .mask(alignment: .leading) { Rectangle().frame(width: width * split) }
                        .allowsHitTesting(false)
                } else {
                    ProgressView().tint(Theme.gold).frame(width: width * split)
                }
                // The line, with a handle to drag.
                Rectangle().fill(Theme.gold).frame(width: 2).offset(x: width * split - 1).allowsHitTesting(false)
                Image(systemName: "arrow.left.and.right.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.gold, .black.opacity(0.6))
                    .offset(x: width * split - 22)
                    .frame(maxHeight: .infinity)
                    .gesture(DragGesture().onChanged { value in
                        split = min(max(value.location.x / width, 0), 1)
                    })
                    .accessibilityElement()
                    .accessibilityLabel(settings.t("خط المقارنة", "Comparison line"))
                    .accessibilityValue("\(Int(split * 100))%")
                    .accessibilityAdjustableAction { direction in
                        split = min(max(split + (direction == .increment ? 0.1 : -0.1), 0), 1)
                    }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                Text(artifact.title.text(settings.language)).font(.headline).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            HStack {
                label(settings.t("صورة المتحف للقطعة", "The museum's photograph"), systemImage: "camera")
                Spacer()
                label(artifact.isAIReconstruction ? settings.t("نموذج تقديري بالذكاء الاصطناعي", "AI-estimated model")
                                                  : settings.t("نموذج ثلاثي الأبعاد", "3D model"),
                      systemImage: "cube")
            }
            .environment(\.layoutDirection, .leftToRight)
            .padding(Theme.Spacing.l)
        }
        .task {
            guard let url = artifact.imageURL, let (data, _) = try? await URLSession.shared.data(from: url) else { return }
            photo = UIImage(data: data)
        }
        .statusBarHidden()
    }

    private func label(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage).font(.caption.weight(.semibold))
            .padding(.horizontal, 12).padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
    }
}
