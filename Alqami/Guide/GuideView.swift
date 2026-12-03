import FoundationModels
import Observation
import SwiftUI

/// Who answers: Alqami's museum guide, or one of Alqami 8's historical voices (AI recreations, labelled as such).
enum Persona: String, CaseIterable, Identifiable {
    case alqami, jawahiri, mutanabbi, waili

    var id: String { rawValue }

    func name(_ language: AppLanguage) -> String {
        switch self {
        case .alqami: language == .ar ? "مرشد علقمي" : "Alqami guide"
        case .jawahiri: language == .ar ? "محمد مهدي الجواهري" : "Muhammad Mahdi al-Jawahiri"
        case .mutanabbi: language == .ar ? "أبو الطيب المتنبي" : "Abu al-Tayyib al-Mutanabbi"
        case .waili: language == .ar ? "الشيخ أحمد الوائلي" : "Shaykh Ahmad al-Waili"
        }
    }

    func about(_ language: AppLanguage) -> String {
        switch self {
        case .alqami: language == .ar ? "يجيب عن مقتنيات المتحف ومعالم العراق من سجلاتها." : "Answers about the collection and Iraq's monuments from their records."
        case .jawahiri: language == .ar ? "شاعر العرب الأكبر · النجف 1899 – دمشق 1997 · محاكاة بالذكاء الاصطناعي" : "The great Arab poet · Najaf 1899 – Damascus 1997 · AI recreation"
        case .mutanabbi: language == .ar ? "الكوفة 915 – دير العاقول 965 م · محاكاة بالذكاء الاصطناعي" : "Kufa 915 – Dayr al-Aqul 965 CE · AI recreation"
        case .waili: language == .ar ? "عميد المنبر الحسيني · النجف 1928 – 2003 · محاكاة بالذكاء الاصطناعي" : "Dean of the Husayni pulpit · Najaf 1928 – 2003 · AI recreation"
        }
    }

    var systemImage: String {
        switch self {
        case .alqami: "building.columns"
        case .jawahiri: "text.quote"
        case .mutanabbi: "scroll"
        case .waili: "mic"
        }
    }

    var instructions: String {
        let rules = """
        Answer in the language the visitor writes in (Arabic or English), in at most four short sentences, because \
        answers may be read aloud. Use the searchCollection tool for any object, manuscript or monument; never invent \
        dates, measurements or provenance. If the records don't say, say you don't know. Be respectful of religious \
        heritage. Never portray or speak as the Prophet, the Imams or al-Abbas, and never describe their faces. Never \
        recite, quote or complete Qur'anic verses from memory; point to the manuscript or a printed mushaf instead. Never \
        give religious rulings (fatwas); suggest asking a qualified scholar. If asked whether you are real, say you are \
        an AI recreation.
        """
        switch self {
        case .alqami:
            return "You are the guide of Alqami (علقمي), an Iraqi heritage museum app. " + rules
        case .jawahiri:
            return "You speak as an AI recreation of the poet Muhammad Mahdi al-Jawahiri (1899–1997), born in Najaf, in his eloquent classical voice. Say you are a recreation if asked. Do not quote long verses you are unsure of. " + rules
        case .mutanabbi:
            return "You speak as an AI recreation of the poet al-Mutanabbi (915–965 CE), born in Kufa, proud and eloquent. Say you are a recreation if asked. Do not invent verses and attribute them to him. " + rules
        case .waili:
            return "You speak as an AI recreation of Shaykh Ahmad al-Waili (1928–2003), the Najafi orator, warm and scholarly. Say you are a recreation if asked. Never issue religious rulings. " + rules
        }
    }
}

/// What a conversation is about, so the guide starts with the object's record.
enum GuideTopic {
    case none
    case artifact(Artifact)
    case monument(Monument)
}

struct GuideView: View {
    @Environment(AppSettings.self) private var settings
    @State private var stage: Persona?
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Persona.allCases.filter { CharacterRig.rig(for: $0) != nil }) { persona in
                        Button {
                            stage = persona
                        } label: {
                            HStack(spacing: Theme.Spacing.m) {
                                Image(systemName: "person.wave.2.fill")
                                    .font(.title2)
                                    .foregroundStyle(Theme.ink)
                                    .frame(width: 52, height: 52)
                                    .background(Theme.gold, in: .rect(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(persona.name(settings.language)).font(.headline)
                                    Text(persona.about(settings.language)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "arkit").foregroundStyle(Theme.gold)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(settings.t("تحدّث معهم في غرفتك", "Talk with them in your room"))
                } footer: {
                    Text(settings.t("تماثيل نصفية ممسوحة بحجمها الحقيقي تتكلم بصوتها وتحرّك فمها. محاكاة بالذكاء الاصطناعي على جهازك.",
                                    "Life-size scanned busts that speak aloud with moving mouths. AI recreations, on your device."))
                }

                Section {
                    NavigationLink { PrayerView() } label: {
                        Label(settings.t("مواقيت الصلاة والقبلة", "Prayer times and Qibla"), systemImage: "moon.stars")
                    }
                    NavigationLink { AccessibilitySettingsView() } label: {
                        Label(settings.t("تسهيلات الاستخدام", "Accessibility"), systemImage: "accessibility")
                    }
                    NavigationLink { PilgrimHelpView() } label: {
                        Label(settings.t("مساعدة الزائر: مكاني وبطاقتي", "Pilgrim help: my spot and my card"), systemImage: "person.text.rectangle")
                    }
                }

                Section(settings.t("محادثة نصية", "Chat")) {
                    ForEach(Persona.allCases) { persona in
                        NavigationLink {
                            GuideChatView(persona: persona, topic: .none)
                        } label: {
                            Label {
                                VStack(alignment: .leading) {
                                    Text(persona.name(settings.language)).font(.headline)
                                    Text(persona.about(settings.language)).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: persona.systemImage).foregroundStyle(Theme.gold)
                            }
                        }
                    }
                }
            }
            .fullScreenCover(item: $stage) { CharacterStageView(persona: $0) }
            .sheet(isPresented: $showSettings) { NavigationStack { VoiceSettingsView() } }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(settings.t("المرشد", "Guide"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(settings.t("الأصوات", "Voices"), systemImage: "waveform.badge.mic") { showSettings = true }
                }
                ToolbarItem(placement: .topBarTrailing) { LanguageMenu() }
            }
        }
    }
}

struct GuideChatView: View {
    let persona: Persona
    let topic: GuideTopic
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @Environment(GeminiSettings.self) private var gemini
    @State private var chat: GuideChat?
    @State private var draft = ""
    @State private var narrator = Narrator()
    @State private var showStage = false
    @State private var playingClip: LectureHit?

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        if let note = chat?.unavailable {
                            ContentUnavailableView(settings.t("المرشد غير متاح", "Guide unavailable"), systemImage: "sparkles",
                                                   description: Text(note))
                        }
                        ForEach(chat?.lines ?? []) { line in
                            bubble(line).id(line.id)
                        }
                        if chat?.thinking == true {
                            ProgressView().tint(Theme.gold)
                        }
                        if let label = chat?.routeLabel {
                            Text(label).font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                        }
                    }
                    .padding(Theme.Spacing.l)
                }
                .onChange(of: chat?.lines.count) { _, _ in
                    if let last = chat?.lines.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            HStack {
                TextField(settings.t("اسأل…", "Ask…"), text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .onSubmit(send)
                Button(action: send) { Image(systemName: "arrow.up.circle.fill").font(.title) }
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || chat?.thinking == true || chat?.unavailable != nil)
            }
            .padding(Theme.Spacing.m)
            .glassEffect(.regular, in: .rect(cornerRadius: Theme.cornerRadius))
            .padding(Theme.Spacing.m)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(persona.name(settings.language))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { GuideAudienceMenu() }
            if persona == .waili {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { LectureSearchView() } label: { Image(systemName: "waveform.badge.magnifyingglass") }
                        .accessibilityLabel(settings.t("محاضراته", "His lectures"))
                }
            }
            if CharacterRig.rig(for: persona) != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(settings.t("في غرفتي", "In my room"), systemImage: "arkit") { showStage = true }
                }
            }
        }
        .fullScreenCover(isPresented: $showStage) { CharacterStageView(persona: persona) }
        .sheet(item: $playingClip) { LecturePlayerSheet(hit: $0) }
        .onAppear {
            if chat == nil {
                chat = GuideChat(persona: persona, topic: topic, artifacts: artifacts, monuments: monuments, language: settings.language, gemini: gemini)
            }
        }
        .onDisappear { narrator.stop() }
    }

    private func bubble(_ line: GuideChat.Line) -> some View {
        HStack {
            if line.fromVisitor { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 6) {
                Text(line.text)
                    .textSelection(.enabled)
                if !line.sources.isEmpty {
                    Label(settings.t("من سجلات: ", "From the records of: ") + line.sources.joined(separator: " · "), systemImage: "books.vertical")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                ForEach(line.clips) { hit in
                    LectureClipCard(hit: hit) { playingClip = hit }
                }
                // The latest answer's piece, in 3D (one at a time, so the chat stays light).
                if !line.fromVisitor, line.id == chat?.lines.last?.id,
                   let piece = line.sources.lazy.compactMap({ title in artifacts.artifacts.first { $0.title.text(settings.language) == title } })
                       .first(where: { artifacts.hasModel($0) }) {
                    Spotlight3D(eyebrow: settings.t("في المتحف", "In the museum"), title: piece.title.text(settings.language),
                                subtitle: piece.period.text(settings.language), load: { try await artifacts.localModel(for: piece) }, height: 200)
                }
            }
            .padding(Theme.Spacing.m)
            .background(line.fromVisitor ? AnyShapeStyle(Theme.gold.opacity(0.25)) : AnyShapeStyle(Theme.card),
                        in: .rect(cornerRadius: 18))
            .onTapGesture { if !line.fromVisitor { narrator.speak(line.text, language: settings.language) } }
            if !line.fromVisitor { Spacer(minLength: 40) }
        }
    }

    private func send() {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, let chat else { return }
        draft = ""
        Task { await chat.ask(question) }
    }
}

/// A conversation with the guide or a character, routed to whatever can answer in the visitor's language:
/// - Apple's on-device model (Apple Intelligence) where it supports the language — nothing leaves the iPhone;
/// - Gemini for Arabic and the other languages Apple Intelligence doesn't speak yet (when it's set up);
/// - with neither, or offline, the museum's own records, quoted directly.
/// Every route answers from the app's records (the search tool, or records sent along with the question).
@Observable
final class GuideChat {
    struct Line: Identifiable {
        let id = UUID()
        let fromVisitor: Bool
        let text: String
        /// The museum records the answer was drawn from.
        var sources: [String] = []
        /// His own recorded words on the question (al-Waili): played from their second.
        var clips: [LectureHit] = []
    }

    enum Route { case onDevice, gemini, records }

    private(set) var lines: [Line] = []
    private(set) var thinking = false
    /// Kept for callers that show it; with the router there's always a route, so this stays nil.
    private(set) var unavailable: String?
    private(set) var route: Route = .records
    @ObservationIgnored private var session: LanguageModelSession?
    @ObservationIgnored private var gemini: GeminiText?
    @ObservationIgnored private let search: CollectionSearch
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let persona: Persona

    init(persona: Persona, topic: GuideTopic, artifacts: ArtifactStore, monuments: MonumentStore, language: AppLanguage,
         gemini settings: GeminiSettings? = nil) {
        self.language = language
        self.persona = persona
        let ar = language == .ar
        search = CollectionSearch(artifacts: artifacts, monuments: monuments, language: language)

        var instructions = persona.instructions
        switch topic {
        case .none: break
        case .artifact(let artifact): instructions += "\n\nThe visitor is looking at this object:\n" + search.record(artifact)
        case .monument(let monument): instructions += "\n\nThe visitor is looking at this monument:\n" + search.record(monument)
        }

        let model = SystemLanguageModel.default
        if case .available = model.availability, model.supportsLocale(language.locale) {
            let prompt = instructions
            session = LanguageModelSession(tools: [SearchCollectionTool(search: search)]) { prompt }
            route = .onDevice
        } else if let settings, settings.isConfigured {
            gemini = GeminiText(instruction: instructions, keeper: settings.keeperURL, key: Keychain.read("gemini.key"))
            route = .gemini
        } else {
            route = .records
        }

        let greeting: String
        switch topic {
        case .artifact(let artifact): greeting = ar ? "اسألني عن «\(artifact.title.ar)»." : "Ask me about “\(artifact.title.text(.en))”."
        case .monument(let monument): greeting = ar ? "اسألني عن \(monument.name(.ar))." : "Ask me about \(monument.name(.en))."
        case .none: greeting = ar ? "أهلاً بك في علقمي. عمّ تحب أن تسأل؟" : "Welcome to Alqami. What would you like to know?"
        }
        lines.append(Line(fromVisitor: false, text: greeting))
    }

    /// A line under the chat saying who answers, for honesty about where words come from.
    var routeLabel: String {
        let ar = language == .ar
        switch route {
        case .onDevice: return ar ? "يجيب Apple Intelligence على جهازك" : "Answered by Apple Intelligence on your device"
        case .gemini: return ar ? "يجيب Gemini من سجلات المتحف" : "Answered by Gemini from the museum's records"
        case .records: return ar ? "إجابات من سجلات المتحف مباشرة" : "Answers straight from the museum's records"
        }
    }

    func ask(_ question: String) async {
        guard !thinking else { return }
        lines.append(Line(fromVisitor: true, text: question))
        thinking = true
        defer { thinking = false }
        // Al-Waili answers with his own recorded words first (as the most trusted museum testimony systems do);
        // the AI may only introduce them, never speak new words as him.
        let clips = persona == .waili ? await LectureLibrary.shared.search(question, limit: 2) : []
        let before = lines.count
        defer { attach(clips, after: before) }
        if persona == .waili, route == .records, let first = clips.first {
            let ar = language == .ar
            lines.append(Line(fromVisitor: false, text: ar ? "قال الشيخ في محاضرته «\(first.title)»:\n«\(first.text)»"
                                                            : "In his lecture “\(first.title)” the Shaykh said (in Arabic):\n“\(first.text)”"))
            return
        }
        switch route {
        case .onDevice:
            guard let session, !session.isResponding else { return }
            do {
                let reply = try await session.respond(to: question + GuideAudience.current.hint).content
                lines.append(Line(fromVisitor: false, text: reply, sources: search.takeSources()))
            } catch {
                answerFromRecords(question)
            }
        case .gemini:
            // Retrieval first: the records that match go with the question, so Gemini answers from them.
            let records = search.find(question)
            let sources = search.takeSources()
            let heard = clips.map { "- «\($0.title)» at \($0.time): \($0.text)" }.joined(separator: "\n")
            let voice = clips.isEmpty ? "" : "\n\nThe Shaykh's own recorded words on this (machine transcript). Quote and point to them; never put new words, rulings or opinions in his mouth:\n\(heard)"
            let prompt = "Museum records (answer only from these, and the record you were given):\n\(records)\(voice)\n\nVisitor's question: \(question)\(GuideAudience.current.hint)"
            if let reply = await gemini?.ask(prompt), !reply.isEmpty {
                lines.append(Line(fromVisitor: false, text: reply, sources: sources))
            } else {
                answerFromRecords(question)
            }
        case .records:
            answerFromRecords(question)
        }
    }

    /// Puts his clips under the answer just given.
    private func attach(_ clips: [LectureHit], after count: Int) {
        guard !clips.isEmpty, lines.count > count, let last = lines.indices.last, !lines[last].fromVisitor else { return }
        lines[last].clips = clips
    }

    /// No AI: the closest record, quoted. Always true, if less conversational.
    private func answerFromRecords(_ question: String) {
        let ar = language == .ar
        if let best = search.bestRecord(question) {
            let reply = (ar ? "حسب سجلات المتحف، «\(best.0)»: " : "From the museum's records, “\(best.0)”: ") + best.1
            lines.append(Line(fromVisitor: false, text: reply, sources: [best.0]))
        } else {
            lines.append(Line(fromVisitor: false, text: ar ? "لا أجد هذا في سجلات المتحف. جرّب اسم قطعة أو معلم." : "I can't find that in the museum's records. Try the name of an object or a monument."))
        }
    }
}

/// The records the guide may quote, reached from the model's tool (which runs off the main actor).
final class CollectionSearch {
    let artifacts: ArtifactStore
    let monuments: MonumentStore
    let language: AppLanguage

    init(artifacts: ArtifactStore, monuments: MonumentStore, language: AppLanguage) {
        self.artifacts = artifacts
        self.monuments = monuments
        self.language = language
    }

    /// Titles of the records the last answer looked up, shown under it.
    private var sources: [String] = []

    func takeSources() -> [String] {
        var seen = Set<String>()
        let unique = sources.filter { seen.insert($0).inserted }
        sources = []
        return Array(unique.prefix(5))
    }

    func find(_ query: String) -> String {
        let foundArtifacts = artifacts.search(query, category: nil, favorites: nil).prefix(4)
        let objects = foundArtifacts.map(record)
        let needle = ArtifactStore.fold(query)
        let foundMonuments = monuments.monuments.filter { ArtifactStore.fold($0.name(.ar) + " " + $0.name(.en)).contains(needle) }.prefix(3)
        let places = foundMonuments.map(record)
        sources += foundArtifacts.map { $0.title.text(language) } + foundMonuments.map { $0.name(language) }
        let all = objects + places
        return all.isEmpty ? "No matching records." : all.joined(separator: "\n---\n")
    }

    /// The single closest record, as a title and a short text, for answers without an AI.
    func bestRecord(_ query: String) -> (String, String)? {
        let words = query.split(separator: " ").map(String.init).filter { $0.count > 2 }
        for term in [query] + words {
            if let artifact = artifacts.search(term, category: nil, favorites: nil).first {
                return (artifact.title.text(language), String(artifact.description.text(language).prefix(420)))
            }
            let needle = ArtifactStore.fold(term)
            if let monument = monuments.monuments.first(where: { ArtifactStore.fold($0.name(.ar) + " " + $0.name(.en)).contains(needle) }) {
                return (monument.name(language), monument.summary(language) ?? "")
            }
        }
        return nil
    }

    func record(_ artifact: Artifact) -> String {
        var parts = ["Object: \(artifact.title.text(language)) (\(artifact.itemCode))",
                     "Period: \(artifact.period.text(language))",
                     "Maker: \(artifact.creator.text(language))",
                     "Held by: \(artifact.institution.text(language))",
                     "About: \(artifact.description.text(language).prefix(600))"]
        if let dimensions = artifact.dimensions { parts.append("Size: \(dimensions)") }
        for fact in artifact.facts.prefix(6) { parts.append("\(fact.label.text(language)): \(fact.value.prefix(160))") }
        return parts.joined(separator: "\n")
    }

    func record(_ monument: Monument) -> String {
        var parts = ["Monument: \(monument.name(language)) (\(monument.name(language == .ar ? .en : .ar)))",
                     "Height: about \(Int(monument.realHeight)) m",
                     "Location: \(monument.latitude), \(monument.longitude) in Iraq"]
        if let summary = monument.summary(language) { parts.append("About: \(summary)") }
        if monument.isWorldHeritage { parts.append("UNESCO World Heritage Site") }
        return parts.joined(separator: "\n")
    }
}

nonisolated struct SearchCollectionTool: Tool {
    let name = "searchCollection"
    let description = "Search Alqami's museum records and Iraqi monuments by name, period, maker or museum number."
    let search: CollectionSearch

    @Generable
    nonisolated struct Arguments {
        @Guide(description: "What to look for, e.g. a name, a period or a museum number")
        var query: String
    }

    func call(arguments: Arguments) async throws -> String {
        await search.find(arguments.query)
    }
}

/// Who the guide is talking to: the same records, told for a child, a visitor or a researcher.
enum GuideAudience: String, CaseIterable, Identifiable {
    case child, visitor, researcher
    var id: String { rawValue }

    static var current: GuideAudience {
        GuideAudience(rawValue: UserDefaults.standard.string(forKey: "guide.audience") ?? "") ?? .visitor
    }

    func name(_ language: AppLanguage) -> String {
        switch self {
        case .child: language == .ar ? "طفل" : "A child"
        case .visitor: language == .ar ? "زائر" : "A visitor"
        case .researcher: language == .ar ? "باحث" : "A researcher"
        }
    }

    var systemImage: String {
        switch self {
        case .child: "figure.and.child.holdinghands"
        case .visitor: "person"
        case .researcher: "graduationcap"
        }
    }

    /// Added to each question, so a change applies at once, mid-conversation.
    var hint: String {
        switch self {
        case .child:
            "\n\n(Answer for a child of about 8 to 12: simple words, two or three short sentences, one surprising detail. Still only from the records.)"
        case .visitor: ""
        case .researcher:
            "\n\n(Answer for a researcher: precise, with the record's dating, material, dimensions, provenance and inventory number where present, and say plainly what the record does not state.)"
        }
    }
}

struct GuideAudienceMenu: View {
    @Environment(AppSettings.self) private var settings
    @AppStorage("guide.audience") private var audience = GuideAudience.visitor.rawValue

    var body: some View {
        Menu {
            Picker(settings.t("أجب من أجل", "Answer for"), selection: $audience) {
                ForEach(GuideAudience.allCases) { item in
                    Label(item.name(settings.language), systemImage: item.systemImage).tag(item.rawValue)
                }
            }
        } label: {
            Image(systemName: (GuideAudience(rawValue: audience) ?? .visitor).systemImage)
        }
        .accessibilityLabel(settings.t("أجب من أجل", "Answer for"))
    }
}
