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

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(artifacts)
                .environment(monuments)
                .environment(location)
                .environment(scans)
                .environment(gemini)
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
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @State private var linked: String?

    var body: some View {
        tabs
            // alqami://artifact/<id> and alqami://monument/<QID>: from the AR site, AR Quick Look's button, or a QR.
            .onOpenURL { url in linked = CodeResolver.key(for: url.absoluteString, artifacts: artifacts, monuments: monuments) }
            .sheet(isPresented: Binding(get: { linked != nil }, set: { if !$0 { linked = nil } })) {
                if let linked { LensResultSheet(key: linked) }
            }
    }

    private var tabs: some View {
        TabView {
            Tab(settings.t("المتحف", "Museum"), systemImage: "building.columns") { CatalogView() }
            Tab(settings.t("العراق", "Iraq"), systemImage: "map") { MonumentsView() }
            Tab(settings.t("العدسة", "Lens"), systemImage: "viewfinder") { LensHubView() }
            Tab(settings.t("الاستوديو", "Studio"), systemImage: "cube.transparent") { StudioView() }
            Tab(settings.t("المرشد", "Guide"), systemImage: "sparkles") { GuideView() }
        }
    }
}
