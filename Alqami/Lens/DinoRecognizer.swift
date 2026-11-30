import CoreML
import Foundation
import ImageIO
import Vision

/// The Museum Lens's main recogniser: DINOv2-small on the Neural Engine against Alqami 8's own recognition index
/// (`recognition-dinov2s.json`: 183 Al-Kafeel objects seen from 7 angles each, and manuscripts).
///
/// Everything matches Alqami 8 (src/recognize/embedder.ts and decide.ts) so the index can be shared:
/// - the middle 80% square of the frame, resized to 224 × 224, ImageNet-normalised (inside the Core ML model);
/// - the CLS token, unit length; views are int8 (value / 127), also unit length; score = dot product;
/// - a match needs the entry's own threshold, a 0.06 lead over the runner-up, and 3 frames in a row.
nonisolated final class DinoRecognizer: @unchecked Sendable {
    struct Entry {
        let key: String // LensKey form: "artifact:<id>"
        let threshold: Float
        let views: [[Float]]
    }

    static let margin: Float = 0.06

    private let model: VNCoreMLModel
    private let entries: [Entry]

    /// Nil when the model isn't in the app (it is built by CI, see scripts/convert_dinov2.py) or the index is missing.
    /// `keyFor` turns an index key ("alkafeel:2126", "artifact:ALQ-MS-003") into a Lens key, or nil to skip it.
    init?(keyFor: (String) -> String?) {
        guard let modelURL = Bundle.main.url(forResource: "DINOv2Small", withExtension: "mlmodelc"),
              let indexURL = Bundle.main.url(forResource: "recognition-dinov2s", withExtension: "json"),
              let data = try? Data(contentsOf: indexURL),
              let file = try? JSONDecoder().decode(IndexFile.self, from: data) else { return nil }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuAndNeuralEngine
        guard let mlModel = try? MLModel(contentsOf: modelURL, configuration: configuration),
              let visionModel = try? VNCoreMLModel(for: mlModel) else { return nil }
        model = visionModel
        entries = file.entries.compactMap { entry in
            guard let key = keyFor(entry.key) else { return nil }
            let views = entry.views.compactMap(Self.decodeView)
            return views.isEmpty ? nil : Entry(key: key, threshold: entry.threshold, views: views)
        }
        if entries.isEmpty { return nil }
    }

    var count: Int { entries.count }

    /// The Lens keys this index knows.
    var keys: Set<String> { Set(entries.map(\.key)) }

    /// The best entry for the middle of this camera frame, if it clears the entry's threshold and the margin.
    func match(_ buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) -> FeaturePrintIndex.Match? {
        guard let embedding = embed(buffer, orientation: orientation) else { return nil }
        var best: (Entry, Float)?
        var second: Float = -1
        for entry in entries {
            var score: Float = -1
            for view in entry.views { score = max(score, Self.dot(embedding, view)) }
            if let current = best, score <= current.1 {
                second = max(second, score)
            } else {
                if let current = best { second = max(second, current.1) }
                best = (entry, score)
            }
        }
        guard let best, best.1 >= best.0.threshold, best.1 - second >= Self.margin else { return nil }
        return FeaturePrintIndex.Match(key: best.0.key, confidence: Double(min(1, (best.1 - second) / 0.2)))
    }

    private func embed(_ buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) -> [Float]? {
        let request = VNCoreMLRequest(model: model)
        request.imageCropAndScaleOption = .centerCrop
        // The middle 80% of the shorter side, as Alqami 8's scanner does (normalised, in the upright picture).
        let width = Double(CVPixelBufferGetWidth(buffer)), height = Double(CVPixelBufferGetHeight(buffer))
        let upright = orientation == .right || orientation == .left ? (width: height, height: width) : (width: width, height: height)
        let side = min(upright.width, upright.height) * 0.8
        let w = side / upright.width, h = side / upright.height
        request.regionOfInterest = CGRect(x: (1 - w) / 2, y: (1 - h) / 2, width: w, height: h)
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: orientation)
        try? handler.perform([request])
        guard let array = (request.results?.first as? VNCoreMLFeatureValueObservation)?.featureValue.multiArrayValue else { return nil }
        var vector = [Float](repeating: 0, count: array.count)
        for index in 0..<array.count { vector[index] = array[index].floatValue }
        let norm = sqrt(vector.reduce(0) { $0 + $1 * $1 })
        guard norm > 0 else { return nil }
        return vector.map { $0 / norm }
    }

    private static func dot(_ a: [Float], _ b: [Float]) -> Float {
        var sum: Float = 0
        for index in 0..<min(a.count, b.count) { sum += a[index] * b[index] }
        return sum
    }

    /// An int8 view from the index: each byte / 127, then unit length.
    static func decodeView(_ base64: String) -> [Float]? {
        guard let data = Data(base64Encoded: base64) else { return nil }
        var vector = data.map { Float(Int8(bitPattern: $0)) / 127 }
        let norm = sqrt(vector.reduce(0) { $0 + $1 * $1 })
        guard norm > 0 else { return nil }
        for index in vector.indices { vector[index] /= norm }
        return vector
    }

    private struct IndexFile: Decodable {
        struct Entry: Decodable {
            let key: String
            let threshold: Float
            let views: [String]
        }
        let entries: [Entry]
    }
}
