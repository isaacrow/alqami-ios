import AppIntents
import Foundation

/// "Hey Siri, ask Alqami about the Lamassu": Siri answers from the museum's own record (no AI, nothing invented),
/// and the Shortcuts app gets Alqami's actions. Works without opening the app.
struct AskAlqamiIntent: AppIntent {
    nonisolated static let title: LocalizedStringResource = "Ask Alqami about an object"
    nonisolated static let description = IntentDescription("Finds an object or monument in Alqami's collection and reads its record.")

    @Parameter(title: "Object", requestValueDialog: "Which object?")
    var query: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer = await MainActor.run { AskAlqamiIntent.answer(for: query) }
        return .result(dialog: IntentDialog(stringLiteral: answer))
    }

    @MainActor
    static func answer(for query: String) -> String {
        let store = ArtifactStore()
        let arabic = query.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
        let language: AppLanguage = arabic ? .ar : .en
        guard let artifact = store.search(query, category: nil, favorites: nil).first else {
            return arabic ? "لم أجد «\(query)» في مجموعة علقمي." : "I couldn't find “\(query)” in Alqami's collection."
        }
        let description = artifact.description.text(language)
        var sentences: [String] = []
        description.enumerateSubstrings(in: description.startIndex..., options: .bySentences) { sentence, _, _, stop in
            if let sentence { sentences.append(sentence.trimmingCharacters(in: .whitespacesAndNewlines)) }
            if sentences.count == 2 { stop = true }
        }
        return "\(artifact.title.text(language)), \(artifact.period.text(language)). " + sentences.joined(separator: " ")
    }
}

/// Opens Alqami (the visitor then chooses from the Lens tab).
nonisolated struct OpenAlqamiIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Alqami"
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult { .result() }
}

nonisolated struct AlqamiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AskAlqamiIntent(),
                    phrases: ["Ask \(.applicationName) about an object", "Tell me about an object in \(.applicationName)"],
                    shortTitle: "Ask about an object", systemImageName: "building.columns")
        AppShortcut(intent: OpenObjectIntent(),
                    phrases: ["Open \(\.$object) in \(.applicationName)", "Show me \(\.$object) in \(.applicationName)"],
                    shortTitle: "Open an object", systemImageName: "cube")
        AppShortcut(intent: OpenAlqamiIntent(),
                    phrases: ["Open \(.applicationName)", "Start my \(.applicationName) visit"],
                    shortTitle: "Open Alqami", systemImageName: "viewfinder")
    }
}
