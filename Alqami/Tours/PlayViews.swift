import SwiftUI
import UIKit

/// "Mend the piece": the object's photograph broken into tiles, like a shattered tile or a torn page; tap two tiles
/// to swap them until it's whole again. Solving it adds the object to your cards.
struct MendPuzzleView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var artifact: Artifact?
    @State private var image: UIImage?
    @State private var order: [Int] = []
    @State private var picked: Int?
    @State private var moves = 0
    @State private var size = 3

    private var solved: Bool { !order.isEmpty && order == Array(0..<(size * size)) }

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            Picker(settings.t("الصعوبة", "Difficulty"), selection: $size) {
                Text(settings.t("سهل", "Easy")).tag(3)
                Text(settings.t("متوسط", "Medium")).tag(4)
                Text(settings.t("صعب", "Hard")).tag(5)
            }
            .pickerStyle(.segmented)
            .onChange(of: size) { _, _ in shuffle() }

            if let image, !order.isEmpty {
                GeometryReader { geometry in
                    let side = min(geometry.size.width, geometry.size.height)
                    let tile = side / CGFloat(size)
                    ZStack(alignment: .topLeading) {
                        ForEach(0..<(size * size), id: \.self) { slot in
                            let piece = order[slot]
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: side, height: side)
                                .offset(x: -CGFloat(piece % size) * tile, y: -CGFloat(piece / size) * tile)
                                .frame(width: tile, height: tile, alignment: .topLeading)
                                .clipped()
                                .overlay { if picked == slot { Rectangle().strokeBorder(Theme.gold, lineWidth: 4) } }
                                .overlay { if !solved { Rectangle().strokeBorder(.black.opacity(0.35), lineWidth: 1) } }
                                .offset(x: CGFloat(slot % size) * tile, y: CGFloat(slot / size) * tile)
                                .onTapGesture { tap(slot) }
                                .accessibilityLabel(settings.t("قطعة \(slot + 1)", "Tile \(slot + 1)"))
                        }
                    }
                    .frame(width: side, height: side)
                    .environment(\.layoutDirection, .leftToRight)
                    .animation(.smooth(duration: 0.25), value: order)
                }
                .aspectRatio(1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Theme.cornerRadius))
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 300)
            }

            if solved, let artifact {
                VStack(spacing: Theme.Spacing.s) {
                    Text(artifact.title.text(settings.language)).font(.headline).foregroundStyle(Theme.gold)
                    Text(settings.t("أصلحتها في \(moves) حركة! أُضيفت إلى بطاقاتك.", "Mended in \(moves) moves! Added to your cards."))
                        .font(.subheadline)
                    Button(settings.t("قطعة أخرى", "Another piece"), systemImage: "arrow.clockwise") { load() }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                }
                .transition(.scale.combined(with: .opacity))
            } else {
                Text(settings.t("اضغط قطعتين لتبادلهما. الحركات: \(moves)", "Tap two tiles to swap them. Moves: \(moves)"))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.l)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("أصلح القطعة", "Mend the piece"))
        .navigationBarTitleDisplayMode(.inline)
        .animation(.smooth, value: solved)
        .onAppear { if artifact == nil { load() } }
    }

    private func tap(_ slot: Int) {
        guard !solved else { return }
        if let first = picked {
            if first != slot {
                order.swapAt(first, slot)
                moves += 1
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                if solved, let artifact {
                    settings.collect(artifact.id)
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                }
            }
            picked = nil
        } else {
            picked = slot
        }
    }

    private func load() {
        image = nil
        artifact = store.artifacts.filter { $0.imageURL != nil }.randomElement()
        guard let url = artifact?.imageURL else { return }
        Task {
            if let (data, _) = try? await URLSession.shared.data(from: url) { image = UIImage(data: data) }
            shuffle()
        }
    }

    private func shuffle() {
        var next = Array(0..<(size * size))
        repeat { next.shuffle() } while next == Array(0..<(size * size))
        order = next
        picked = nil
        moves = 0
    }
}

/// The visitor's cards: every object found by digging, mending, quests or the Lens, as a collectible card; the rest
/// wait as gold outlines to find.
struct ObjectCardsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store

    private var found: [Artifact] { settings.collected.compactMap { store.artifact(id: $0) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                Text(settings.t("جمعت \(found.count) من \(store.artifacts.count) بطاقة", "\(found.count) of \(store.artifacts.count) cards collected"))
                    .font(.headline)
                ProgressView(value: Double(found.count), total: Double(max(store.artifacts.count, 1))).tint(Theme.gold)
                if found.isEmpty {
                    ContentUnavailableView(settings.t("لا بطاقات بعد", "No cards yet"), systemImage: "rectangle.stack",
                                           description: Text(settings.t("احفر، وأصلح القطع، وأكمل المهمات لتجمع بطاقاتها.", "Dig, mend pieces and finish quests to collect their cards.")))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Theme.Spacing.m)], spacing: Theme.Spacing.m) {
                    ForEach(found) { artifact in
                        NavigationLink(value: artifact) {
                            VStack(alignment: .leading, spacing: 6) {
                                AsyncImage(url: artifact.imageURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: { Color.white.opacity(0.06) }
                                .frame(height: 150)
                                .clipped()
                                Text(artifact.title.text(settings.language)).font(.caption.weight(.semibold)).lineLimit(2)
                                Text(artifact.period.text(settings.language)).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .padding(8)
                            .background(Theme.card, in: .rect(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.gold.opacity(0.7), lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("بطاقاتي", "My cards"))
    }
}
