import Foundation

/// Where a content file comes from: the museum's newest published copy (see ContentUpdates.swift), or the app's own.
/// In its own file so the App Clip shares it.
enum ContentFiles {
    /// The museum's latest copy if it has published one, else the one inside the app.
    nonisolated static func url(_ name: String, _ ext: String, bundle: Bundle = .main) -> URL? {
        let support = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
        if let updated = support?.appending(path: "Content/\(name).\(ext)"), FileManager.default.fileExists(atPath: updated.path()) {
            return updated
        }
        return bundle.url(forResource: name, withExtension: ext)
    }
}
