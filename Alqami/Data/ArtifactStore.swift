import Foundation
import Observation

/// One converted model in the artifact models release (`artifact-models.json`, written by scripts/convert_models.py).
nonisolated struct PublishedModel: Codable, Hashable, Sendable {
    let id: String
    let file: String
    let bytes: Int
    let sha256: String
}

/// The museum collection: bundled records, plus which models have been published as USDZ.
@Observable
final class ArtifactStore {
    let artifacts: [Artifact]
    let categories: [(id: String, label: LocalizedText)]
    private(set) var published: [String: PublishedModel] = [:]
    /// Artifacts the Museum Lens can recognise by camera (in Alqami 8's DINOv2 index), for the "Lens ✓" badge.
    let lensReady: Set<String>
    private(set) var manifestLoaded = false

    init(bundle: Bundle = .main) {
        let list: [Artifact]
        if let url = bundle.url(forResource: "artifacts", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([Artifact].self, from: data) {
            list = decoded
        } else {
            assertionFailure("artifacts.json is missing or invalid")
            list = []
        }
        artifacts = list
        lensReady = Self.lensKeys(for: list, bundle: bundle)
        var seen = Set<String>()
        categories = list.compactMap { artifact in
            guard seen.insert(artifact.category).inserted else { return nil }
            return (artifact.category, Self.categoryNames[artifact.category] ?? artifact.categoryLabel)
        }
    }

    static let categoryNames: [String: LocalizedText] = [
        "artifact": LocalizedText(ar: "قطع أثرية", en: "Artifacts"),
        "manuscripts": LocalizedText(ar: "مخطوطات", en: "Manuscripts"),
        "islamic-art": LocalizedText(ar: "فنون إسلامية", en: "Islamic art"),
        "history": LocalizedText(ar: "تاريخ", en: "History"),
        "heritage": LocalizedText(ar: "تراث", en: "Heritage"),
        "culture": LocalizedText(ar: "ثقافة", en: "Culture"),
        "museum": LocalizedText(ar: "المتحف", en: "Museum"),
    ]

    func artifact(id: String) -> Artifact? { artifacts.first { $0.id == id } }

    private struct IndexKeys: Decodable {
        struct Entry: Decodable { let key: String }
        let entries: [Entry]
    }

    private static func lensKeys(for list: [Artifact], bundle: Bundle) -> Set<String> {
        guard let url = bundle.url(forResource: "recognition-dinov2s", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let index = try? JSONDecoder().decode(IndexKeys.self, from: data) else { return [] }
        let keys = Set(index.entries.map(\.key))
        return Set(list.filter { keys.contains($0.itemCode) || keys.contains("artifact:\($0.id)") }.map(\.id))
    }

    func search(_ query: String, category: String?, favorites: Set<String>?) -> [Artifact] {
        let needle = Self.fold(query)
        return artifacts.filter { artifact in
            if let category, artifact.category != category { return false }
            if let favorites, !favorites.contains(artifact.id) { return false }
            guard !needle.isEmpty else { return true }
            let haystack = [artifact.title.ar, artifact.title.en, artifact.subtitle?.ar ?? "", artifact.subtitle?.en ?? "",
                            artifact.period.ar, artifact.period.en, artifact.creator.ar, artifact.creator.en, artifact.itemCode]
                .map(Self.fold).joined(separator: " ")
            return haystack.contains(needle)
        }
    }

    /// Search that ignores case, diacritics and the usual Arabic spelling variants (أ إ آ → ا, ة → ه, ى → ي).
    nonisolated static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "[أإآ]", with: "ا", options: .regularExpression)
            .replacingOccurrences(of: "ة", with: "ه")
            .replacingOccurrences(of: "ى", with: "ي")
            .replacingOccurrences(of: "\u{0640}", with: "") // tatweel
    }

    // MARK: Models

    func hasModel(_ artifact: Artifact) -> Bool {
        published[artifact.id] != nil || Bundle.main.url(forResource: artifact.modelFileName, withExtension: nil) != nil
    }

    /// Reads which artifacts have a USDZ model (fresh when online, else the saved copy).
    func loadModelManifest() async {
        let saved = ModelCache.folder.appending(path: "artifact-models.json")
        if let (data, response) = try? await URLSession.shared.data(from: AppConfig.artifactModels.appending(path: "artifact-models.json")),
           (response as? HTTPURLResponse)?.statusCode == 200,
           (try? JSONDecoder().decode([PublishedModel].self, from: data)) != nil {
            try? data.write(to: saved, options: .atomic)
        }
        if let data = try? Data(contentsOf: saved),
           let list = try? JSONDecoder().decode([PublishedModel].self, from: data) {
            published = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        }
        manifestLoaded = true
    }

    func localModel(for artifact: Artifact) async throws -> URL {
        let entry = published[artifact.id]
        let file = entry?.file ?? artifact.modelFileName
        return try await ModelCache.local(remote: AppConfig.artifactModels.appending(path: file),
                                          fileName: file, sha256: entry?.sha256)
    }
}
