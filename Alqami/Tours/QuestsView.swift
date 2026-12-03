import SwiftUI

/// Family quests: short hunts through the galleries. An object counts once it's found with the Lens or opened in
/// the app. Finishing a quest unlocks its story, told from the museum's own words about the objects found — games
/// that lead back to the objects, done together (co-play works better than badges alone).
struct Quest: Identifiable, Hashable {
    let id: String
    let title: LocalizedText
    let hint: LocalizedText
    let systemImage: String
    /// Objects whose id starts with one of these count.
    let prefixes: [String]
    let needed: Int

    static let all: [Quest] = [
        Quest(id: "blades", title: LocalizedText(ar: "درب حامل السيف", en: "The sword-bearer's trail"),
              hint: LocalizedText(ar: "ابحث عن ثلاثة سيوف في قاعة الأسلحة. انظر إلى النقوش على النصال.", en: "Find three swords in the Arms gallery. Look at what is written on the blades."),
              systemImage: "shield.lefthalf.filled", prefixes: ["KFL-SWD"], needed: 3),
        Quest(id: "pages", title: LocalizedText(ar: "حارس الصفحات", en: "Keeper of the pages"),
              hint: LocalizedText(ar: "جد صفحتين من المخطوطات. كيف تختلف الكتابة بينهما؟", en: "Find two manuscript pages. How is the writing different?"),
              systemImage: "book.closed", prefixes: ["KFL-MSS", "ALQ-MSS", "ALQ-QUR", "ALQ-MS"], needed: 2),
        Quest(id: "ibex", title: LocalizedText(ar: "صيادو الوعل", en: "Ibex hunters"),
              hint: LocalizedText(ar: "في قاعة الشرق الأدنى القديم، جد ثلاث قطع عمرها آلاف السنين.", en: "In the Ancient Near East gallery, find three objects thousands of years old."),
              systemImage: "hare", prefixes: ["ANE-"], needed: 3),
        Quest(id: "shrine", title: LocalizedText(ar: "نفائس العتبة", en: "Treasures of the shrine"),
              hint: LocalizedText(ar: "جد ثلاث قطع كانت في الضريح أو رافقت الزائرين.", en: "Find three pieces that were part of the shrine or travelled with its visitors."),
              systemImage: "sparkles", prefixes: ["KFL-SHR", "KFL-FIN", "KFL-ZYR", "KFL-DOR", "KFL-TXT"], needed: 3),
        Quest(id: "coins", title: LocalizedText(ar: "عملات وطوابع", en: "Coins and stamps"),
              hint: LocalizedText(ar: "جد عملتين وطابعاً. من أي زمن هي؟", en: "Find two coins and a stamp. From which times are they?"),
              systemImage: "circle.circle", prefixes: ["KFL-CON", "KFL-STP"], needed: 3),
    ]

    func found(in collected: [String]) -> [String] {
        collected.filter { id in prefixes.contains { id.hasPrefix($0) } }
    }
}

struct QuestsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        List(Quest.all) { quest in
            let found = quest.found(in: settings.collected)
            let done = found.count >= quest.needed
            NavigationLink { QuestDetailView(quest: quest) } label: {
                HStack(spacing: Theme.Spacing.m) {
                    Image(systemName: done ? "checkmark.seal.fill" : quest.systemImage)
                        .font(.title2)
                        .foregroundStyle(done ? Theme.ink : Theme.gold)
                        .frame(width: 52, height: 52)
                        .background(done ? AnyShapeStyle(Theme.gold) : AnyShapeStyle(.white.opacity(0.08)), in: .rect(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(quest.title.text(settings.language)).font(.headline)
                        ProgressView(value: Double(min(found.count, quest.needed)), total: Double(quest.needed)).tint(Theme.gold)
                        Text(done ? settings.t("اكتملت! افتح القصة", "Done! Open the story") : settings.t("\(found.count) من \(quest.needed)", "\(found.count) of \(quest.needed)"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("مهمات للعائلة", "Family quests"))
    }
}

struct QuestDetailView: View {
    let quest: Quest
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @State private var narrator = Narrator()
    /// How much help the family asked for: 0 none, 1 where, 2 a blurred picture, 3 the picture and its name.
    @State private var help = 0

    private var found: [Artifact] { quest.found(in: settings.collected).compactMap { artifacts.artifact(id: $0) } }

    /// The next object to find, the same one each time (so the hints build on each other).
    private var nextToFind: Artifact? {
        let done = Set(found.map(\.id))
        return artifacts.artifacts.first { artifact in
            quest.prefixes.contains { artifact.id.hasPrefix($0) } && !done.contains(artifact.id) && artifact.imageURL != nil
        }
    }

    /// The gallery on the museum map that holds this quest's objects.
    private var gallery: String? {
        FloorPlan.load()?.floors.flatMap(\.rooms).first { room in
            room.prefixes?.contains { prefix in quest.prefixes.contains { $0.hasPrefix(prefix) || prefix.hasPrefix($0) } } == true
        }?.name.text(settings.language)
    }
    private var done: Bool { found.count >= quest.needed }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                Label(quest.title.text(settings.language), systemImage: quest.systemImage)
                    .font(.title.weight(.bold))
                    .foregroundStyle(Theme.gold)
                Text(quest.hint.text(settings.language)).font(.title3)
                Text(settings.t("وجّه العدسة نحو القطع أو افتحها في المتحف لتُحسب.", "Point the Lens at the objects, or open them in the Museum tab, to count them."))
                    .font(.footnote).foregroundStyle(.secondary)

                HStack(spacing: Theme.Spacing.s) {
                    ForEach(0..<quest.needed, id: \.self) { index in
                        Image(systemName: index < found.count ? "star.fill" : "star")
                            .font(.title)
                            .foregroundStyle(Theme.gold)
                    }
                }

                if !done, let target = nextToFind {
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        if help >= 1 {
                            Label(gallery.map { settings.t("ابحثوا في \($0).", "Look in the \($0).") }
                                  ?? settings.t("ابحثوا قرب القطع المشابهة في القاعة.", "Look near similar objects in the hall."),
                                  systemImage: "map")
                        }
                        if help >= 2 {
                            RemoteImage(url: target.imageURL)
                                .frame(height: 160)
                                .frame(maxWidth: .infinity)
                                .clipShape(.rect(cornerRadius: 14))
                                .blur(radius: help >= 3 ? 0 : 14)
                                .animation(.smooth, value: help)
                            Text(help >= 3 ? target.title.text(settings.language) : settings.t("هكذا تبدو تقريباً…", "It looks something like this…"))
                                .font(.subheadline.weight(help >= 3 ? .semibold : .regular))
                        }
                        if help < 3 {
                            Button(help == 0 ? settings.t("ساعدني", "Help me") : settings.t("مساعدة أكثر", "More help"),
                                   systemImage: "lightbulb") { help += 1 }
                                .buttonStyle(.glass)
                        }
                    }
                    .padding(Theme.Spacing.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card, in: .rect(cornerRadius: 14))
                }

                ForEach(found) { artifact in
                    NavigationLink(value: artifact) {
                        HStack {
                            RemoteImage(url: artifact.imageURL).frame(width: 56, height: 56).clipShape(.rect(cornerRadius: 10))
                            Text(artifact.title.text(settings.language)).font(.subheadline).lineLimit(2)
                            Spacer()
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        }
                        .padding(Theme.Spacing.s)
                        .background(Theme.card, in: .rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                }

                if done {
                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        Label(settings.t("القصة", "The story"), systemImage: "book.pages").font(.headline).foregroundStyle(Theme.gold)
                        Text(story)
                        Button(narrator.isSpeaking ? settings.t("إيقاف", "Stop") : settings.t("استمعوا معاً", "Listen together"),
                               systemImage: narrator.isSpeaking ? "stop.fill" : "speaker.wave.2") {
                            narrator.isSpeaking ? narrator.stop() : narrator.speak(story, language: settings.language)
                        }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                    }
                    .padding(Theme.Spacing.l)
                    .background(LinearGradient(colors: [Theme.gold.opacity(0.25), Theme.card], startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: .rect(cornerRadius: Theme.cornerRadius))
                }
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .onDisappear { narrator.stop() }
        .onChange(of: found.count) { _, _ in help = 0 }
    }

    /// The museum's own first sentence about each object found, joined into a short tale.
    private var story: String {
        let lines = found.prefix(quest.needed).map { artifact -> String in
            let text = artifact.description.text(settings.language)
            let first = text.split(whereSeparator: { ".؟!".contains($0) }).first.map(String.init) ?? text
            return "\(artifact.title.text(settings.language)): \(first.trimmingCharacters(in: .whitespaces))."
        }
        let opening = settings.t("أحسنتم! هذا ما وجدتموه:", "Well done! This is what you found:")
        return ([opening] + lines).joined(separator: "\n\n")
    }
}
