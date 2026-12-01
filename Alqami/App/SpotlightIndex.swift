import CoreSpotlight
import UniformTypeIdentifiers

/// Every artifact and monument in the iPhone's own search (Spotlight), in Arabic and English: typing "سيف" or
/// "Hatra" in iPhone Search opens the record in Alqami. Identifiers are Lens keys, handled by RootView.
enum SpotlightIndex {
    static func update(artifacts: [Artifact], monuments: [Monument]) {
        var items: [CSSearchableItem] = []
        for artifact in artifacts {
            let attributes = CSSearchableItemAttributeSet(contentType: .content)
            attributes.title = "\(artifact.title.ar) · \(artifact.title.en)"
            attributes.contentDescription = "\(artifact.period.ar) — \(artifact.description.ar.prefix(200))"
            attributes.keywords = [artifact.itemCode, artifact.categoryLabel.ar, artifact.categoryLabel.en, "علقمي", "Alqami"]
            items.append(CSSearchableItem(uniqueIdentifier: LensKey.artifact(artifact.id), domainIdentifier: "artifacts", attributeSet: attributes))
        }
        for monument in monuments {
            let attributes = CSSearchableItemAttributeSet(contentType: .content)
            attributes.title = "\(monument.name(.ar)) · \(monument.name(.en))"
            attributes.contentDescription = monument.summary(.ar) ?? monument.summary(.en)
            attributes.keywords = ["العراق", "Iraq", "معلم", "monument", "علقمي", "Alqami"]
            items.append(CSSearchableItem(uniqueIdentifier: LensKey.monument(monument.id), domainIdentifier: "monuments", attributeSet: attributes))
        }
        CSSearchableIndex.default().indexSearchableItems(items) { _ in }
    }
}
