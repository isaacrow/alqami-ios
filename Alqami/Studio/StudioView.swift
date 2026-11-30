import RealityKit
import SwiftUI

/// The Studio: scan real objects into 3D, see your scans at real size, and teach the Lens new objects.
struct StudioView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ScanLibrary.self) private var library
    @Environment(ArtifactStore.self) private var artifacts
    @State private var capturing = false
    @State private var teaching = false
    @State private var meshing = false
    @State private var cacheBytes = ModelCache.cachedBytes()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        capturing = true
                    } label: {
                        Label {
                            VStack(alignment: .leading) {
                                Text(settings.t("امسح قطعة حقيقية ثلاثياً", "Scan a real object in 3D")).font(.headline)
                                Text(captureNote).font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "cube.transparent.fill").foregroundStyle(Theme.gold)
                        }
                    }
                    .disabled(!ObjectCaptureSession.isSupported)

                    Button {
                        meshing = true
                    } label: {
                        Label {
                            VStack(alignment: .leading) {
                                Text(settings.t("مسح ثلاثي وشبكة", "Scan 3D & Mesh")).font(.headline)
                                Text(settings.t("بمستشعر LiDAR: شبكة حيّة لغرفة أو جدار أو تمثال، تُحفظ USDZ أو تُشارك OBJ.",
                                                "With LiDAR: a live mesh of a room, a wall or a statue, saved as USDZ or shared as OBJ."))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "square.grid.3x3.topleft.filled").foregroundStyle(Theme.gold)
                        }
                    }
                    .disabled(!RealityToolkit.hasLiDAR)

                    Button {
                        teaching = true
                    } label: {
                        Label {
                            VStack(alignment: .leading) {
                                Text(settings.t("علّم العدسة قطعة", "Teach the Lens an object")).font(.headline)
                                Text(settings.t("للقيّمين: تتعرف العدسة على القطعة من أي جهة وتثبّت بطاقتها عليها.",
                                                "For curators: the Lens then recognises the object from any side and anchors its card to it."))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "viewfinder.rectangular").foregroundStyle(Theme.gold)
                        }
                    }
                }

                Section(settings.t("مسوحاتي", "My scans")) {
                    if library.scans.isEmpty {
                        Text(settings.t("لا توجد مسوحات بعد.", "No scans yet.")).foregroundStyle(.secondary)
                    }
                    ForEach(library.scans) { scan in
                        NavigationLink(value: scan) {
                            VStack(alignment: .leading) {
                                Text(scan.name)
                                Text(scan.created, format: .dateTime.day().month().year()).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets { library.delete(library.scans[index]) }
                    }
                }

                if !library.taughtObjects.isEmpty {
                    Section(settings.t("قطع تعرفها العدسة", "Objects the Lens knows")) {
                        ForEach(library.taughtObjects, id: \.self) { id in
                            Text(artifacts.artifact(id: id)?.title.text(settings.language) ?? id)
                        }
                        .onDelete { offsets in
                            for index in offsets { library.forget(taught: library.taughtObjects[index]) }
                        }
                    }
                }

                Section(settings.t("التخزين", "Storage")) {
                    HStack {
                        Text(settings.t("نماذج محفوظة للعمل دون إنترنت", "Models saved for offline use"))
                        Spacer()
                        Text(Int64(cacheBytes), format: .byteCount(style: .file)).foregroundStyle(.secondary)
                    }
                    Button(settings.t("حذف النماذج المحفوظة", "Remove saved models"), role: .destructive) {
                        ModelCache.clear()
                        cacheBytes = ModelCache.cachedBytes()
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(settings.t("الاستوديو", "Studio"))
            .navigationDestination(for: ScannedObject.self) { ScanDetailView(scan: $0) }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
            .fullScreenCover(isPresented: $capturing) { ObjectCaptureFlowView() }
            .fullScreenCover(isPresented: $meshing) { MeshScanView() }
            .sheet(isPresented: $teaching) { NavigationStack { TeachPicker() } }
            .onAppear { cacheBytes = ModelCache.cachedBytes() }
        }
    }

    private var captureNote: String {
        ObjectCaptureSession.isSupported
            ? settings.t("بتقنية Object Capture من Apple، على جهازك بالكامل وبالمقاسات الحقيقية.",
                         "Apple Object Capture, entirely on your device, in real measurements.")
            : settings.t("يحتاج iPhone أو iPad بمستشعر LiDAR.", "Needs an iPhone or iPad with LiDAR.")
    }
}

struct ScanDetailView: View {
    let scan: ScannedObject
    @Environment(AppSettings.self) private var settings
    @State private var showAR = false

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            ModelViewer { [scan] in scan.modelURL }
                .frame(height: 380)
                .clipShape(.rect(cornerRadius: Theme.cornerRadius))
            Button(settings.t("بحجمه الحقيقي", "Real size in AR"), systemImage: "arkit") { showAR = true }
                .buttonStyle(.glassProminent)
            ShareLink(item: scan.modelURL) {
                Label(settings.t("مشاركة USDZ", "Share USDZ"), systemImage: "square.and.arrow.up")
            }
            Spacer()
        }
        .padding(Theme.Spacing.l)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(scan.name)
        .fullScreenCover(isPresented: $showAR) {
            LifeSizeARView(item: Placeable(id: scan.id.uuidString, title: scan.name,
                                           subtitle: settings.t("مسح بالمقاسات الحقيقية", "Scanned at real size"),
                                           sizing: .native, realHeight: nil, site: nil, note: nil,
                                           load: { [scan] in scan.modelURL }))
        }
    }
}

/// Choose which artifact to teach the Lens.
struct TeachPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @State private var query = ""
    @State private var chosen: Artifact?

    var body: some View {
        List(artifacts.search(query, category: nil, favorites: nil)) { artifact in
            Button {
                chosen = artifact
            } label: {
                HStack {
                    RemoteImage(url: artifact.imageURL).frame(width: 44, height: 44).clipShape(.rect(cornerRadius: 8))
                    Text(artifact.title.text(settings.language))
                }
            }
            .buttonStyle(.plain)
        }
        .searchable(text: $query)
        .navigationTitle(settings.t("أي قطعة؟", "Which object?"))
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(settings.t("إلغاء", "Cancel")) { dismiss() } }
        }
        .fullScreenCover(item: $chosen) { TeachObjectView(artifact: $0) }
    }
}
