import QuickLook
import StoreKit
import SwiftUI

/// Alqami's App Clip: scan a museum QR label (or an App Clip Code) without the app installed, and the object's
/// record opens at once, with its 3D model in AR Quick Look. Invoked with the AR site's URL, …/ar/<id>/.
@main
struct AlqamiClipApp: App {
    @State private var settings = AppSettings()
    @State private var artifacts = ArtifactStore()
    @State private var monuments = MonumentStore()
    @State private var invocation: URL?

    var body: some Scene {
        WindowGroup {
            ClipRootView(invocation: invocation)
                .environment(settings)
                .environment(artifacts)
                .environment(monuments)
                .environment(\.layoutDirection, settings.language.layoutDirection)
                .preferredColorScheme(.dark)
                .tint(Theme.gold)
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    invocation = activity.webpageURL
                }
                .onOpenURL { url in invocation = url }
        }
    }
}

struct ClipRootView: View {
    let invocation: URL?
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @State private var overlay = true
    @State private var preview: URL?
    @State private var loading = false
    @State private var failure: String?

    private var item: ClipItem? { ClipItem.resolve(invocation, artifacts: artifacts, monuments: monuments, language: settings.language) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                AlqamiLogo(height: 30)
                if let item {
                    AsyncImage(url: item.image) { image in image.resizable().scaledToFill() } placeholder: { Color.white.opacity(0.05) }
                        .frame(height: 260)
                        .frame(maxWidth: .infinity)
                        .clipShape(.rect(cornerRadius: Theme.cornerRadius))
                    Text(item.title).font(.largeTitle.weight(.bold))
                    Text(item.subtitle).foregroundStyle(.secondary)
                    Button {
                        Task { await openAR(item) }
                    } label: {
                        Label(loading ? settings.t("جارٍ التحميل…", "Loading…") : settings.t("شاهده بالواقع المعزز", "See it in AR"),
                              systemImage: "arkit")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .disabled(loading)
                    if let failure { Text(failure).font(.footnote).foregroundStyle(.red) }
                    Text(item.text).lineSpacing(4)
                    ForEach(item.rows, id: \.self) { row in Text(row).font(.footnote).foregroundStyle(.secondary) }
                } else {
                    Text(settings.t("امسح ملصق QR لقطعة في المتحف.", "Scan a museum object's QR label.")).font(.title3)
                }
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .appStoreOverlay(isPresented: $overlay) { SKOverlay.AppClipConfiguration(position: .bottom) }
        .quickLookPreview($preview)
    }

    /// Downloads the object's real-size model from the AR site and opens it in AR Quick Look.
    private func openAR(_ item: ClipItem) async {
        loading = true
        defer { loading = false }
        do {
            let (temp, response) = try await URLSession.shared.download(from: item.model)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let file = FileManager.default.temporaryDirectory.appending(path: item.model.lastPathComponent)
            try? FileManager.default.removeItem(at: file)
            try FileManager.default.moveItem(at: temp, to: file)
            preview = file
        } catch {
            failure = settings.t("تعذّر تحميل النموذج.", "The model didn't download.")
        }
    }
}

/// What the invocation URL points at.
struct ClipItem {
    let title: String
    let subtitle: String
    let text: String
    let rows: [String]
    let image: URL?
    /// The real-size USDZ on the AR site, next to the page: …/models/<file>.
    let model: URL

    static func resolve(_ url: URL?, artifacts: ArtifactStore, monuments: MonumentStore, language: AppLanguage) -> ClipItem? {
        guard let url, let id = url.path().firstMatch(of: /\/ar\/([^\/]+)/).map({ String($0.output.1) }) else { return nil }
        // …/ar/<id>/ → the site's root, whose models/ folder holds the files.
        var site = url
        while site.pathComponents.count > 1, site.lastPathComponent != "ar" { site.deleteLastPathComponent() }
        site.deleteLastPathComponent()
        if let monument = monuments.monuments.first(where: { $0.id == id }) {
            return ClipItem(title: monument.name(language),
                            subtitle: language == .ar ? "الارتفاع \(Int(monument.realHeight)) م" : "\(Int(monument.realHeight)) m tall",
                            text: monument.summary(language) ?? "", rows: [], image: monument.image,
                            model: site.appending(path: "models/\(monument.model)"))
        }
        if let artifact = artifacts.artifacts.first(where: { ModelNaming.usdzName(for: $0.id) == "\(id).usdz" }) {
            return ClipItem(title: artifact.title.text(language),
                            subtitle: "\(artifact.period.text(language)) · \(artifact.institution.text(language))",
                            text: artifact.description.text(language),
                            rows: [artifact.dimensions, artifact.material?.text(language), artifact.itemCode].compactMap { $0 },
                            image: artifact.imageURL, model: site.appending(path: "models/\(artifact.modelFileName)"))
        }
        return nil
    }
}
