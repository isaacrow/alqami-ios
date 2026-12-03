import SwiftUI
import UIKit

/// "Dig it up": a hands-on game from the museum-AR playbook (virtual excavation). An object from the collection lies
/// buried; brush the earth away with a finger until it's uncovered, then learn what you found and add it to your
/// collection. The earth is drawn, the object is the museum's own photograph.
struct ExcavationView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var artifact: Artifact?
    @State private var strokes: [CGPoint] = []
    @State private var cleared = Set<Int>()
    @State private var found = false
    @State private var lastHaptic = Date.distantPast

    private static let cells = 24
    private static let brush: CGFloat = 34

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            if let artifact {
                Text(found ? artifact.title.text(settings.language) : settings.t("شيء مدفون هنا… أزِل التراب بإصبعك.", "Something is buried here… brush the earth away."))
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .animation(.smooth, value: found)
                dig(artifact)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: Theme.cornerRadius))
                ProgressView(value: min(1, Double(cleared.count) / Double(Self.cells * Self.cells) / 0.7))
                    .tint(Theme.gold)
                if found {
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        Text(artifact.period.text(settings.language)).font(.subheadline).foregroundStyle(.secondary)
                        Text(artifact.description.text(settings.language)).font(.callout).lineLimit(5)
                        HStack {
                            NavigationLink(value: artifact) {
                                Label(settings.t("افتح القطعة", "Open the object"), systemImage: "arrow.up.forward")
                            }
                            .buttonStyle(.glassProminent).foregroundStyle(.black)
                            Button(settings.t("احفر مرة أخرى", "Dig again"), systemImage: "arrow.clockwise") { newDig() }
                                .buttonStyle(.glass)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassPanel()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            } else {
                ProgressView()
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.l)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("احفر واكتشف", "Dig it up"))
        .navigationBarTitleDisplayMode(.inline)
        .animation(.smooth, value: found)
        .onAppear { if artifact == nil { newDig() } }
    }

    private func dig(_ artifact: Artifact) -> some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                AsyncImage(url: artifact.imageURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color(red: 0.3, green: 0.24, blue: 0.16)
                }
                .frame(width: size.width, height: size.height)
                .clipped()
                // The earth, with holes where the finger has brushed.
                Canvas { context, canvasSize in
                    context.fill(Path(CGRect(origin: .zero, size: canvasSize)), with: .color(Color(red: 0.42, green: 0.31, blue: 0.2)))
                    for index in 0..<260 { // grains and pebbles, the same every time
                        let x = CGFloat((index * 7919) % 1000) / 1000 * canvasSize.width
                        let y = CGFloat((index * 104_729) % 1000) / 1000 * canvasSize.height
                        let r = CGFloat(2 + (index * 31) % 7)
                        let shade = 0.24 + Double((index * 13) % 10) / 60
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r * 0.8)),
                                     with: .color(Color(red: shade + 0.12, green: shade + 0.05, blue: shade - 0.04)))
                    }
                    context.blendMode = .destinationOut
                    for point in strokes {
                        context.fill(Path(ellipseIn: CGRect(x: point.x - Self.brush / 2, y: point.y - Self.brush / 2,
                                                            width: Self.brush, height: Self.brush)), with: .color(.black))
                    }
                }
                .compositingGroup()
                .opacity(found ? 0 : 1)
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in brush(at: value.location, in: size) })
            .accessibilityElement()
            .accessibilityLabel(settings.t("منطقة الحفر", "Dig site"))
            .accessibilityHint(settings.t("اسحب بإصبعك لإزالة التراب، أو اضغط مرتين للكشف.", "Drag to brush the earth away, or double-tap to uncover."))
            .accessibilityAction { reveal() }
        }
    }

    private func brush(at point: CGPoint, in size: CGSize) {
        guard !found, size.width > 0 else { return }
        strokes.append(point)
        let cell = size.width / CGFloat(Self.cells)
        let reach = Int((Self.brush / 2) / cell)
        let cx = Int(point.x / cell), cy = Int(point.y / cell)
        for dy in -reach...reach {
            for dx in -reach...reach {
                let x = cx + dx, y = cy + dy
                guard x >= 0, y >= 0, x < Self.cells, y < Self.cells else { continue }
                cleared.insert(y * Self.cells + x)
            }
        }
        if Date().timeIntervalSince(lastHaptic) > 0.12 {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.4)
            lastHaptic = Date()
        }
        if Double(cleared.count) / Double(Self.cells * Self.cells) > 0.7 { reveal() }
    }

    private func reveal() {
        guard !found, let artifact else { return }
        found = true
        settings.collect(artifact.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AccessibilityPrefs.describe(ar: "وجدت \(artifact.title.ar).", en: "You found \(artifact.title.text(.en)).")
    }

    private func newDig() {
        artifact = store.artifacts.filter { $0.imageURL != nil }.randomElement()
        strokes = []
        cleared = []
        found = false
    }
}
