import CoreImage
import CoreML
import Foundation
import ImageIO

/// The Museum Lens's main recogniser: DINOv2-small on the Neural Engine against Alqami 8's own recognition index
/// (`recognition-dinov2s.json`: 183 Al-Kafeel objects seen from 7 angles each, and manuscripts).
///
/// It follows Alqami 8's newer recogniser (src/recognize/embedder.ts and recognizer.ts) step by step:
/// - the middle 80% square of the frame, resized to 224 × 224, ImageNet-normalised (inside the Core ML model);
/// - one forward pass gives the CLS token and the 16 × 16 patch tokens ("forked" at no extra cost, the way Tesla's
///   vision encoder feeds several heads): a foreground map, a mask of patches blown out by vitrine glass glare, a
///   glare-free feature (82% CLS + 18% foreground patches) and the object's box in the frame;
/// - both the CLS and the glare-free feature are ranked against the index and merged;
/// - a match needs the entry's own threshold and a 0.06 lead over the runner-up (and 3 frames in a row, FrameGate).
nonisolated final class DinoRecognizer: @unchecked Sendable {
    struct Entry {
        let key: String // LensKey form: "artifact:<id>"
        let threshold: Float
        let views: [[Float]]
    }

    /// What one frame shows.
    struct Reading {
        let cls: [Float]
        let glareFree: [Float]
        let hasGlare: Bool
        /// The object's box in the upright frame, 0…1 from the top-left.
        let box: CGRect
    }

    static let margin: Float = 0.06
    static let size = 224
    static let grid = 16
    static let crop: CGFloat = 0.8

    private let model: MLModel
    private let constraint: MLImageConstraint
    private let entries: [Entry]
    private let context = CIContext(options: [.cacheIntermediates: false])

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
              let input = mlModel.modelDescription.inputDescriptionsByName["image"]?.imageConstraint else { return nil }
        model = mlModel
        constraint = input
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

    /// The best entry for this camera frame, if it clears the entry's threshold and the margin, with the object's box.
    /// `region`: the part of the upright picture to look at (0…1 from the top-left); the middle by default.
    func match(_ buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation,
               region: CGRect = CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8)) -> FeaturePrintIndex.Match? {
        guard let reading = read(buffer, orientation: orientation, region: region) else { return nil }
        // Rank with the CLS, and with the glare-free feature when glass glare is in view; keep each entry's best.
        var best: [String: (entry: Entry, score: Float)] = [:]
        for feature in reading.hasGlare ? [reading.cls, reading.glareFree] : [reading.cls] {
            for entry in entries {
                var score: Float = -1
                for view in entry.views { score = max(score, Self.dot(feature, view)) }
                if score > (best[entry.key]?.score ?? -2) { best[entry.key] = (entry, score) }
            }
        }
        let ranked = best.values.sorted { $0.score > $1.score }
        guard let first = ranked.first else { return nil }
        let second = ranked.dropFirst().first?.score ?? -1
        guard first.score >= first.entry.threshold, first.score - second >= Self.margin else { return nil }
        return FeaturePrintIndex.Match(key: first.entry.key, confidence: Double(min(1, (first.score - second) / 0.2)), box: reading.box)
    }

    // MARK: One frame

    private func read(_ buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation, region: CGRect) -> Reading? {
        // A square on the region of the upright picture, as 224 × 224 RGBA with rows from the top.
        let upright = CIImage(cvPixelBuffer: buffer).oriented(orientation)
        let extent = upright.extent
        let side = min(region.width * extent.width, region.height * extent.height)
        // Core Image counts y from the bottom.
        let centerX = extent.minX + region.midX * extent.width
        let centerY = extent.minY + (1 - region.midY) * extent.height
        let square = CGRect(x: centerX - side / 2, y: centerY - side / 2, width: side, height: side)
        let scale = CGFloat(Self.size) / side
        let prepared = upright.cropped(to: square)
            .transformed(by: CGAffineTransform(translationX: -square.minX, y: -square.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let image = context.createCGImage(prepared, from: CGRect(x: 0, y: 0, width: Self.size, height: Self.size)),
              let pixels = image.dataProvider?.data as Data?,
              let value = try? MLFeatureValue(cgImage: image, constraint: constraint, options: nil),
              let provider = try? MLDictionaryFeatureProvider(dictionary: ["image": value]),
              let output = try? model.prediction(from: provider),
              let tokens = output.featureValue(for: "tokens")?.multiArrayValue else { return nil }

        let glare = Self.glareMask(pixels, bytesPerRow: image.bytesPerRow, bytesPerPixel: image.bitsPerPixel / 8)
        guard let reading = Self.fork(tokens, glare: glare) else { return nil }
        // The object's box, from the square back to the whole upright picture.
        let top = extent.maxY - square.maxY
        let box = CGRect(x: (square.minX - extent.minX + reading.box.minX * side) / extent.width,
                         y: (top + reading.box.minY * side) / extent.height,
                         width: reading.box.width * side / extent.width,
                         height: reading.box.height * side / extent.height)
        return Reading(cls: reading.cls, glareFree: reading.glareFree, hasGlare: reading.hasGlare, box: box)
    }

    /// Patches where more than 30% of the 14 × 14 pixels are blown out (r, g, b > 245): vitrine glass glare.
    static func glareMask(_ pixels: Data, bytesPerRow: Int, bytesPerPixel: Int) -> [Bool] {
        var clipped = [Int](repeating: 0, count: grid * grid)
        pixels.withUnsafeBytes { raw in
            for y in 0..<size {
                for x in 0..<size {
                    let i = y * bytesPerRow + x * bytesPerPixel
                    guard i + 2 < raw.count else { continue }
                    if raw[i] > 245, raw[i + 1] > 245, raw[i + 2] > 245 {
                        clipped[min(grid - 1, y / 14) * grid + min(grid - 1, x / 14)] += 1
                    }
                }
            }
        }
        return clipped.map { $0 > 58 }
    }

    /// Alqami 8's forkSpatialTokens: foreground saliency from the patch tokens, the glare-free feature and the box.
    static func fork(_ tokens: MLMultiArray, glare: [Bool]) -> Reading? {
        let dim = 384, patches = grid * grid
        guard tokens.count >= (patches + 1) * dim else { return nil }
        var all = [Float](repeating: 0, count: (patches + 1) * dim)
        for i in 0..<all.count { all[i] = tokens[i].floatValue }
        func token(_ index: Int) -> ArraySlice<Float> { all[(index * dim)..<((index + 1) * dim)] }

        let cls = normalized(Array(token(0)))
        guard !cls.isEmpty else { return nil }

        // The background: the mean of the outer ring of patches (not glare), so the object stands out.
        var background = [Float](repeating: 0, count: dim)
        var ring = 0
        for p in 0..<patches where !glare[p] {
            let gy = p / grid, gx = p % grid
            guard gx == 0 || gx == grid - 1 || gy == 0 || gy == grid - 1 else { continue }
            for (k, v) in token(p + 1).enumerated() { background[k] += v }
            ring += 1
        }
        if ring > 0 { background = normalized(background) }

        var salience = [Float](repeating: 0, count: patches)
        for p in 0..<patches {
            let t = token(p + 1)
            var norm: Float = 0, dotCls: Float = 0, dotBg: Float = 0
            for (k, v) in t.enumerated() {
                norm += v * v
                dotCls += v * cls[k]
                dotBg += v * (ring > 0 ? background[k] : 0)
            }
            norm = sqrt(norm)
            let simCls = norm > 0 ? dotCls / norm : 0
            let simBg = ring > 0 && norm > 0 ? dotBg / norm : 0
            let gy = p / grid, gx = p % grid
            let dx = (Float(gx) + 0.5) / Float(grid) - 0.5, dy = (Float(gy) + 0.5) / Float(grid) - 0.5
            let centerPrior = exp(-(dx * dx + dy * dy) * 2.2)
            var value = (simCls * 0.65 + (1 - simBg) * 0.35) * centerPrior
            if glare[p] { value *= 0.15 }
            salience[p] = value
        }
        let low = salience.min() ?? 0, span = max(1e-5, (salience.max() ?? 1) - low)

        var pool = [Float](repeating: 0, count: dim)
        var weightSum: Float = 0, mass: Float = 0
        var sumX: Float = 0, sumY: Float = 0, sumX2: Float = 0, sumY2: Float = 0
        for p in 0..<patches {
            let value = (salience[p] - low) / span
            guard value >= 0.42, !glare[p] else { continue }
            let w = value * value
            let nx = (Float(p % grid) + 0.5) / Float(grid), ny = (Float(p / grid) + 0.5) / Float(grid)
            sumX += nx * w; sumY += ny * w; sumX2 += nx * nx * w; sumY2 += ny * ny * w
            mass += w
            for (k, v) in token(p + 1).enumerated() { pool[k] += v * w }
            weightSum += w
        }

        var glareFree = cls
        if weightSum > 0 {
            let foreground = normalized(pool.map { $0 / weightSum })
            glareFree = normalized(zip(cls, foreground).map { $0 * 0.82 + $1 * 0.18 })
        }

        // The box from the salient patches' spread, mapped from the crop back to the whole frame.
        var box = CGRect(x: 0.5 - 0.24, y: 0.46 - 0.21, width: 0.48, height: 0.42)
        if mass > 0.1 {
            let mx = sumX / mass, my = sumY / mass
            let sx = sqrt(max(0.004, sumX2 / mass - mx * mx)), sy = sqrt(max(0.004, sumY2 / mass - my * my))
            let c = Float(crop)
            let cx = min(0.78, max(0.22, 0.5 + (mx - 0.5) * c)), cy = min(0.72, max(0.24, 0.48 + (my - 0.5) * c))
            let w = min(0.76, max(0.28, sx * 3.4 * c)), h = min(0.64, max(0.26, sy * 3.4 * c))
            box = CGRect(x: CGFloat(cx - w / 2), y: CGFloat(cy - h / 2), width: CGFloat(w), height: CGFloat(h))
        }
        return Reading(cls: cls, glareFree: glareFree, hasGlare: glare.contains(true), box: box)
    }

    private static func normalized(_ vector: [Float]) -> [Float] {
        let norm = sqrt(vector.reduce(0) { $0 + $1 * $1 })
        return norm > 0 ? vector.map { $0 / norm } : []
    }

    private static func dot(_ a: [Float], _ b: [Float]) -> Float {
        var sum: Float = 0
        for index in 0..<min(a.count, b.count) { sum += a[index] * b[index] }
        return sum
    }

    /// An int8 view from the index: each byte / 127, then unit length.
    static func decodeView(_ base64: String) -> [Float]? {
        guard let data = Data(base64Encoded: base64) else { return nil }
        let vector = normalized(data.map { Float(Int8(bitPattern: $0)) / 127 })
        return vector.isEmpty ? nil : vector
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
