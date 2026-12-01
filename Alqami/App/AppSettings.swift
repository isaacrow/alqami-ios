import Observation
import SwiftUI

nonisolated enum AppLanguage: String, CaseIterable, Sendable {
    case ar, en

    var locale: Locale { Locale(identifier: self == .ar ? "ar_IQ" : "en_US") }
    var speechCode: String { self == .ar ? "ar-SA" : "en-US" }
    var layoutDirection: LayoutDirection { self == .ar ? .rightToLeft : .leftToRight }
}

/// Language and favourites, kept between launches.
@Observable
final class AppSettings {
    var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    private(set) var favorites: Set<String> {
        didSet { UserDefaults.standard.set(Array(favorites), forKey: "favorites") }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: "language").flatMap(AppLanguage.init(rawValue:))
        let system: AppLanguage = Locale.preferredLanguages.first?.hasPrefix("en") == true ? .en : .ar
        language = saved ?? system
        favorites = Set(UserDefaults.standard.stringArray(forKey: "favorites") ?? [])
    }

    /// The Arabic or English wording, by the chosen language.
    func t(_ ar: String, _ en: String) -> String { language == .ar ? ar : en }

    /// Objects opened on this visit (today), for the My Visit card.
    private(set) var visited: [String] = UserDefaults.standard.stringArray(forKey: "visited.\(AppSettings.today)") ?? []

    /// Every object ever found (opened or recognised), for the family quests.
    private(set) var collected: [String] = UserDefaults.standard.stringArray(forKey: "collected") ?? []

    func collect(_ id: String) {
        guard !collected.contains(id) else { return }
        collected.append(id)
        UserDefaults.standard.set(collected, forKey: "collected")
    }

    func markVisited(_ id: String) {
        collect(id)
        guard !visited.contains(id) else { return }
        visited.append(id)
        UserDefaults.standard.set(visited, forKey: "visited.\(Self.today)")
    }

    private static var today: String { Date.now.formatted(.iso8601.year().month().day()) }

    func isFavorite(_ id: String) -> Bool { favorites.contains(id) }

    func toggleFavorite(_ id: String) {
        if favorites.contains(id) { favorites.remove(id) } else { favorites.insert(id) }
    }
}

/// Where the app's published files live.
nonisolated enum AppConfig {
    /// Alqami 8 on GitHub Pages: artifact photos and the original GLB models.
    static let alqamiSite = URL(string: "https://isaacrow.github.io/alqami8/")!
    /// USDZ versions of the artifact models (made by scripts/build_models.sh), published as a GitHub release.
    /// RealityKit can't open GLB, so the app reads these.
    static let artifactModels = URL(string: "https://github.com/isaacrow/alqami-ios/releases/download/models-2/")!
    /// Daldal's life-size Iraqi monument models (github.com/isaacrow/daldal-maps, release "landmarks-1").
    static let monumentModels = URL(string: "https://github.com/isaacrow/daldal-maps/releases/download/landmarks-1/")!
}
