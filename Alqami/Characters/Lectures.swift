import Foundation
import SwiftUI
import WebKit

/// Shaykh Ahmad al-Waili's own recorded lectures, from Alqami 8: 148 lectures cut into passages of about a minute
/// (YouTube's automatic Arabic captions, so the recording at the linked second is the authority, not the text).
///
/// The museums visitors trust most with real people (Dimensions in Testimony, the WWII Museum's veterans) never let
/// AI make up the person's words: they match the question to a real recording and play it. So al-Waili answers with
/// his own voice: the passages that match the visitor's question, playable from that second.
nonisolated struct LectureHit: Identifiable, Hashable, Sendable {
    var id: String { "\(video)-\(start)" }
    let video: String
    let title: String
    let start: Int
    let text: String

    var url: URL { URL(string: "https://www.youtube.com/watch?v=\(video)&t=\(start)s")! }
    var embed: URL { URL(string: "https://www.youtube.com/embed/\(video)?start=\(start)&autoplay=1&playsinline=1")! }
    var time: String { String(format: "%d:%02d", start / 60, start % 60) }
}

/// BM25 over normalised Arabic words, as in Alqami 8's lectureSearch.ts.
nonisolated final class LectureLibrary: @unchecked Sendable {
    static let shared = LectureLibrary()

    private struct File: Decodable {
        let lectures: [[String]]
        let passages: [Passage]
    }

    private struct Passage: Decodable {
        let lecture: Int
        let start: Int
        let text: String
        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()
            lecture = try container.decode(Int.self)
            start = try container.decode(Int.self)
            text = try container.decode(String.self)
        }
    }

    private let lock = NSLock()
    private var loaded = false
    private var lectures: [[String]] = []
    private var passages: [Passage] = []
    private var postings: [String: [(Int, Int)]] = [:]
    private var lengths: [Int] = []
    private var average: Double = 1

    private static let stop: Set<String> = Set(("في من على الى عن ان او ثم ما لا لم لن قد هذا هذه ذلك تلك هو هي هم انا انت نحن كان كانت يكون التي الذي الذين كل بعض اي اذا لو مع عند بين حتى كما لكن بل هل يا و ف ب ل ك شنو هاي هذي اللي هيه هواي يعني ايضا جدا قال له لها لهم به بها فيه فيها منه منها عليه عليها اليه").split(separator: " ").map(String.init))

    /// Arabic as one spelling: no diacritics or tatweel; alef forms, taa marbuta, alef maqsura and hamza seats folded.
    static func normalize(_ text: String) -> String {
        var out = ""
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x064B...0x0670, 0x065F, 0x0640: continue // diacritics, tatweel
            case 0x0623, 0x0625, 0x0622, 0x0671: out.unicodeScalars.append("\u{0627}")
            case 0x0629: out.unicodeScalars.append("\u{0647}")
            case 0x0649: out.unicodeScalars.append("\u{064A}")
            case 0x0624: out.unicodeScalars.append("\u{0648}")
            case 0x0626: out.unicodeScalars.append("\u{064A}")
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out.lowercased()
    }

    /// Words, each with its common prefixes taken off (و، ف، ب، ك، ل + ال).
    static func words(_ text: String) -> [String] {
        var out: [String] = []
        let pieces = normalize(text).split { character in
            !(character.isLetter || character.isNumber)
        }
        for piece in pieces {
            var word = String(piece)
            for prefix in ["وال", "فال", "بال", "كال", "لال", "ال", "لل"] where word.hasPrefix(prefix) && word.count - prefix.count >= 2 {
                word = String(word.dropFirst(prefix.count))
                break
            }
            if word.count > 3, let first = word.first, first == "و" || first == "ف" { word.removeFirst() }
            guard word.count >= 2, !stop.contains(word) else { continue }
            out.append(word)
        }
        return out
    }

    private func loadIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard !loaded else { return }
        loaded = true
        guard let url = Bundle.main.url(forResource: "waili-lectures", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else { return }
        lectures = file.lectures
        passages = file.passages
        lengths = []
        lengths.reserveCapacity(passages.count)
        for (index, passage) in passages.enumerated() {
            var counts: [String: Int] = [:]
            let list = Self.words(passage.text)
            for word in list { counts[word, default: 0] += 1 }
            for (word, count) in counts { postings[word, default: []].append((index, count)) }
            lengths.append(list.count)
        }
        average = Double(lengths.reduce(0, +)) / Double(max(lengths.count, 1))
    }

    /// The best passages for a question, best first (off the main thread).
    func search(_ question: String, limit: Int = 3) async -> [LectureHit] {
        let library = self
        return await Task.detached(priority: .userInitiated) { () -> [LectureHit] in
            library.rank(question, limit: limit)
        }.value
    }

    private func rank(_ question: String, limit: Int) -> [LectureHit] {
        loadIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        let terms: Set<String> = Set(Self.words(question))
        guard !terms.isEmpty, !passages.isEmpty else { return [] }
        let n: Double = Double(passages.count)
        var scores: [Int: Double] = [:]
        for term in terms {
            guard let list = postings[term] else { continue }
            let documents: Double = Double(list.count)
            let idf: Double = log(1 + (n - documents + 0.5) / (documents + 0.5))
            for (passage, count) in list {
                let tf: Double = Double(count)
                let lengthRatio: Double = Double(lengths[passage]) / average
                let norm: Double = tf * 2.2 / (tf + 1.2 * (0.25 + 0.75 * lengthRatio))
                scores[passage, default: 0] += idf * norm
            }
        }
        let best: [(key: Int, value: Double)] = Array(scores.sorted { $0.value > $1.value }.prefix(limit))
        var hits: [LectureHit] = []
        for (index, _) in best {
            let passage = passages[index]
            guard passage.lecture < lectures.count, lectures[passage.lecture].count >= 2 else { continue }
            let lecture = lectures[passage.lecture]
            hits.append(LectureHit(video: lecture[0], title: lecture[1], start: passage.start, text: passage.text))
        }
        return hits
    }
}

// MARK: Hearing him

/// "Hear him say it": a passage of his lecture, played from its second.
struct LectureClipCard: View {
    let hit: LectureHit
    let play: () -> Void
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Button(action: play) {
            HStack(alignment: .top, spacing: Theme.Spacing.s) {
                Image(systemName: "play.circle.fill").font(.title2).foregroundStyle(Theme.gold)
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("اسمعه يقول ذلك · \(hit.time)", "Hear him say it · \(hit.time)"))
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.gold)
                    Text(hit.title).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Text("«\(hit.text.prefix(140))…»").font(.caption).lineLimit(3).multilineTextAlignment(.leading)
                }
            }
            .padding(10)
            .background(Theme.gold.opacity(0.1), in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(settings.t("استمع إلى المحاضرة: \(hit.title)", "Play the lecture: \(hit.title)"))
    }
}

/// The lecture itself, from that second, inside the app.
struct LecturePlayerSheet: View {
    let hit: LectureHit
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                YouTubeEmbed(url: hit.embed)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: Theme.cornerRadius))
                Text(hit.title).font(.headline)
                Text(settings.t("من الدقيقة \(hit.time). النص تفريغ آلي؛ التسجيل هو المرجع.",
                                "From \(hit.time). The text is a machine transcript; the recording is the authority."))
                    .font(.caption).foregroundStyle(.secondary)
                ScrollView { Text(hit.text).font(.body) }
                Link(destination: hit.url) {
                    Label(settings.t("افتحها في يوتيوب", "Open in YouTube"), systemImage: "arrow.up.forward.app")
                }
            }
            .padding(Theme.Spacing.l)
            .navigationTitle(settings.t("محاضرات الشيخ الوائلي", "Shaykh al-Waili's lectures"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(settings.t("إغلاق", "Close")) { dismiss() } } }
        }
    }
}

private struct YouTubeEmbed: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.isOpaque = false
        view.backgroundColor = .black
        view.load(URLRequest(url: url))
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

/// Search every passage of his lectures.
struct LectureSearchView: View {
    @Environment(AppSettings.self) private var settings
    @State private var query = ""
    @State private var hits: [LectureHit] = []
    @State private var playing: LectureHit?

    private let starters = ["الحسين", "الصبر", "العباس", "الأخلاق", "الشباب", "الدعاء", "كربلاء", "الأم"]

    var body: some View {
        List {
            if hits.isEmpty {
                Section(settings.t("ابدأ من موضوع", "Start from a topic")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(starters, id: \.self) { topic in
                                Button(topic) { query = topic; run() }.buttonStyle(.glass)
                            }
                        }
                    }
                }
            }
            ForEach(hits) { hit in
                LectureClipCard(hit: hit) { playing = hit }
            }
        }
        .searchable(text: $query, prompt: settings.t("ابحث في محاضراته", "Search his lectures"))
        .onSubmit(of: .search, run)
        .navigationTitle(settings.t("محاضرات الشيخ الوائلي", "Shaykh al-Waili's lectures"))
        .sheet(item: $playing) { LecturePlayerSheet(hit: $0) }
    }

    private func run() {
        let text = query
        Task { hits = await LectureLibrary.shared.search(text, limit: 20) }
    }
}
