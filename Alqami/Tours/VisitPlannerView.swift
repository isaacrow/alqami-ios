import SwiftUI

/// Plan my visit: how long you have and what interests you become a personal tour, in walking order through the
/// museum's galleries (from the floor plan). Visitor-built tours are finished more often than fixed ones (Smartify:
/// 65% vs 52%), and 14–22 stops is the sweet spot for an hour or so.
struct VisitPlannerView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @State private var minutes = 60
    @State private var chosen: Set<String> = []
    private let plan = FloorPlan.load()

    private var galleries: [(floor: Int, room: FloorPlan.Room)] {
        guard let plan else { return [] }
        return plan.floors.enumerated().flatMap { index, floor in
            floor.rooms.filter { $0.kind == "gallery" }.map { (index, $0) }
        }
    }

    /// Roughly three to four minutes a stop.
    private var stops: Int { minutes == 30 ? 8 : minutes == 60 ? 16 : 22 }

    var body: some View {
        Form {
            Section(settings.t("كم لديك من الوقت؟", "How long do you have?")) {
                Picker("", selection: $minutes) {
                    Text(settings.t("٣٠ دقيقة", "30 min")).tag(30)
                    Text(settings.t("ساعة", "1 hour")).tag(60)
                    Text(settings.t("ساعة ونصف", "1½ hours")).tag(90)
                }
                .pickerStyle(.segmented)
            }
            Section(settings.t("ما الذي يهمك؟", "What interests you?")) {
                ForEach(galleries, id: \.room.id) { item in
                    Button {
                        if chosen.contains(item.room.id) { chosen.remove(item.room.id) } else { chosen.insert(item.room.id) }
                    } label: {
                        HStack {
                            Label(item.room.name.text(settings.language), systemImage: item.room.systemImage)
                            Spacer()
                            Image(systemName: chosen.contains(item.room.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(Theme.gold)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            Section {
                NavigationLink {
                    TourPlayerView(tour: makeTour())
                } label: {
                    Label(settings.t("ابدأ جولتي (\(stops) محطة)", "Start my tour (\(stops) stops)"), systemImage: "play.fill")
                        .font(.headline)
                }
                .disabled(makeTour().stops.isEmpty)
            } footer: {
                Text(settings.t("بترتيب المشي بين القاعات. القطع التي تتعرف عليها العدسة تأتي أولاً.",
                                "In walking order through the galleries. Objects the Lens recognises come first."))
            }
        }
        .navigationTitle(settings.t("خطّط لزيارتي", "Plan my visit"))
    }

    private func makeTour() -> Tour {
        let picked = galleries.filter { chosen.isEmpty || chosen.contains($0.room.id) }
        guard !picked.isEmpty else { return Tour(id: "plan", title: LocalizedText(ar: "جولتي", en: "My tour"), blurb: LocalizedText(ar: "", en: ""), systemImage: "map", stops: []) }
        let perGallery = max(1, stops / picked.count)
        var chosenStops: [TourStop] = []
        // Walking order: floor, then rooms top-to-bottom and side to side as drawn on the plan.
        for item in picked.sorted(by: { ($0.floor, $0.room.y, $0.room.x) < ($1.floor, $1.room.y, $1.room.x) }) {
            let prefixes = item.room.prefixes ?? []
            let objects = artifacts.artifacts
                .filter { artifact in prefixes.contains { artifact.id.hasPrefix($0) } }
                .sorted { artifacts.lensReady.contains($0.id) && !artifacts.lensReady.contains($1.id) }
            chosenStops += objects.prefix(perGallery).map { TourStop.artifact($0) }
        }
        return Tour(id: "plan-\(minutes)-\(chosen.sorted().joined())",
                    title: LocalizedText(ar: "جولتي", en: "My tour"),
                    blurb: LocalizedText(ar: "جولة خطّطتها لنفسك", en: "A tour you planned"),
                    systemImage: "map", stops: Array(chosenStops.prefix(stops)))
    }
}
