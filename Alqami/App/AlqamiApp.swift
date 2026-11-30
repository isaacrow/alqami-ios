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

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(artifacts)
                .environment(monuments)
                .environment(location)
                .environment(scans)
                .environment(\.layoutDirection, settings.language.layoutDirection)
                .environment(\.locale, settings.language.locale)
                .preferredColorScheme(.dark)
                .tint(Theme.gold)
                .task { await artifacts.loadModelManifest() }
        }
    }
}

struct RootView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        TabView {
            Tab(settings.t("المتحف", "Museum"), systemImage: "building.columns") { CatalogView() }
            Tab(settings.t("العراق", "Iraq"), systemImage: "map") { MonumentsView() }
            Tab(settings.t("العدسة", "Lens"), systemImage: "viewfinder") { LensHubView() }
            Tab(settings.t("الاستوديو", "Studio"), systemImage: "cube.transparent") { StudioView() }
            Tab(settings.t("المرشد", "Guide"), systemImage: "sparkles") { GuideView() }
        }
    }
}
