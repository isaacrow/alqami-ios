import MapKit
import SwiftUI

/// Iraq's monuments and statues on a map, each with a true-size 3D model.
struct MonumentsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(MonumentStore.self) private var store
    @Environment(LocationService.self) private var location
    @State private var selection: Monument?
    @State private var camera: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 33.2, longitude: 43.9),
        span: MKCoordinateSpan(latitudeDelta: 9, longitudeDelta: 9)))
    @State private var showList = false

    var body: some View {
        NavigationStack {
            Map(position: $camera, selection: $selection) {
                ForEach(store.monuments) { monument in
                    Marker(monument.name(settings.language), systemImage: monument.isWorldHeritage ? "star.fill" : "building.columns.fill",
                           coordinate: monument.coordinate)
                        .tint(monument.isWorldHeritage ? Theme.gold : .orange)
                        .tag(monument)
                }
                UserAnnotation()
            }
            .mapStyle(.imagery(elevation: .realistic))
            .mapControls {
                MapUserLocationButton()
                MapCompass()
            }
            .safeAreaInset(edge: .bottom) { nearbyBanner }
            .overlay(alignment: .topLeading) {
                if let monument = Spotlight3D.ofTheDay(store.monuments) {
                    Button { selection = monument } label: {
                        Spotlight3D(eyebrow: settings.t("معلم اليوم", "Today"), title: monument.name(settings.language),
                                    subtitle: nil, load: { try await store.localModel(monument) }, height: 150)
                            .frame(width: 140)
                    }
                    .buttonStyle(.plain)
                    .padding(Theme.Spacing.m)
                }
            }
            .navigationTitle(settings.t("معالم العراق", "Monuments of Iraq"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(settings.t("القائمة", "List"), systemImage: "list.bullet") { showList = true }
                }
                ToolbarItem(placement: .topBarTrailing) { LanguageMenu() }
            }
            .sheet(item: $selection) { monument in
                NavigationStack { MonumentDetailView(monument: monument) }
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showList) {
                NavigationStack { MonumentList { monument in showList = false; selection = monument } }
            }
            .onAppear { location.start() }
        }
    }

    @ViewBuilder
    private var nearbyBanner: some View {
        if let nearest = store.nearest(to: location.location), nearest.1 < MonumentStore.onSiteRadius {
            let monument = nearest.0
            Button {
                selection = monument
            } label: {
                HStack {
                    Image(systemName: "location.fill").foregroundStyle(Theme.gold)
                    VStack(alignment: .leading) {
                        Text(settings.t("أنت عند \(monument.name(.ar))", "You're at \(monument.name(.en))")).font(.headline)
                        Text(settings.t("شاهده في مكانه الحقيقي بالواقع المعزز", "See it where it really stands, in AR")).font(.caption)
                    }
                    Spacer()
                    Image(systemName: "chevron.forward")
                }
                .glassPanel()
            }
            .buttonStyle(.plain)
            .padding()
        }
    }
}

struct MonumentList: View {
    let onSelect: (Monument) -> Void
    @Environment(AppSettings.self) private var settings
    @Environment(MonumentStore.self) private var store
    @State private var query = ""

    var body: some View {
        List(store.monuments.filter { query.isEmpty || ArtifactStore.fold($0.name(.ar) + " " + $0.name(.en)).contains(ArtifactStore.fold(query)) }) { monument in
            Button {
                onSelect(monument)
            } label: {
                HStack(spacing: Theme.Spacing.m) {
                    RemoteImage(url: monument.iconURL ?? monument.image, contentMode: .fit)
                        .frame(width: 56, height: 56)
                        .clipShape(.rect(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(monument.name(settings.language)).font(.body.weight(.medium))
                        Text(settings.t("الارتفاع \(Int(monument.realHeight)) م", "\(Int(monument.realHeight)) m tall"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if monument.isWorldHeritage {
                        Image(systemName: "star.fill").foregroundStyle(Theme.gold).accessibilityLabel("UNESCO")
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .searchable(text: $query)
        .navigationTitle(settings.t("كل المعالم", "All monuments"))
    }
}

struct MonumentDetailView: View {
    let monument: Monument
    @Environment(AppSettings.self) private var settings
    @Environment(MonumentStore.self) private var store
    @State private var showAR = false
    /// The 3D viewer is taken down first, and the AR screen opens only once it's gone: a RealityKit view still
    /// alive under the AR screen leaves its camera black.
    @State private var viewerOff = false
    @State private var thenNow = false
    @State private var globe = false
    @State private var showReality = false
    @State private var askGuide = false

    private func openAR() {
        viewerOff = true
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            showAR = true
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                ModelViewer(paused: viewerOff || showAR || showReality) { try await store.localModel(monument) }
                    .frame(height: 260)
                    .clipShape(.rect(cornerRadius: Theme.cornerRadius))
                    .overlay(alignment: .bottomLeading) {
                        ProvenanceBadge(provenance: .of(monument), source: monument.photoURL, method: monument.generator)
                            .padding(10)
                    }

                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    if monument.isWorldHeritage {
                        Label(settings.t("موقع تراث عالمي (يونسكو)", "UNESCO World Heritage Site"), systemImage: "star.fill")
                            .font(.caption.weight(.semibold)).foregroundStyle(Theme.gold)
                    }
                    Text(monument.name(settings.language)).font(.title.weight(.bold))
                    if let summary = monument.summary(settings.language) {
                        Text(summary).foregroundStyle(.secondary)
                    }
                }

                VStack(spacing: Theme.Spacing.s) {
                    Button { openAR() } label: {
                        Label(settings.t("شاهده بحجمه الحقيقي", "See it at real size in AR"), systemImage: "arkit")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
                    HStack(spacing: Theme.Spacing.s) {
                        Button { showReality = true } label: {
                            Label(settings.t("وضع الواقع", "Reality mode"), systemImage: "wand.and.rays").frame(maxWidth: .infinity)
                        }
                        Button { askGuide = true } label: {
                            Label(settings.t("اسأل المرشد", "Ask the guide"), systemImage: "sparkles").frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.glass)
                    Button { globe = true } label: {
                        Label(settings.t("في كرة زجاجية", "In a snow globe"), systemImage: "circle.circle").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    if monument.image != nil {
                        Button { thenNow = true } label: {
                            Label(settings.t("الصورة فوق المكان", "Photo over the place"), systemImage: "photo.on.rectangle.angled")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glass)
                    }
                }
                .controlSize(.large)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                Grid(alignment: .leading, horizontalSpacing: Theme.Spacing.l, verticalSpacing: Theme.Spacing.s) {
                    GridRow {
                        Text(settings.t("الارتفاع", "Height")).foregroundStyle(.secondary)
                        Text("\(Int(monument.realHeight)) \(settings.t("م", "m"))")
                    }
                    if let footprint = monument.footprint, footprint.count == 2 {
                        GridRow {
                            Text(settings.t("المساحة", "Footprint")).foregroundStyle(.secondary)
                            Text(String(format: "%.0f × %.0f %@", footprint[0], footprint[1], settings.t("م", "m")))
                        }
                    }
                    GridRow {
                        Text(settings.t("النموذج", "Model")).foregroundStyle(.secondary)
                        Text(monument.isAIReconstruction
                             ? settings.t("معاد بناؤه بالذكاء الاصطناعي من صورة واحدة؛ الجوانب المخفية تقدير.", "AI reconstruction from one photo; hidden sides are a guess.")
                             : settings.t("مبني يدوياً من أبعاده الموثقة.", "Hand-built from its documented proportions."))
                    }
                }
                .font(.footnote)
                .padding(Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card, in: .rect(cornerRadius: Theme.cornerRadius))

                HStack {
                    Link("Wikidata", destination: monument.wikidataURL)
                    if let photo = monument.photoURL {
                        Text("·")
                        Link(settings.t("الصورة الأصلية ورخصتها", "Source photo & licence"), destination: photo)
                    }
                }
                .font(.footnote)
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .onChange(of: showAR) { _, open in if !open { viewerOff = false } }
        .fullScreenCover(isPresented: $showAR) { LifeSizeARView(item: placeable) }
        .fullScreenCover(isPresented: $thenNow) { ThenNowView(monument: monument) }
        .fullScreenCover(isPresented: $globe) { SnowGlobeView(monument: monument) }
        .fullScreenCover(isPresented: $showReality) { RealityModeView(focus: monument) }
        .sheet(isPresented: $askGuide) {
            NavigationStack { GuideChatView(persona: .alqami, topic: .monument(monument)) }
        }
    }

    private var placeable: Placeable {
        Placeable(
            id: monument.id,
            title: monument.name(settings.language),
            subtitle: settings.t("بحجمه الحقيقي: \(Int(monument.realHeight)) م", "Real size: \(Int(monument.realHeight)) m tall"),
            sizing: .height(monument.realHeight),
            realHeight: monument.realHeight,
            site: monument.coordinate,
            note: monument.isAIReconstruction ? settings.t("الجوانب المخفية تقدير بالذكاء الاصطناعي", "Hidden sides are an AI estimate") : nil,
            load: { [store, monument] in try await store.localModel(monument) }
        )
    }
}
