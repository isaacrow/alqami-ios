import CoreLocation
import Foundation
import Observation

/// A monument or statue in Iraq with a true-size 3D model (from Daldal's landmark models).
///
/// `Resources/Data/iraq-monuments.json` joins Daldal's `models.json` (file, checksum, real height and footprint)
/// with names, descriptions and coordinates from Daldal's heritage catalogue and Wikidata (CC0).
nonisolated struct Monument: Codable, Identifiable, Hashable, Sendable {
    let id: String // Wikidata QID
    let nameAr: String?
    let nameEn: String?
    let summaryAr: String?
    let summaryEn: String?
    let latitude: Double
    let longitude: Double
    let imageURL: String?
    let isWorldHeritage: Bool
    let model: String
    let modelBytes: Int
    let sha256: String
    let icon: String?
    /// Real height in metres. The model itself is 1 unit tall.
    let height: Double?
    /// Real width and depth in metres (east-west, north-south).
    let footprint: [Double]?
    /// "TripoSR (MIT), from one photo" or "Hand-built from the monument's documented proportions".
    let generator: String?
    /// The Commons page of the photo the model was made from (author and licence are listed there).
    let photo: String?

    func name(_ language: AppLanguage) -> String {
        (language == .ar ? nameAr : nameEn) ?? nameAr ?? nameEn ?? id
    }

    func summary(_ language: AppLanguage) -> String? {
        (language == .ar ? summaryAr : summaryEn) ?? summaryEn ?? summaryAr
    }

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
    var image: URL? { imageURL.flatMap { URL(string: $0, encodingInvalidCharacters: true) } }
    var iconURL: URL? { icon.map { AppConfig.monumentModels.appending(path: $0) } }
    var photoURL: URL? { photo.flatMap { URL(string: $0, encodingInvalidCharacters: true) } }
    var wikidataURL: URL { URL(string: "https://www.wikidata.org/wiki/\(id)")! }
    var isAIReconstruction: Bool { generator?.hasPrefix("TripoSR") ?? false }
    var realHeight: Double { height ?? 10 }
}

@Observable
final class MonumentStore {
    let monuments: [Monument]

    /// Within this distance the app offers "at the real site" AR, placed by GPS and compass.
    static let onSiteRadius: CLLocationDistance = 1_500

    init(bundle: Bundle = .main) {
        if let url = bundle.url(forResource: "iraq-monuments", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([Monument].self, from: data) {
            monuments = list.sorted { ($0.height ?? 0) > ($1.height ?? 0) }
        } else {
            assertionFailure("iraq-monuments.json is missing or invalid")
            monuments = []
        }
    }

    func nearest(to location: CLLocation?) -> (Monument, CLLocationDistance)? {
        guard let location else { return nil }
        return monuments.map { ($0, $0.location.distance(from: location)) }.min { $0.1 < $1.1 }
    }

    func localModel(_ monument: Monument) async throws -> URL {
        try await ModelCache.local(remote: AppConfig.monumentModels.appending(path: monument.model),
                                   fileName: monument.model, sha256: monument.sha256)
    }
}
