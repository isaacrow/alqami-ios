import SwiftUI
import UIKit

// Two puzzles that make visitors look closely at the collection (the museum-AR research: the best interactions
// "guide close looking" and teach something a label can't).

// MARK: Find the detail

/// A close-up of part of an object's photograph; find where it is on the whole object and tap it. Three rounds.
struct DetailHuntView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var artifact: Artifact?
    @State private var image: UIImage?
    /// The detail's square, as fractions of the photo (x, y, side).
    @State private var target = CGRect(x: 0.4, y: 0.4, width: 0.25, height: 0.25)
    @State private var round = 1
    @State private var score = 0
    @State private var result: Bool?
    @State private var tries = 0

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.l) {
                HStack {
                    Text(settings.t("الجولة \(round) من ٣", "Round \(round) of 3")).font(.headline)
                    Spacer()
                    Label("\(score)", systemImage: "star.fill").foregroundStyle(Theme.gold).font(.headline)
                }
                if let image {
                    HStack(alignment: .top, spacing: Theme.Spacing.m) {
                        detail(image)
                            .frame(width: 120, height: 120)
                            .clipShape(.rect(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.gold, lineWidth: 2))
                        Text(settings.t("أين هذا الجزء من القطعة؟ اضغط عليه في الصورة الكاملة.", "Where is this part of the object? Tap it on the whole photo."))
                            .font(.subheadline)
                    }
                    whole(image)
                    if let result {
                        VStack(spacing: Theme.Spacing.s) {
                            Text(result ? settings.t("أحسنت! هنا بالضبط.", "Well spotted! Right there.")
                                        : settings.t("ليس هنا. الإطار الذهبي يريك مكانه.", "Not there. The gold frame shows where it is."))
                                .font(.headline)
                            if let artifact { Text(artifact.title.text(settings.language)).font(.subheadline).foregroundStyle(.secondary) }
                            Button(round < 3 ? settings.t("التالي", "Next") : settings.t("العب مرة أخرى", "Play again"), systemImage: "arrow.forward") { next() }
                                .buttonStyle(.glassProminent).foregroundStyle(.black)
                        }
                    }
                } else {
                    ProgressView().frame(minHeight: 300)
                }
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("جد التفصيل", "Find the detail"))
        .navigationBarTitleDisplayMode(.inline)
        .animation(.smooth, value: result)
        .onAppear { if artifact == nil { load() } }
    }

    private func detail(_ image: UIImage) -> some View {
        GeometryReader { geometry in
            let side = geometry.size.width
            let scale = side / (target.width * image.size.width)
            Image(uiImage: image)
                .resizable()
                .frame(width: image.size.width * scale, height: image.size.height * scale)
                .offset(x: -target.minX * image.size.width * scale, y: -target.minY * image.size.height * scale)
        }
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
    }

    private func whole(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            .overlay {
                GeometryReader { geometry in
                    if result != nil {
                        Rectangle()
                            .strokeBorder(Theme.gold, lineWidth: 3)
                            .frame(width: target.width * geometry.size.width, height: target.height * geometry.size.height)
                            .position(x: target.midX * geometry.size.width, y: target.midY * geometry.size.height)
                    }
                    Color.clear.contentShape(.rect)
                        .onTapGesture { point in tap(point, in: geometry.size) }
                }
            }
            .clipShape(.rect(cornerRadius: Theme.cornerRadius))
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityLabel(settings.t("الصورة الكاملة للقطعة", "The whole photo of the object"))
    }

    private func tap(_ point: CGPoint, in size: CGSize) {
        guard result == nil, size.width > 0 else { return }
        let u = point.x / size.width, v = point.y / size.height
        // A little generous: within half a square of the detail counts.
        let hit = target.insetBy(dx: -target.width * 0.25, dy: -target.height * 0.25).contains(CGPoint(x: u, y: v))
        if hit {
            score += 1
            if let artifact { settings.collect(artifact.id) }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            result = true
        } else {
            tries += 1
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            if tries >= 2 { result = false }
        }
    }

    private func next() {
        if round >= 3 {
            round = 1
            score = 0
        } else {
            round += 1
        }
        load()
    }

    private func load() {
        image = nil
        result = nil
        tries = 0
        artifact = store.artifacts.filter { $0.imageURL != nil }.randomElement()
        guard let url = artifact?.imageURL else { return }
        Task {
            if let (data, _) = try? await URLSession.shared.data(from: url) { image = UIImage(data: data) }
            // A detail away from the edges, where objects usually are.
            let side = CGFloat.random(in: 0.2...0.28)
            target = CGRect(x: .random(in: 0.18...(0.82 - side)), y: .random(in: 0.18...(0.82 - side)), width: side, height: side)
        }
    }
}

// MARK: Put them in time order

/// Four objects from different eras: drag them from the oldest to the newest, then see their real dates.
struct TimelineSortView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var items: [(artifact: Artifact, year: Int)] = []
    @State private var checked = false
    @State private var streak = 0

    private var correct: Bool { items.map(\.year) == items.map(\.year).sorted() }

    var body: some View {
        List {
            Section {
                Text(settings.t("رتّبها من الأقدم (في الأعلى) إلى الأحدث. اسحب القطعة من المقبض.",
                                "Put them in order from the oldest (top) to the newest. Drag each by its handle."))
                    .font(.subheadline)
            }
            Section {
                ForEach(items, id: \.artifact.id) { item in
                    HStack(spacing: Theme.Spacing.m) {
                        RemoteImage(url: item.artifact.imageURL).frame(width: 64, height: 64).clipShape(.rect(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.artifact.title.text(settings.language)).font(.subheadline.weight(.semibold)).lineLimit(2)
                            if checked {
                                Text(item.artifact.period.text(settings.language)).font(.caption).foregroundStyle(Theme.gold)
                            }
                        }
                    }
                }
                .onMove { from, to in
                    guard !checked else { return }
                    items.move(fromOffsets: from, toOffset: to)
                }
            }
            Section {
                if checked {
                    Label(correct ? settings.t("صحيح! سلسلة: \(streak)", "Correct! Streak: \(streak)")
                                  : settings.t("ليس تماماً. انظر إلى التواريخ.", "Not quite. Look at the dates."),
                          systemImage: correct ? "checkmark.seal.fill" : "xmark.seal")
                        .foregroundStyle(correct ? Theme.gold : .secondary)
                    Button(settings.t("أربع قطع جديدة", "Four new objects"), systemImage: "arrow.clockwise") { deal() }
                } else {
                    Button(settings.t("تحقّق", "Check"), systemImage: "checkmark") {
                        checked = true
                        if correct {
                            streak += 1
                            items.forEach { settings.collect($0.artifact.id) }
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        } else {
                            streak = 0
                            UINotificationFeedbackGenerator().notificationOccurred(.warning)
                        }
                    }
                    .disabled(items.isEmpty)
                }
            }
        }
        .environment(\.editMode, .constant(checked ? .inactive : .active))
        .navigationTitle(settings.t("رتّبها في الزمن", "Put them in time order"))
        .navigationBarTitleDisplayMode(.inline)
        .animation(.smooth, value: checked)
        .onAppear { if items.isEmpty { deal() } }
    }

    private func deal() {
        checked = false
        let dated = store.artifacts.compactMap { artifact in Self.year(of: artifact.period.text(.en)).map { (artifact, $0) } }
        var picked: [(artifact: Artifact, year: Int)] = []
        for candidate in dated.shuffled() where picked.count < 4 {
            // Far enough apart to tell (a century), and with a photo.
            if candidate.0.imageURL != nil, picked.allSatisfy({ abs($0.year - candidate.1) >= 100 }) {
                picked.append((candidate.0, candidate.1))
            }
        }
        // Dealt in a shuffled order, never already sorted.
        repeat { picked.shuffle() } while picked.count > 1 && picked.map(\.year) == picked.map(\.year).sorted()
        items = picked
    }

    /// An approximate year (negative = BCE) from the record's period: "ca. 1400–1200 BCE", "6th century BCE",
    /// "1801", "1281 هـ" (Hijri).
    static func year(of period: String) -> Int? {
        let text = period.lowercased()
        guard !text.isEmpty else { return nil }
        let bce = text.contains("bce") || text.contains("bc") || text.contains("ق.م")
        let hijri = text.contains("هـ") || text.contains(" ah")
        let numbers = text.matches(of: /\d{1,4}/).compactMap { Int($0.output) }
        guard let first = numbers.first else { return nil }
        if text.contains("century") {
            let middle = (first - 1) * 100 + 50
            return bce ? -middle : middle
        }
        var value = numbers.count >= 2 && numbers[1] > 99 ? (first + numbers[1]) / 2 : first
        if hijri { value = Int(Double(value) * 0.97) + 622 }
        return bce ? -value : value
    }
}
