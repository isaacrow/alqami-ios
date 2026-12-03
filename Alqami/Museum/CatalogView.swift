import SwiftUI

/// The collection: search, categories, favourites, and a grid of objects.
struct CatalogView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var query = ""
    @State private var category: String?
    @State private var favoritesOnly = false
    @State private var path = NavigationPath()
    @State private var numberPad = false
    @State private var myVisit = false
    @State private var library = false
    @State private var museumMap = false
    @State private var quests = false
    @State private var dig = false
    @State private var mend = false
    @State private var cards = false
    @State private var pose = false
    @State private var jar = false
    @State private var hunt = false
    @State private var detailHunt = false
    @State private var timeline = false
    @State private var pilgrim = false
    @State private var tagged: String?
    @State private var nfc = NFCLabelReader()
    @Environment(MonumentStore.self) private var monuments

    private var results: [Artifact] {
        store.search(query, category: category, favorites: favoritesOnly ? settings.favorites : nil)
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    hero
                    if let piece = Spotlight3D.ofTheDay(store.artifacts.filter { store.hasModel($0) }) {
                        NavigationLink(value: piece) {
                            Spotlight3D(eyebrow: settings.t("قطعة اليوم", "Piece of the day"), title: piece.title.text(settings.language),
                                        subtitle: piece.period.text(settings.language)) { try await store.localModel(for: piece) }
                        }
                        .buttonStyle(.plain)
                    }
                    ForYouRow()
                    filters
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: Theme.Spacing.m)], spacing: Theme.Spacing.m) {
                        ForEach(results) { artifact in
                            NavigationLink(value: artifact) { ArtifactCard(artifact: artifact) }
                                .buttonStyle(.plain)
                                // Hold an object: its 3D model turns right there, with quick actions.
                                .contextMenu {
                                    Button(settings.isFavorite(artifact.id) ? settings.t("أزل من المفضلة", "Remove from favourites")
                                                                             : settings.t("أضف إلى المفضلة", "Add to favourites"),
                                           systemImage: settings.isFavorite(artifact.id) ? "heart.slash" : "heart") {
                                        settings.toggleFavorite(artifact.id)
                                    }
                                    Button(settings.t("افتحها", "Open it"), systemImage: "arrow.up.forward") { path.append(artifact) }
                                } preview: {
                                    ModelPreviewCard(artifact: artifact)
                                        .environment(settings)
                                        .environment(store)
                                }
                        }
                    }
                    if results.isEmpty {
                        ContentUnavailableView.search(text: query)
                    }
                }
                .padding(Theme.Spacing.l)
            }
            .background(Theme.background.ignoresSafeArea())
            .searchable(text: $query, prompt: settings.t("ابحث في المقتنيات", "Search the collection"))
            .navigationDestination(for: Artifact.self) { ArtifactDetailView(artifact: $0) }
            .navigationDestination(isPresented: $myVisit) { MyVisitView() }
            .navigationDestination(isPresented: $library) { MoonLibraryView() }
            .navigationDestination(isPresented: $museumMap) { FloorPlanView() }
            .navigationDestination(isPresented: $quests) { QuestsView() }
            .navigationDestination(isPresented: $dig) { ExcavationView() }
            .navigationDestination(isPresented: $mend) { MendPuzzleView() }
            .navigationDestination(isPresented: $cards) { ObjectCardsView() }
            .fullScreenCover(isPresented: $pose) { PoseGameView() }
            .fullScreenCover(isPresented: $jar) { JarPuzzleView() }
            .fullScreenCover(isPresented: $hunt) { RelicHuntView() }
            .navigationDestination(isPresented: $detailHunt) { DetailHuntView() }
            .navigationDestination(isPresented: $timeline) { TimelineSortView() }
            .navigationDestination(isPresented: $pilgrim) { PilgrimHelpView() }
            .sheet(isPresented: $numberPad) {
                NavigationStack { NumberLookupView { artifact in path.append(artifact) } }
                    .presentationDetents([.large])
            }
            .sheet(isPresented: Binding(get: { tagged != nil }, set: { if !$0 { tagged = nil } })) {
                if let tagged { LensResultSheet(key: tagged) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink { ToursView() } label: {
                        Label(settings.t("جولات", "Tours"), systemImage: "figure.walk.motion")
                    }
                }
                ToolbarItem(placement: .principal) { AlqamiLogo(height: 26) }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(settings.t("خريطة المتحف", "Museum map"), systemImage: "map") { museumMap = true }
                        Button(settings.t("رقم القطعة", "Object number"), systemImage: "number") { numberPad = true }
                        if NFCLabelReader.isAvailable {
                            Button(settings.t("المس بطاقة NFC", "Tap an NFC label"), systemImage: "wave.3.right") {
                                nfc.onText = { text in tagged = CodeResolver.key(for: text, artifacts: store, monuments: monuments) }
                                nfc.begin(prompt: settings.t("قرّب iPhone من بطاقة القطعة", "Hold your iPhone near the object's label"))
                            }
                        }
                        Button(settings.t("زيارتي", "My visit"), systemImage: "figure.walk") { myVisit = true }
                        Button(settings.t("مهمات للعائلة", "Family quests"), systemImage: "star.circle") { quests = true }
                        Button(settings.t("احفر واكتشف", "Dig it up"), systemImage: "hammer") { dig = true }
                        Button(settings.t("أصلح القطعة", "Mend the piece"), systemImage: "puzzlepiece") { mend = true }
                        Button(settings.t("قف كالتمثال", "Pose like the statue"), systemImage: "figure.stand") { pose = true }
                        Button(settings.t("أعد بناء الجرة", "Rebuild the jar"), systemImage: "cube.transparent") { jar = true }
                        Button(settings.t("صيد الكنوز", "Relic hunt"), systemImage: "sparkle.magnifyingglass") { hunt = true }
                        Button(settings.t("جد التفصيل", "Find the detail"), systemImage: "plus.magnifyingglass") { detailHunt = true }
                        Button(settings.t("رتّبها في الزمن", "Put them in time order"), systemImage: "clock.arrow.circlepath") { timeline = true }
                        Button(settings.t("بطاقاتي", "My cards"), systemImage: "rectangle.stack") { cards = true }
                        Button(settings.t("مساعدة الزائر", "Pilgrim help"), systemImage: "person.text.rectangle") { pilgrim = true }
                        Button(settings.t("المكتبة · قمر", "Library · Moon"), systemImage: "books.vertical") { library = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel(settings.t("المزيد", "More"))
                }
                ToolbarItem(placement: .topBarTrailing) { LanguageMenu() }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(settings.t("متحف علقمي للتراث", "Alqami Heritage Museum"))
                .font(.largeTitle.weight(.bold))
            Text(settings.t("\(store.artifacts.count) قطعة من متحف الكفيل، والشرق الأدنى القديم، والمخطوطات والفنون الإسلامية. افتح أي قطعة لتراها ثلاثية الأبعاد أو بحجمها الحقيقي في غرفتك.",
                            "\(store.artifacts.count) objects from the Al-Kafeel Museum, the Ancient Near East, manuscripts and Islamic art. Open one to turn it in 3D or stand it in your room at real size."))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.s) {
                chip(settings.t("الكل", "All"), selected: category == nil && !favoritesOnly) {
                    category = nil
                    favoritesOnly = false
                }
                chip(settings.t("المفضلة", "Favourites"), systemImage: "heart.fill", selected: favoritesOnly) {
                    favoritesOnly.toggle()
                }
                ForEach(store.categories, id: \.id) { entry in
                    chip(entry.label.text(settings.language), selected: category == entry.id) {
                        category = category == entry.id ? nil : entry.id
                    }
                }
            }
        }
    }

    private func chip(_ title: String, systemImage: String? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.vertical, Theme.Spacing.s)
            .foregroundStyle(selected ? Theme.ink : .primary)
            .background(selected ? AnyShapeStyle(Theme.gold) : AnyShapeStyle(.white.opacity(0.08)), in: .capsule)
        }
        .buttonStyle(.plain)
    }
}

struct ArtifactCard: View {
    let artifact: Artifact
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            RemoteImage(url: artifact.imageURL)
                .frame(height: 150)
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: 16))
                .overlay(alignment: .topTrailing) {
                    if settings.isFavorite(artifact.id) {
                        Image(systemName: "heart.fill").foregroundStyle(Theme.gold).padding(8)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if store.lensReady.contains(artifact.id) {
                        Image(systemName: "viewfinder")
                            .font(.caption2.weight(.bold))
                            .padding(5)
                            .background(.black.opacity(0.55), in: .circle)
                            .foregroundStyle(Theme.gold)
                            .padding(6)
                            .accessibilityLabel(settings.t("تتعرف عليها العدسة", "The Lens recognises it"))
                    }
                }
            Text(artifact.title.text(settings.language))
                .font(.subheadline.weight(.semibold))
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
            Text(artifact.period.text(settings.language))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.s)
        .background(Theme.card, in: .rect(cornerRadius: 20))
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(artifact.title.text(settings.language)), \(artifact.period.text(settings.language))")
        .accessibilityAddTraits(.isButton)
    }
}

/// A photo from the web with a quiet placeholder.
struct RemoteImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill

    var body: some View {
        AsyncImage(url: url, transaction: Transaction(animation: .smooth)) { phase in
            switch phase {
            case .success(let image):
                image.resizable().aspectRatio(contentMode: contentMode)
            case .failure:
                placeholder(systemImage: "photo")
            default:
                placeholder(systemImage: nil)
            }
        }
    }

    private func placeholder(systemImage: String?) -> some View {
        ZStack {
            Rectangle().fill(.white.opacity(0.05))
            if let systemImage {
                Image(systemName: systemImage).foregroundStyle(.secondary)
            } else {
                ProgressView()
            }
        }
    }
}

/// "For you" (after AMNH Explorer's recommendations): objects from the sections you've favoured or opened, that you
/// haven't seen yet, the ones with a 3D model the Lens can recognise first. Worked out on the device from your own
/// favourites and today's visit; nothing leaves the iPhone.
struct ForYouRow: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store

    private var picks: [Artifact] {
        let liked = settings.favorites
        let seen = Set(settings.visited)
        let interests = Set(store.artifacts.filter { liked.contains($0.id) || seen.contains($0.id) }.map(\.category))
        guard !interests.isEmpty else { return [] }
        let fresh = store.artifacts.filter { interests.contains($0.category) && !seen.contains($0.id) && !liked.contains($0.id) }
        let ready = fresh.filter { store.lensReady.contains($0.id) }
        return Array((ready + fresh.filter { !store.lensReady.contains($0.id) }).prefix(10))
    }

    var body: some View {
        let picks = picks
        if !picks.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Label(settings.t("لك", "For you"), systemImage: "sparkles").font(.headline)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Theme.Spacing.m) {
                        ForEach(picks) { artifact in
                            NavigationLink(value: artifact) { ArtifactCard(artifact: artifact).frame(width: 160) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}

/// The 3D preview shown when a visitor holds an object in the collection.
struct ModelPreviewCard: View {
    let artifact: Artifact
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ModelViewer { try await store.localModel(for: artifact) }
                .frame(width: 320, height: 320)
            VStack(alignment: .leading, spacing: 2) {
                Text(artifact.title.text(settings.language)).font(.headline).lineLimit(2)
                Text(artifact.period.text(settings.language)).font(.caption).foregroundStyle(.secondary)
            }
            .padding(Theme.Spacing.m)
        }
        .frame(width: 320)
        .background(Theme.card)
    }
}
