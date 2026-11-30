import Foundation
import Vision

/// What a QR label points at, using the same rules as Alqami 8 (src/scan/resolveCode.ts):
/// - Al-Kafeel Museum links, https://museum.alkafeel.net/subjects/<number>
/// - ALQAMI labels, "ALQAMI:<id>"
/// - links with ?artifact=<id> (e.g. alqami.net or the Alqami 8 site)
/// - a bare object id, "ALQ-…" or "KFL-…"
/// - alqami.net/artifact/<slug>
enum CodeResolver {
    /// The Lens key ("artifact:<id>", "monument:<QID>") for a QR label, an Alqami AR-site link or an alqami:// link.
    static func key(for text: String, artifacts: ArtifactStore, monuments: MonumentStore) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: text) {
            // alqami://artifact/<id>, alqami://monument/<QID>
            if url.scheme?.lowercased() == "alqami", let kind = url.host(), let id = url.pathComponents.dropFirst().first {
                return "\(kind):\(id)"
            }
            // The no-app AR site: …/ar/<id>/
            if let id = url.path().firstMatch(of: /\/ar\/([^\/]+)/).map({ String($0.output.1) }) {
                if monuments.monuments.contains(where: { $0.id == id }) { return LensKey.monument(id) }
                if let artifact = artifacts.artifacts.first(where: { ModelNaming.usdzName(for: $0.id) == "\(id).usdz" }) {
                    return LensKey.artifact(artifact.id)
                }
            }
        }
        return artifact(for: text, in: artifacts).map { LensKey.artifact($0.id) }
    }

    static func artifact(for text: String, in store: ArtifactStore) -> Artifact? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: text), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" {
            let host = url.host()?.lowercased() ?? ""
            if host.hasSuffix("museum.alkafeel.net"), let number = url.path().firstMatch(of: /\/subjects\/(\d+)/)?.output.1 {
                return store.artifacts.first { $0.uri?.hasSuffix("/subjects/\(number)") == true }
            }
            if let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "artifact" })?.value {
                return find(id, in: store)
            }
            if let slug = url.path().firstMatch(of: /\/artifact\/([^\/]+)/)?.output.1 {
                return store.artifacts.first { $0.slug == String(slug) } ?? find(String(slug), in: store)
            }
            return store.artifacts.first { $0.uri == text }
        }
        if text.uppercased().hasPrefix("ALQAMI:") {
            return find(String(text.dropFirst(7)).trimmingCharacters(in: .whitespaces), in: store)
        }
        if text.wholeMatch(of: /(?i)(ALQ|KFL|ANE)-[A-Z0-9-]+/) != nil {
            return find(text, in: store)
        }
        return nil
    }

    private static func find(_ id: String, in store: ArtifactStore) -> Artifact? {
        store.artifacts.first { $0.id.caseInsensitiveCompare(id) == .orderedSame || $0.slug == id }
    }
}

/// A QR code in a camera frame: its text, and its centre in normalised image coordinates (top-left origin, in the
/// sensor's landscape picture, as ARFrame.displayTransform expects).
nonisolated struct CodeSighting: Sendable, Equatable {
    let text: String
    let center: CGPoint
}

/// Reads QR codes from camera frames. Call from the AR session's delegate queue only.
nonisolated final class CodeReader: @unchecked Sendable {
    private let request: VNDetectBarcodesRequest = {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr, .ean13]
        return request
    }()

    func read(_ buffer: CVPixelBuffer) -> CodeSighting? {
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up)
        guard (try? handler.perform([request])) != nil,
              let code = request.results?.first, let text = code.payloadStringValue else { return nil }
        // Vision's origin is bottom-left; the image's is top-left.
        return CodeSighting(text: text, center: CGPoint(x: code.boundingBox.midX, y: 1 - code.boundingBox.midY))
    }
}
