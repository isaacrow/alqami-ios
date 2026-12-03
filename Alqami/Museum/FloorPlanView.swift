import SwiftUI

/// The museum's floor plan, from `Resources/Data/floorplan.json` (the museum replaces the sample with its real plan:
/// rooms in metres, what kind each is, and which objects each gallery holds). Apple Maps has no indoor maps for Iraq,
/// so the plan is the app's own. Prayer rooms, ablution, toilets and exits are marked, which no museum app we found does.
nonisolated struct FloorPlan: Decodable, Sendable {
    struct Floor: Decodable, Sendable, Identifiable, Hashable {
        let id: String
        let name: LocalizedText
        let width: Double
        let height: Double
        let rooms: [Room]
        /// Compass direction of the plan's top edge, in degrees clockwise from north (for AR wayfinding).
        let northDegrees: Double?
    }

    struct Room: Decodable, Sendable, Identifiable, Hashable {
        let id: String
        let kind: String
        let name: LocalizedText
        let x: Double
        let y: Double
        let w: Double
        let h: Double
        let prefixes: [String]?
        /// Sensory notes from the museum: "loud", "dark", "crowded", "bright", "quiet".
        let sensory: [String]?
    }

    let isSample: Bool?
    let floors: [Floor]

    static func load() -> FloorPlan? {
        guard let url = ContentFiles.url("floorplan", "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(FloorPlan.self, from: data)
    }
}

extension FloorPlan.Room {
    var systemImage: String {
        switch kind {
        case "gallery": "building.columns"
        case "prayer": "moon.stars.fill"
        case "ablution": "drop.fill"
        case "wc": "figure.dress.line.vertical.figure"
        case "exit": "door.left.hand.open"
        case "entrance": "arrow.down.to.line"
        case "info": "info.circle.fill"
        case "cafe": "cup.and.saucer.fill"
        case "shop": "bag.fill"
        default: "sofa.fill"
        }
    }

    var color: Color {
        switch kind {
        case "gallery": Theme.gold
        case "prayer", "ablution": .green
        case "exit", "entrance": .orange
        case "wc": .blue
        default: .gray
        }
    }
}

struct FloorPlanView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @State private var plan = FloorPlan.load()
    @State private var floorIndex = 0
    @State private var selected: FloorPlan.Room?
    @State private var filter: String?
    @State private var query = ""

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            if let plan, !plan.floors.isEmpty {
                Picker("", selection: $floorIndex) {
                    ForEach(Array(plan.floors.enumerated()), id: \.offset) { index, floor in
                        Text(floor.name.text(settings.language)).tag(index)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Theme.Spacing.l)

                filters
                map(plan.floors[min(floorIndex, plan.floors.count - 1)])
                    .padding(.horizontal, Theme.Spacing.l)

                if plan.isSample == true {
                    Text(settings.t("مخطط تجريبي: يستبدله المتحف بمخططه الحقيقي (floorplan.json).",
                                    "Sample plan: the museum replaces it with its real one (floorplan.json)."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            } else {
                ContentUnavailableView(settings.t("لا يوجد مخطط", "No floor plan"), systemImage: "map")
            }
            Spacer(minLength: 0)
        }
        .padding(.top, Theme.Spacing.m)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("خريطة المتحف", "Museum map"))
        .toolbar {
            if let floor = plan?.floors.first {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        PlanDollhouseView(floor: floor)
                    } label: {
                        Image(systemName: "cube")
                    }
                    .accessibilityLabel(settings.t("المتحف ثلاثي الأبعاد", "The museum in 3D"))
                }
            }
        }
        .searchable(text: $query, prompt: settings.t("ابحث عن قاعة أو قطعة أو خدمة", "Find a gallery, an object or a service"))
        .onSubmit(of: .search) { find(query) }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selected) { room in
            NavigationStack { RoomSheet(room: room, floor: plan?.floors[min(floorIndex, max((plan?.floors.count ?? 1) - 1, 0))]) }
                .presentationDetents([.medium, .large])
        }
    }

    /// A room by name, or the gallery holding an object whose name matches.
    private func find(_ text: String) {
        guard let plan, !text.isEmpty else { return }
        let needle = text.lowercased()
        for (index, floor) in plan.floors.enumerated() {
            if let room = floor.rooms.first(where: { $0.name.ar.contains(text) || $0.name.en.lowercased().contains(needle) }) {
                floorIndex = index
                selected = room
                return
            }
        }
        if let artifact = artifacts.artifacts.first(where: { $0.title.ar.contains(text) || $0.title.en.lowercased().contains(needle) }) {
            for (index, floor) in plan.floors.enumerated() {
                if let room = floor.rooms.first(where: { room in room.prefixes?.contains { artifact.id.hasPrefix($0) } == true }) {
                    floorIndex = index
                    selected = room
                    return
                }
            }
        }
    }

    private var filters: some View {
        let kinds: [(String?, String, String)] = [
            (nil, settings.t("الكل", "All"), "square.grid.2x2"),
            ("gallery", settings.t("القاعات", "Galleries"), "building.columns"),
            ("prayer", settings.t("الصلاة والوضوء", "Prayer"), "moon.stars.fill"),
            ("wc", settings.t("دورات المياه", "Toilets"), "figure.dress.line.vertical.figure"),
            ("exit", settings.t("المخارج", "Exits"), "door.left.hand.open"),
        ]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.s) {
                ForEach(kinds, id: \.1) { kind in
                    Button {
                        filter = kind.0
                    } label: {
                        Label(kind.1, systemImage: kind.2)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .foregroundStyle(filter == kind.0 ? Theme.ink : .primary)
                            .background(filter == kind.0 ? AnyShapeStyle(Theme.gold) : AnyShapeStyle(.white.opacity(0.08)), in: .capsule)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
    }

    private func matches(_ room: FloorPlan.Room) -> Bool {
        guard let filter else { return true }
        if filter == "prayer" { return room.kind == "prayer" || room.kind == "ablution" }
        if filter == "exit" { return room.kind == "exit" || room.kind == "entrance" }
        return room.kind == filter
    }

    private func map(_ floor: FloorPlan.Floor) -> some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / floor.width, geometry.size.height / floor.height)
            ZStack(alignment: .topLeading) {
                ForEach(floor.rooms) { room in
                    let lit = matches(room)
                    Button {
                        selected = room
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(room.color.opacity(lit ? 0.28 : 0.06))
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(room.color.opacity(lit ? 0.9 : 0.25), lineWidth: lit ? 1.5 : 1)
                            VStack(spacing: 2) {
                                Image(systemName: room.systemImage).font(.caption)
                                if room.w * scale > 60 {
                                    Text(room.name.text(settings.language))
                                        .font(.system(size: 10, weight: .semibold))
                                        .multilineTextAlignment(.center)
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.7)
                                }
                            }
                            .foregroundStyle(lit ? .primary : .secondary)
                            .padding(3)
                        }
                    }
                    .buttonStyle(.plain)
                    .frame(width: room.w * scale - 2, height: room.h * scale - 2)
                    .offset(x: room.x * scale + 1, y: room.y * scale + 1)
                    .accessibilityLabel(room.name.text(settings.language))
                }
            }
            .frame(width: floor.width * scale, height: floor.height * scale, alignment: .topLeading)
            // The plan is a drawing: it stays as drawn in Arabic too.
            .environment(\.layoutDirection, .leftToRight)
        }
        .aspectRatio(floor.width / floor.height, contentMode: .fit)
    }
}

/// A room: a gallery's objects, or what a facility is.
private struct RoomSheet: View {
    let room: FloorPlan.Room
    let floor: FloorPlan.Floor?
    @State private var guiding = false
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts

    private var objects: [Artifact] {
        guard let prefixes = room.prefixes else { return [] }
        return artifacts.artifacts.filter { artifact in prefixes.contains { artifact.id.hasPrefix($0) } }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Label(room.name.text(settings.language), systemImage: room.systemImage)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(room.color)
                if let notes = room.sensory, !notes.isEmpty {
                    SensoryNotes(notes: notes)
                }
                if floor != nil {
                    Button { guiding = true } label: {
                        Label(settings.t("خذني إلى هناك بالواقع المعزز", "Take me there in AR"), systemImage: "location.north.line.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
                    .controlSize(.large)
                    .fullScreenCover(isPresented: $guiding) {
                        if let floor { WayfindingARView(floor: floor, destination: room) }
                    }
                }
                if room.kind == "gallery" {
                    Text(settings.t("\(objects.count) قطعة", "\(objects.count) objects")).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Theme.Spacing.m)], spacing: Theme.Spacing.m) {
                        ForEach(objects) { artifact in
                            NavigationLink(value: artifact) { ArtifactCard(artifact: artifact) }.buttonStyle(.plain)
                        }
                    }
                } else if room.kind == "prayer" {
                    Text(settings.t("مصلّى للزوار. مواقيت الصلاة والقبلة في تبويب المرشد.", "A prayer room for visitors. Prayer times and the Qibla are in the Guide tab."))
                } else {
                    Text(settings.t("مرفق للزوار.", "A facility for visitors."))
                }
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationDestination(for: Artifact.self) { ArtifactDetailView(artifact: $0) }
    }
}

/// The sensory guide for a room, for visitors who need to know before they go in.
struct SensoryNotes: View {
    let notes: [String]
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(settings.t("الدليل الحسّي", "Sensory guide")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(notes, id: \.self) { note in
                Label(text(note), systemImage: symbol(note)).font(.subheadline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.m)
        .background(Theme.card, in: .rect(cornerRadius: 14))
    }

    private func text(_ note: String) -> String {
        switch note {
        case "loud": settings.t("أصوات عالية", "Loud sounds")
        case "dark": settings.t("إضاءة خافتة", "Dim lighting")
        case "crowded": settings.t("مزدحمة غالباً", "Often crowded")
        case "bright": settings.t("أضواء ساطعة أو وامضة", "Bright or flashing lights")
        case "quiet": settings.t("مكان هادئ للاستراحة", "A quiet place to rest")
        default: note
        }
    }

    private func symbol(_ note: String) -> String {
        switch note {
        case "loud": "speaker.wave.3"
        case "dark": "moon"
        case "crowded": "person.3"
        case "bright": "light.max"
        case "quiet": "leaf"
        default: "info.circle"
        }
    }
}
