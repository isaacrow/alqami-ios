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
        heritage.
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
    @State private var chat: GuideChat?
    @State private var draft = ""
    @State private var narrator = Narrator()
    @State private var showStage = false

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
            if CharacterRig.rig(for: persona) != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(settings.t("في غرفتي", "In my room"), systemImage: "arkit") { showStage = true }
                }
            }
        }
        .fullScreenCover(isPresented: $showStage) { CharacterStageView(persona: persona) }
        .onAppear {
            if chat == nil {
                chat = GuideChat(persona: persona, topic: topic, artifacts: artifacts, monuments: monuments, language: settings.language)
            }
        }
        .onDisappear { narrator.stop() }
    }

    private func bubble(_ line: GuideChat.Line) -> some View {
        HStack {
            if line.fromVisitor { Spacer(minLength: 40) }
            Text(line.text)
                .padding(Theme.Spacing.m)
                .background(line.fromVisitor ? AnyShapeStyle(Theme.gold.opacity(0.25)) : AnyShapeStyle(Theme.card),
                            in: .rect(cornerRadius: 18))
                .textSelection(.enabled)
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

/// A conversation with Apple's on-device language model (Apple Intelligence), grounded in the app's own records
/// through a search tool. Nothing leaves the iPhone.
@Observable
final class GuideChat {
    struct Line: Identifiable {
        let id = UUID()
        let fromVisitor: Bool
        let text: String
    }

    private(set) var lines: [Line] = []
    private(set) var thinking = false
    private(set) var unavailable: String?
    @ObservationIgnored private var session: LanguageModelSession?
    @ObservationIgnored private let language: AppLanguage

    init(persona: Persona, topic: GuideTopic, artifacts: ArtifactStore, monuments: MonumentStore, language: AppLanguage) {
        self.language = language
        let ar = language == .ar
        switch SystemLanguageModel.default.availability {
        case .available:
            guard SystemLanguageModel.default.supportsLocale(language.locale) else {
                unavailable = ar ? "Apple Intelligence على هذا الجهاز لا يدعم العربية بعد." : "Apple Intelligence on this device doesn't support this language yet."
                return
            }
        case .unavailable(.deviceNotEligible):
            unavailable = ar ? "هذا الجهاز لا يدعم Apple Intelligence." : "This device doesn't support Apple Intelligence."
            return
        case .unavailable(.appleIntelligenceNotEnabled):
            unavailable = ar ? "فعّل Apple Intelligence من الإعدادات." : "Turn on Apple Intelligence in Settings."
            return
        case .unavailable(.modelNotReady):
            unavailable = ar ? "ما زال النموذج يُنزَّل. حاول بعد دقائق." : "The model is still downloading. Try again in a few minutes."
            return
        case .unavailable:
            unavailable = ar ? "المرشد غير متاح الآن." : "The guide isn't available right now."
            return
        }

        let search = CollectionSearch(artifacts: artifacts, monuments: monuments, language: language)
        var instructions = persona.instructions
        switch topic {
        case .none:
            break
        case .artifact(let artifact):
            instructions += "\n\nThe visitor is looking at this object:\n" + search.record(artifact)
        case .monument(let monument):
            instructions += "\n\nThe visitor is looking at this monument:\n" + search.record(monument)
        }
        let prompt = instructions
        session = LanguageModelSession(tools: [SearchCollectionTool(search: search)]) {
            prompt
        }
        let greeting: String
        switch topic {
        case .artifact(let artifact): greeting = ar ? "اسألني عن «\(artifact.title.ar)»." : "Ask me about “\(artifact.title.text(.en))”."
        case .monument(let monument): greeting = ar ? "اسألني عن \(monument.name(.ar))." : "Ask me about \(monument.name(.en))."
        case .none: greeting = ar ? "أهلاً بك في علقمي. عمّ تحب أن تسأل؟" : "Welcome to Alqami. What would you like to know?"
        }
        lines.append(Line(fromVisitor: false, text: greeting))
    }

    func ask(_ question: String) async {
        guard let session, !session.isResponding else { return }
        lines.append(Line(fromVisitor: true, text: question))
        thinking = true
        defer { thinking = false }
        do {
            let reply = try await session.respond(to: question).content
            lines.append(Line(fromVisitor: false, text: reply))
        } catch {
            lines.append(Line(fromVisitor: false, text: language == .ar ? "عذراً، لم أستطع الإجابة. جرّب صياغة أخرى." : "Sorry, I couldn't answer that. Try asking another way."))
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

    func find(_ query: String) -> String {
        let objects = artifacts.search(query, category: nil, favorites: nil).prefix(4).map(record)
        let needle = ArtifactStore.fold(query)
        let places = monuments.monuments.filter { ArtifactStore.fold($0.name(.ar) + " " + $0.name(.en)).contains(needle) }
            .prefix(3).map(record)
        let all = objects + places
        return all.isEmpty ? "No matching records." : all.joined(separator: "\n---\n")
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
