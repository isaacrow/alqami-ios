import CoreNFC
import SwiftUI
import UIKit
import VisionKit

// MARK: Number on the label

/// The most common museum-app feature: type the number printed on a label and the object opens.
struct NumberLookupView: View {
    let onOpen: (Artifact) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @State private var digits = ""

    private var matches: [Artifact] {
        guard !digits.isEmpty else { return [] }
        return artifacts.artifacts.filter { artifact in
            let numbers = (artifact.itemCode + " " + artifact.id).split(whereSeparator: { !$0.isNumber }).map(String.init)
            return numbers.contains { $0 == digits || $0.trimmingPrefix("0") == digits.trimmingPrefix("0") }
        }
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            Text(digits.isEmpty ? settings.t("اكتب رقم البطاقة", "Type the label's number") : digits)
                .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                .frame(maxWidth: .infinity, minHeight: 64)
                .environment(\.layoutDirection, .leftToRight)
            if let first = matches.first {
                Button {
                    onOpen(first)
                    dismiss()
                } label: {
                    HStack {
                        RemoteImage(url: first.imageURL).frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 10))
                        VStack(alignment: .leading) {
                            Text(first.title.text(settings.language)).font(.headline).lineLimit(2)
                            Text(first.itemCode).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.forward")
                    }
                    .padding(Theme.Spacing.m)
                    .background(Theme.card, in: .rect(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            } else if !digits.isEmpty {
                Text(settings.t("لا قطعة بهذا الرقم", "No object with this number")).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "✓"], id: \.self) { key in
                    Button {
                        switch key {
                        case "⌫": if !digits.isEmpty { digits.removeLast() }
                        case "✓": if let first = matches.first { onOpen(first); dismiss() }
                        default: if digits.count < 6 { digits.append(key) }
                        }
                    } label: {
                        Text(key).font(.title.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 64)
                    }
                    .buttonStyle(.glass)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            Spacer()
        }
        .padding(Theme.Spacing.l)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("رقم القطعة", "Object number"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: NFC labels

/// Reads an NFC tag beside an object (holding an Alqami link, an ALQAMI:<id> label or a museum link), Core NFC.
final class NFCLabelReader: NSObject, NFCNDEFReaderSessionDelegate {
    var onText: (String) -> Void = { _ in }
    private var session: NFCNDEFReaderSession?

    static var isAvailable: Bool { NFCNDEFReaderSession.readingAvailable }

    func begin(prompt: String) {
        guard Self.isAvailable else { return }
        let session = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: true)
        session.alertMessage = prompt
        session.begin()
        self.session = session
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: any Error) {}

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        let texts = messages.flatMap(\.records).compactMap { record -> String? in
            if let url = record.wellKnownTypeURIPayload() { return url.absoluteString }
            return record.wellKnownTypeTextPayload().0
        }
        guard let first = texts.first else { return }
        Task { @MainActor in self.onText(first) }
    }
}

// MARK: Looks like this

/// "Objects that look like this", from Alqami 8's DINOv2 views of the collection: the closest objects by appearance.
nonisolated enum SimilarObjects {
    private struct IndexFile: Decodable {
        struct Entry: Decodable { let key: String; let views: [String] }
        let entries: [Entry]
    }

    /// Artifact ids most like `id`, nearest first. `keyFor` maps an index key to an artifact id.
    static func similar(to id: String, keyFor: [String: String], limit: Int = 10) -> [String] {
        guard let url = Bundle.main.url(forResource: "recognition-dinov2s", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(IndexFile.self, from: data) else { return [] }
        var vectors: [String: [Float]] = [:]
        for entry in file.entries {
            guard let artifact = keyFor[entry.key] else { continue }
            let views = entry.views.compactMap(DinoRecognizer.decodeView)
            guard let first = views.first else { continue }
            var mean = [Float](repeating: 0, count: first.count)
            for view in views { for i in mean.indices { mean[i] += view[i] } }
            let norm = sqrt(mean.reduce(0) { $0 + $1 * $1 })
            if norm > 0 { vectors[artifact] = mean.map { $0 / norm } }
        }
        guard let target = vectors[id] else { return [] }
        return vectors.filter { $0.key != id }
            .map { ($0.key, zip($0.value, target).reduce(Float(0)) { $0 + $1.0 * $1.1 }) }
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map(\.0)
    }
}

// MARK: Live Text on photos

/// The object's photo full screen with Live Text and Visual Look Up (VisionKit): select Arabic writing on a
/// manuscript, copy or translate it, look things up.
struct LiveTextPhotoView: View {
    let url: URL?
    let title: String
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image {
                LiveTextImage(image: image).ignoresSafeArea()
            } else {
                ProgressView().tint(Theme.gold)
            }
        }
        .overlay(alignment: .top) {
            HStack {
                Text(title).font(.headline).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            if ImageAnalyzer.isSupported {
                // Apple's Live Text doesn't read Arabic script yet; Visual Look Up and Latin script work.
                Text(settings.t("اضغط مطولاً لتحديد النص اللاتيني أو للبحث البصري (قراءة الخط العربي غير مدعومة بعد من Apple)",
                                "Touch and hold to select Latin-script text or use Visual Look Up (Apple doesn't read Arabic script yet)"))
                    .font(.footnote).glassPanel().padding(Theme.Spacing.xl)
            }
        }
        .task {
            guard let url, let (data, _) = try? await URLSession.shared.data(from: url) else { return }
            image = UIImage(data: data)
        }
        .statusBarHidden()
    }
}

private struct LiveTextImage: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView(image: image)
        view.contentMode = .scaleAspectFit
        view.isUserInteractionEnabled = true
        guard ImageAnalyzer.isSupported else { return view }
        let interaction = ImageAnalysisInteraction()
        interaction.preferredInteractionTypes = .automatic
        view.addInteraction(interaction)
        Task {
            let analyzer = ImageAnalyzer()
            let configuration = ImageAnalyzer.Configuration([.text, .visualLookUp])
            if let analysis = try? await analyzer.analyze(image, configuration: configuration) {
                interaction.analysis = analysis
            }
        }
        return view
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {}
}

// MARK: My Visit

/// Today's visit as a card to keep or share: the objects seen, the date, the museum.
struct MyVisitView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts

    private var seen: [Artifact] { settings.visited.compactMap { artifacts.artifact(id: $0) } }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.l) {
                if seen.isEmpty {
                    ContentUnavailableView(settings.t("لم تفتح أي قطعة اليوم بعد", "You haven't opened any objects today"),
                                           systemImage: "figure.walk", description: Text(settings.t("ما تفتحه يُجمع هنا في بطاقة زيارتك.", "What you open is gathered here into your visit card.")))
                } else {
                    card
                    if let image = ImageRenderer(content: card.environment(settings).frame(width: 380)).uiImage {
                        ShareLink(item: Image(uiImage: image), preview: SharePreview(settings.t("زيارتي لمتحف علقمي", "My Alqami visit"), image: Image(uiImage: image))) {
                            Label(settings.t("مشاركة بطاقة زيارتي", "Share my visit card"), systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                        .controlSize(.large)
                    }
                    VisitRating()
                }
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("زيارتي", "My visit"))
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                AlqamiLogo(height: 34)
                Spacer()
                Text(Date.now, format: .dateTime.day().month(.wide).year()).font(.caption).foregroundStyle(.secondary)
            }
            Text(settings.t("زيارتي لمتحف علقمي للتراث", "My visit to the Alqami Heritage Museum")).font(.title3.weight(.bold))
            Text(settings.t("\(seen.count) قطعة", "\(seen.count) objects")).font(.subheadline).foregroundStyle(Theme.gold)
            ForEach(seen.prefix(8)) { artifact in
                HStack(spacing: Theme.Spacing.s) {
                    Image(systemName: "seal.fill").foregroundStyle(Theme.gold).font(.caption)
                    Text(artifact.title.text(settings.language)).font(.callout).lineLimit(1)
                }
            }
            if seen.count > 8 {
                Text(settings.t("و\(seen.count - 8) أخرى", "and \(seen.count - 8) more")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(Theme.Spacing.l)
        .background(LinearGradient(colors: [Theme.gold.opacity(0.25), Theme.card], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: .rect(cornerRadius: Theme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.cornerRadius).strokeBorder(Theme.gold.opacity(0.4)))
        .foregroundStyle(.white)
    }
}

/// "How was your visit?": one tap, kept on this device for the museum's staff (no name, no account).
struct VisitRating: View {
    @Environment(AppSettings.self) private var settings
    @AppStorage("visit.rated") private var ratedDay = ""

    var body: some View {
        VStack(spacing: Theme.Spacing.s) {
            if ratedDay == Date.now.formatted(.iso8601.year().month().day()) {
                Label(settings.t("شكراً لتقييمك", "Thank you for rating your visit"), systemImage: "checkmark.circle").foregroundStyle(Theme.gold)
            } else {
                Text(settings.t("كيف كانت زيارتك؟", "How was your visit?")).font(.headline)
                HStack(spacing: Theme.Spacing.m) {
                    ForEach(1...5, id: \.self) { stars in
                        Button {
                            DwellLog.count("rating.\(stars)")
                            ratedDay = Date.now.formatted(.iso8601.year().month().day())
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        } label: {
                            Image(systemName: "star.fill").font(.title2).foregroundStyle(Theme.gold)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(settings.t("\(stars) من ٥", "\(stars) out of 5"))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(Theme.Spacing.l)
        .background(Theme.card, in: .rect(cornerRadius: Theme.cornerRadius))
    }
}
