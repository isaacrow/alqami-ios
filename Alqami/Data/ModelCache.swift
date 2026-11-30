import CryptoKit
import Foundation

/// Downloads 3D models once and keeps them for offline use, checked against their SHA-256 when one is known.
/// Files are named after their fingerprint, so a rebuilt model replaces the cached one.
nonisolated enum ModelCache {
    enum Failure: LocalizedError {
        case notPublished
        case corrupt

        var errorDescription: String? {
            switch self {
            case .notPublished: "This 3D model hasn't been converted for iPhone yet."
            case .corrupt: "The 3D model didn't download correctly. Try again."
            }
        }
    }

    static let folder: URL = {
        let caches = (try? FileManager.default.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        let folder = caches.appending(path: "Models", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }()

    /// The model on disk: from the app bundle if a curator added it there, else the cache, else downloaded.
    static func local(remote: URL, fileName: String, sha256: String? = nil) async throws -> URL {
        let base = (fileName as NSString).deletingPathExtension
        if let bundled = Bundle.main.url(forResource: base, withExtension: "usdz") { return bundled }

        let file = folder.appending(path: (sha256.map { "\($0.prefix(12))-" } ?? "") + fileName)
        if FileManager.default.fileExists(atPath: file.path()) { return file }

        let (temp, response) = try await URLSession.shared.download(from: remote)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404 { throw Failure.notPublished }
        guard status == 200 else { throw URLError(.badServerResponse) }
        if let sha256 {
            let data = try Data(contentsOf: temp, options: .mappedIfSafe)
            let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard digest == sha256 else { throw Failure.corrupt }
        }
        try? FileManager.default.removeItem(at: file)
        try FileManager.default.moveItem(at: temp, to: file)
        return file
    }

    /// Bytes of everything cached, for the Studio's storage line.
    static func cachedBytes() -> Int {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return files.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    static func clear() {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
}
