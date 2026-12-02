import AppIntents
import Foundation
import Observation
import SwiftUI

// MARK: Publishing without an App Store release

/// The museum publishes new objects, tours, floor plans and beacons by changing a few files online: no App Store
/// release. A small manifest lists them with a version; when the version is newer than the one on the phone, the app
/// downloads each file, checks it's valid JSON, and uses it from the next launch (the bundled copy is the fallback).
///
/// Manifest (`content/manifest.json`): `{"version": 4, "files": {"artifacts.json": "https://…", "floorplan.json": "https://…"}}`
enum ContentFiles {
    /// Only these files can be replaced, and only by valid JSON.
    static let replaceable: Set<String> = ["artifacts.json", "iraq-monuments.json", "floorplan.json", "beacons.json"]

    static var folder: URL {
        let support = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        let folder = support.appending(path: "Content", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// The museum's latest copy if it has published one, else the one inside the app.
    nonisolated static func url(_ name: String, _ ext: String, bundle: Bundle = .main) -> URL? {
        let support = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
        if let updated = support?.appending(path: "Content/\(name).\(ext)"), FileManager.default.fileExists(atPath: updated.path()) {
            return updated
        }
        return bundle.url(forResource: name, withExtension: ext)
    }

    static var manifestURL: URL? {
        let custom = UserDefaults.standard.string(forKey: "content.manifest") ?? ""
        return URL(string: custom.isEmpty ? "https://isaacrow.github.io/alqami-ios/content/manifest.json" : custom)
    }

    private nonisolated struct Manifest: Decodable, Sendable {
        let version: Int
        let files: [String: String]
    }

    /// Once a launch, quietly. Nothing changes until the next launch.
    static func refresh() async {
        guard let url = manifestURL,
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let manifest = try? JSONDecoder().decode(Manifest.self, from: data),
              manifest.version > UserDefaults.standard.integer(forKey: "content.version") else { return }
        for (name, link) in manifest.files where replaceable.contains(name) {
            guard let source = URL(string: link),
                  let (file, reply) = try? await URLSession.shared.data(from: source),
                  (reply as? HTTPURLResponse)?.statusCode == 200,
                  (try? JSONSerialization.jsonObject(with: file)) != nil else { return } // all or nothing
            try? file.write(to: folder.appending(path: name), options: .atomic)
        }
        UserDefaults.standard.set(manifest.version, forKey: "content.version")
    }
}

// MARK: A warm iPhone

/// Long AR sessions in a warm gallery heat the iPhone. When iOS reports a serious thermal state, the app behaves as
/// in comfort mode (no particles, dust or spinning) and draws the camera less often, until it cools down.
nonisolated enum ThermalGuard {
    static var isHot: Bool {
        let state = ProcessInfo.processInfo.thermalState
        return state == .serious || state == .critical
    }
}

/// A small note on AR screens while the iPhone is warm.
struct WarmNotice: View {
    @Environment(AppSettings.self) private var settings
    @State private var hot = ThermalGuard.isHot

    var body: some View {
        Group {
            if hot {
                Label(settings.t("الجهاز دافئ: خففنا المؤثرات", "The iPhone is warm: effects are reduced"), systemImage: "thermometer.sun")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.bottom, 140)
                    .transition(.opacity)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            withAnimation { hot = ThermalGuard.isHot }
        }
    }
}

// MARK: Siri and Shortcuts know every object

nonisolated struct ArtifactEntity: AppEntity, Sendable {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Museum object"
    static let defaultQuery = ArtifactQuery()

    let id: String
    let title: String
    let period: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(period)")
    }
}

nonisolated struct ArtifactQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ArtifactEntity] {
        await MainActor.run { ArtifactQuery.all().filter { identifiers.contains($0.id) } }
    }

    func entities(matching string: String) async throws -> [ArtifactEntity] {
        await MainActor.run {
            ArtifactStore().search(string, category: nil, favorites: nil).prefix(20).map(ArtifactQuery.entity)
        }
    }

    func suggestedEntities() async throws -> [ArtifactEntity] {
        await MainActor.run { Array(ArtifactQuery.all().prefix(20)) }
    }

    @MainActor static func all() -> [ArtifactEntity] { ArtifactStore().artifacts.map(entity) }

    @MainActor static func entity(_ artifact: Artifact) -> ArtifactEntity {
        let arabic = Locale.current.language.languageCode?.identifier == "ar"
        return ArtifactEntity(id: artifact.id, title: artifact.title.text(arabic ? .ar : .en), period: artifact.period.text(arabic ? .ar : .en))
    }
}

/// "Open the Lamassu in Alqami": opens that object's page.
nonisolated struct OpenObjectIntent: AppIntent {
    static let title: LocalizedStringResource = "Open a museum object"

    @Parameter(title: "Object")
    var object: ArtifactEntity

    func perform() async throws -> some IntentResult & OpensIntent {
        let url = URL(string: "alqami://artifact/\(object.id)")!
        return .result(opensIntent: OpenURLIntent(url))
    }
}

// MARK: My own tour

/// The visitor's favourites as a narrated tour, in the order they were saved.
struct MyTourRow: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts

    var body: some View {
        let stops = artifacts.artifacts.filter { settings.favorites.contains($0.id) }.map { TourStop.artifact($0) }
        if stops.count >= 2 {
            NavigationLink {
                TourPlayerView(tour: Tour(id: "mine", title: LocalizedText(ar: "جولتي", en: "My tour"),
                                          blurb: LocalizedText(ar: "من مفضلتك", en: "From your favourites"),
                                          systemImage: "heart", stops: stops))
            } label: {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(settings.t("جولتي من المفضلة", "My tour from my favourites")).font(.headline)
                        Text(settings.t("\(stops.count) محطات", "\(stops.count) stops")).font(.caption).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "heart.fill").foregroundStyle(Theme.gold)
                }
            }
        }
    }
}
