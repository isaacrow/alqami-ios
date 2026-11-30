import CoreImage
import Foundation
import ImageIO
import UIKit
import Vision

/// Recognises artifacts and monuments in the camera picture by visual similarity, the native counterpart of
/// Alqami 8's DINOv2 index: Vision computes a feature print for each catalogue photo once (cached on disk), then
/// for the middle of each camera frame, and the closest print wins — but only when it is clearly closer than the
/// runner-up, and for several frames in a row.
nonisolated final class FeaturePrintIndex: @unchecked Sendable {
    struct Entry: Sendable {
        let key: String // "artifact:<id>" or "monument:<id>"
        let url: URL
    }

    struct Match: Sendable, Equatable {
        let key: String
        /// 0...1: how much closer the best match is than the runner-up.
        let confidence: Double
        /// Where the object is in the upright picture (0…1 from the top-left), when the recogniser can tell.
        var box: CGRect? = nil
    }

    private let lock = NSLock()
    private var prints: [(key: String, print: VNFeaturePrintObservation)] = []
    private let folder: URL

    init() {
        let caches = (try? FileManager.default.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        folder = caches.appending(path: "FeaturePrints", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    var count: Int { lock.withLock { prints.count } }

    /// Computes (or reads back) a print for every entry. Calls `progress` with the number done.
    func build(_ entries: [Entry], progress: @escaping @Sendable (Int) -> Void) async {
        var done = 0
        await withTaskGroup(of: Void.self) { group in
            var iterator = entries.makeIterator()
            // Six downloads at a time.
            for _ in 0..<6 {
                guard let entry = iterator.next() else { break }
                group.addTask { await self.add(entry) }
            }
            for await _ in group {
                done += 1
                progress(done)
                if let entry = iterator.next() {
                    group.addTask { await self.add(entry) }
                }
            }
        }
    }

    private func add(_ entry: Entry) async {
        if lock.withLock({ prints.contains { $0.key == entry.key } }) { return }
        guard let print = await featurePrint(for: entry) else { return }
        lock.withLock { prints.append((entry.key, print)) }
    }

    private func featurePrint(for entry: Entry) async -> VNFeaturePrintObservation? {
        let file = folder.appending(path: entry.key.replacingOccurrences(of: ":", with: "_") + ".print")
        if let data = try? Data(contentsOf: file),
           let saved = try? NSKeyedUnarchiver.unarchivedObject(ofClass: VNFeaturePrintObservation.self, from: data) {
            return saved
        }
        guard let (data, response) = try? await URLSession.shared.data(from: entry.url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let image = UIImage(data: data)?.cgImage,
              let print = Self.featurePrint(of: image, orientation: .up, region: nil) else { return nil }
        if let archived = try? NSKeyedArchiver.archivedData(withRootObject: print, requiringSecureCoding: true) {
            try? archived.write(to: file, options: .atomic)
        }
        return print
    }

    static func featurePrint(of image: CGImage, orientation: CGImagePropertyOrientation, region: CGRect?) -> VNFeaturePrintObservation? {
        let request = VNGenerateImageFeaturePrintRequest()
        request.imageCropAndScaleOption = .centerCrop
        if let region { request.regionOfInterest = region }
        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation)
        try? handler.perform([request])
        return request.results?.first
    }

    static func featurePrint(of buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation, region: CGRect?) -> VNFeaturePrintObservation? {
        let request = VNGenerateImageFeaturePrintRequest()
        request.imageCropAndScaleOption = .centerCrop
        if let region { request.regionOfInterest = region }
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: orientation)
        try? handler.perform([request])
        return request.results?.first
    }

    /// The closest catalogue entry to `print`, when it stands out from the runner-up.
    func match(_ print: VNFeaturePrintObservation) -> Match? {
        let snapshot = lock.withLock { prints }
        var best: (String, Float) = ("", .greatestFiniteMagnitude)
        var second: Float = .greatestFiniteMagnitude
        for entry in snapshot {
            var distance: Float = 0
            guard (try? print.computeDistance(&distance, to: entry.print)) != nil else { continue }
            if distance < best.1 {
                second = best.1
                best = (entry.key, distance)
            } else if distance < second {
                second = distance
            }
        }
        guard !best.0.isEmpty, second.isFinite, second > 0 else { return nil }
        let gap = Double(1 - best.1 / second)
        return gap > 0.12 ? Match(key: best.0, confidence: min(1, gap * 3)) : nil
    }
}
