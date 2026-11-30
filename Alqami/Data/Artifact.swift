import Foundation

/// Text in both languages, as Alqami 8 stores it. Falls back to the other language when one is empty.
nonisolated struct LocalizedText: Codable, Hashable, Sendable {
    let ar: String
    let en: String

    func text(_ language: AppLanguage) -> String {
        switch language {
        case .ar: ar.isEmpty ? en : ar
        case .en: en.isEmpty ? ar : en
        }
    }
}

nonisolated struct ArtifactFact: Codable, Hashable, Sendable {
    let label: LocalizedText
    let value: String
}

/// A labelled point on a manuscript page (0...1 from the page's left and top).
nonisolated struct PagePin: Codable, Hashable, Sendable {
    let x: Double
    let y: Double
    let title: LocalizedText
    let text: LocalizedText?
}

/// One object in the collection. `Resources/Data/artifacts.json` is exported from Alqami 8's
/// `src/data/alqamiArtifacts.ts` (Al-Kafeel Museum records, Ancient Near East masterpieces, manuscripts, Islamic art).
nonisolated struct Artifact: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let slug: String
    let title: LocalizedText
    let subtitle: LocalizedText?
    let category: String
    let categoryLabel: LocalizedText
    let period: LocalizedText
    let creator: LocalizedText
    let institution: LocalizedText
    let itemCode: String
    let uri: String?
    let image: String?
    let glb: String?
    let scale: Double
    let flat: Bool
    let description: LocalizedText
    /// The museum's own wording, e.g. "الارتفاع 53 سم (20 7/8 إنش)".
    let dimensions: String?
    let material: LocalizedText?
    let facts: [ArtifactFact]
    /// "ai-from-photo" when the 3D model is an AI reconstruction from one photo, not a scan.
    let modelKind: String?
    let pageImage: String?
    let pagePins: [PagePin]

    var imageURL: URL? { image.flatMap { URL(string: $0, encodingInvalidCharacters: true) } }
    var pageImageURL: URL? { pageImage.flatMap { URL(string: $0, encodingInvalidCharacters: true) } ?? imageURL }
    var canonicalURL: URL? { uri.flatMap { URL(string: $0, encodingInvalidCharacters: true) } }

    /// The file name its USDZ model is published under (see scripts/convert_models.py).
    var modelFileName: String { ModelNaming.usdzName(for: id) }

    /// The object's largest real dimension in metres, read from the museum's record.
    var realSizeMeters: Double? { RealSize.largestMeters(in: dimensions) }

    var isAIReconstruction: Bool { modelKind == "ai-from-photo" }
}

nonisolated enum ModelNaming {
    /// "KFL-SWD-2126" → "KFL-SWD-2126.usdz"; anything outside letters, digits, dot, dash and underscore becomes "_".
    static func usdzName(for id: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")
        return String(id.map { allowed.contains($0) ? $0 : "_" }) + ".usdz"
    }
}

/// Reads sizes from museum records written in Arabic or English: "الارتفاع 53 سم", "5.5 × 6 × 4.15 سم", "L 38.5 cm",
/// "٢٫٥ م". Inch conversions in brackets are ignored.
nonisolated enum RealSize {
    static func largestMeters(in text: String?) -> Double? {
        guard var text, !text.isEmpty else { return nil }
        text = normalizeDigits(text)
        // Drop "(20 7/8 إنش)" and similar.
        text = text.replacing(/\([^)]*\)/, with: "")

        let numbers = text.matches(of: /\d+(?:[.,]\d+)?/).compactMap { match in
            Double(match.output.replacingOccurrences(of: ",", with: "."))
        }
        guard let largest = numbers.max(), largest > 0 else { return nil }

        let lower = text.lowercased()
        let factor: Double
        if lower.contains("مم") || lower.contains("mm") {
            factor = 0.001
        } else if lower.contains("سم") || lower.contains("cm") {
            factor = 0.01
        } else if lower.contains(" م") || lower.hasSuffix("م") || lower.contains(" m") || lower.hasSuffix("m") {
            factor = 1
        } else {
            factor = 0.01 // Museum records without a unit are almost always centimetres.
        }
        let meters = largest * factor
        return (0.003...120).contains(meters) ? meters : nil
    }

    /// Arabic-Indic and Persian digits to ASCII, and the Arabic decimal separator to ".".
    static func normalizeDigits(_ text: String) -> String {
        var out = ""
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x0660...0x0669: out.append(Character(UnicodeScalar(scalar.value - 0x0660 + 48)!))
            case 0x06F0...0x06F9: out.append(Character(UnicodeScalar(scalar.value - 0x06F0 + 48)!))
            case 0x066B: out.append(".")
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out
    }
}
