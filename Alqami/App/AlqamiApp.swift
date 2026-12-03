import CoreLocation
import CoreSpotlight
import SwiftUI

/// علقمي · Alqami — an Iraqi heritage museum in AR.
///
/// Five rooms: the museum collection (Alqami 8's 227 artifacts), Iraq's monuments at real size (Daldal's landmark
/// models), the Lens (recognise what the camera sees, and Reality mode), the Studio (scan real objects into 3D with
/// Object Capture, and teach the Lens new objects) and the Guide (on-device Apple Intelligence).
@main
struct AlqamiApp: App {
    @State private var settings = AppSettings()
    @State private var artifacts = ArtifactStore()
    @State private var monuments = MonumentStore()
    @State private var location = LocationService()
    @State private var scans = ScanLibrary()
    @State private var gemini = GeminiSettings()
    @State private var kiosk = KioskController()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(artifacts)
                .environment(monuments)
                .environment(location)
                .environment(scans)
                .environment(gemini)
                .environment(kiosk)
                .environment(\.layoutDirection, settings.language.layoutDirection)
                .environment(\.locale, settings.language.locale)
                .preferredColorScheme(.dark)
                .tint(Theme.gold)
                .task { await artifacts.loadModelManifest() }
                .task { SpotlightIndex.update(artifacts: artifacts.artifacts, monuments: monuments.monuments) }
        }
    }
}

struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @Environment(KioskController.self) private var kiosk
    @State private var linked: String?
    @State private var beacons = GalleryBeacons()
    @Environment(LocationService.self) private var location
    @State private var arrived: Monument?
    @State private var greeted: [String: Date] = [:]

    var body: some View {
        tabs
            .id(kiosk.session) // a new kiosk session closes every screen
            .overlay {
                if kiosk.enabled && kiosk.attract {
                    KioskAttractView().transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.6), value: kiosk.attract)
            // Standing at an exhibit's beacon: a card offers that object.
            .overlay(alignment: .bottom) {
                if let key = beacons.nearby, linked == nil, !kiosk.attract {
                    NearbyBanner(key: key, open: { linked = key; beacons.nearby = nil }, dismiss: { beacons.nearby = nil })
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.smooth, value: beacons.nearby)
            .task { beacons.start() }
            .task {
                let status = CLLocationManager().authorizationStatus
                if status == .authorizedWhenInUse || status == .authorizedAlways { location.start() }
            }
            .onChange(of: location.location) { _, here in
                guard let here, arrived == nil else { return }
                let near = monuments.monuments
                    .map { ($0, here.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude))) }
                    .filter { $0.1 < MonumentStore.onSiteRadius }
                    .min { $0.1 < $1.1 }?.0
                guard let near else { return }
                if let last = greeted[near.id], Date().timeIntervalSince(last) < 6 * 3600 { return }
                greeted[near.id] = Date()
                arrived = near
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            .overlay(alignment: .top) {
                if let monument = arrived, linked == nil, !kiosk.attract {
                    HStack(spacing: Theme.Spacing.m) {
                        Image(systemName: "location.north.circle.fill").font(.title2).foregroundStyle(Theme.gold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(settings.t("أنت عند", "You're at")).font(.caption).foregroundStyle(.secondary)
                            Text(monument.name(settings.language)).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(settings.t("شاهده قائماً في مكانه بحجمه الحقيقي", "See it standing where it stood, at real size"))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(settings.t("افتح", "Open")) {
                            linked = LensKey.monument(monument.id)
                            arrived = nil
                        }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                        Button { arrived = nil } label: { Image(systemName: "xmark") }
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .accessibilityLabel(settings.t("إغلاق", "Close"))
                    }
                    .glassPanel()
                    .padding(.horizontal, Theme.Spacing.l)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.smooth, value: arrived?.id)
            .task {
                DwellLog.count(settings.language == .ar ? "lang.ar" : "lang.en")
                await ContentFiles.refresh()
            }
            // SharePlay: an object shared in a FaceTime call opens here too.
            .task { await ViewTogetherSessions.listen { key in linked = key } }
            // alqami://artifact/<id> and alqami://monument/<QID>: from the AR site, AR Quick Look's button, or a QR.
            .onOpenURL { url in linked = CodeResolver.key(for: url.absoluteString, artifacts: artifacts, monuments: monuments) }
            // A record opened from iPhone Search.
            .onContinueUserActivity(CSSearchableItemActionType) { activity in
                linked = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String
            }
            .sheet(isPresented: Binding(get: { linked != nil }, set: { if !$0 { linked = nil } })) {
                if let linked { LensResultSheet(key: linked) }
            }
    }

    private var tabs: some View {
        TabView {
            Tab(settings.t("المتحف", "Museum"), systemImage: "building.columns") { CatalogView() }
            Tab(settings.t("العراق", "Iraq"), systemImage: "map") { MonumentsView() }
            Tab(settings.t("العدسة", "Lens"), systemImage: "viewfinder") { LensHubView() }
            if !kiosk.enabled {
                Tab(settings.t("الاستوديو", "Studio"), systemImage: "cube.transparent") { StudioView() }
            }
            Tab(settings.t("المرشد", "Guide"), systemImage: "sparkles") { GuideView() }
        }
    }
}
