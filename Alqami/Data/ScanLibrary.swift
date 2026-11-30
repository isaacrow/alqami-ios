import Foundation
import Observation

/// An object the visitor or curator scanned into 3D with Object Capture. Object Capture models are in real
/// metres, so they open in AR at true size with no scaling.
nonisolated struct ScannedObject: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    let created: Date
    /// The artifact this scan belongs to, when a curator linked it.
    var artifactID: String?

    var folder: URL { ScanLibrary.root.appending(path: id.uuidString, directoryHint: .isDirectory) }
    var modelURL: URL { folder.appending(path: "model.usdz") }
    var imagesFolder: URL { folder.appending(path: "Images", directoryHint: .isDirectory) }
    var checkpointFolder: URL { folder.appending(path: "Checkpoint", directoryHint: .isDirectory) }
    var hasModel: Bool { FileManager.default.fileExists(atPath: modelURL.path()) }
}

/// The visitor's scans (Documents/Scans) and the objects the Lens was taught (Documents/ReferenceObjects).
@Observable
final class ScanLibrary {
    private(set) var scans: [ScannedObject] = []
    /// Artifact ids the Lens can recognise from a taught ARKit reference object.
    private(set) var taughtObjects: [String] = []

    nonisolated static let root: URL = documents.appending(path: "Scans", directoryHint: .isDirectory)
    nonisolated static let referenceObjects: URL = documents.appending(path: "ReferenceObjects", directoryHint: .isDirectory)
    private static var index: URL { root.appending(path: "index.json") }

    nonisolated private static var documents: URL {
        (try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
    }

    init() {
        try? FileManager.default.createDirectory(at: Self.root, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: Self.referenceObjects, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: Self.index),
           let list = try? JSONDecoder().decode([ScannedObject].self, from: data) {
            scans = list
        }
        refreshTaught()
    }

    /// A new, empty scan with its image and checkpoint folders ready for Object Capture.
    func newScan(named name: String) -> ScannedObject {
        let scan = ScannedObject(id: UUID(), name: name, created: .now, artifactID: nil)
        try? FileManager.default.createDirectory(at: scan.imagesFolder, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: scan.checkpointFolder, withIntermediateDirectories: true)
        return scan
    }

    func save(_ scan: ScannedObject) {
        if let index = scans.firstIndex(where: { $0.id == scan.id }) { scans[index] = scan } else { scans.insert(scan, at: 0) }
        persist()
    }

    func delete(_ scan: ScannedObject) {
        try? FileManager.default.removeItem(at: scan.folder)
        scans.removeAll { $0.id == scan.id }
        persist()
    }

    /// Frees the photos once the model is built (they can be several hundred MB).
    func discardPhotos(of scan: ScannedObject) {
        try? FileManager.default.removeItem(at: scan.imagesFolder)
        try? FileManager.default.removeItem(at: scan.checkpointFolder)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(scans) { try? data.write(to: Self.index, options: .atomic) }
    }

    // MARK: Taught objects

    nonisolated static func referenceObjectURL(for artifactID: String) -> URL {
        referenceObjects.appending(path: (ModelNaming.usdzName(for: artifactID) as NSString).deletingPathExtension + ".arobject")
    }

    func refreshTaught() {
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.referenceObjects, includingPropertiesForKeys: nil)) ?? []
        taughtObjects = files.filter { $0.pathExtension == "arobject" }.map { $0.deletingPathExtension().lastPathComponent }
    }

    func forget(taught id: String) {
        try? FileManager.default.removeItem(at: Self.referenceObjects.appending(path: "\(id).arobject"))
        refreshTaught()
    }
}
