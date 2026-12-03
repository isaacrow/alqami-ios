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
    @State private var memories = false
    @State private var twin = false
    @State private var cacheBytes = ModelCache.cachedBytes()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    hero
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: Theme.Spacing.m), GridItem(.flexible(), spacing: Theme.Spacing.m)],
                              spacing: Theme.Spacing.m) {
                        tool(settings.t("امسح قطعة ثلاثياً", "Scan an object in 3D"),
                             settings.t("Object Capture من Apple، بالمقاسات الحقيقية", "Apple Object Capture, in real measurements"),
                             systemImage: "cube.transparent.fill", available: ObjectCaptureSession.isSupported) { capturing = true }
                        tool(settings.t("مسح ثلاثي وشبكة", "Scan 3D & Mesh"),
                             settings.t("شبكة LiDAR لغرفة أو جدار أو تمثال", "A LiDAR mesh of a room, wall or statue"),
                             systemImage: "square.grid.3x3.topleft.filled", available: RealityToolkit.hasLiDAR) { meshing = true }
                        tool(settings.t("علّم العدسة", "Teach the Lens"),
                             settings.t("للقيّمين: تتعرف على القطعة من أي جهة", "For curators: recognised from any side"),
                             systemImage: "viewfinder.rectangular", available: true) { teaching = true }
                        tool(settings.t("ذكريات", "Memories"),
                             settings.t("ادخل إلى صورة عبر باب في غرفتك", "Walk into a photo through a doorway"),
                             systemImage: "door.left.hand.open", available: true) { memories = true }
                        tool(settings.t("التوأم الرقمي للقاعة", "The hall's digital twin"),
                             settings.t("امسح قاعة بـ RoomPlan وضع المجموعة فيها، وزرها من أي مكان", "Scan a hall with RoomPlan, set the collection in it, visit it from anywhere"),
                             systemImage: "cube.transparent", available: true) { twin = true }
                    }

                    scansSection

                    if !library.taughtObjects.isEmpty {
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                            Text(settings.t("قطع تعرفها العدسة", "Objects the Lens knows")).font(.headline)
                            ForEach(library.taughtObjects, id: \.self) { id in
                                HStack {
                                    RemoteImage(url: artifacts.artifact(id: id)?.imageURL).frame(width: 40, height: 40).clipShape(.rect(cornerRadius: 8))
                                    Text(artifacts.artifact(id: id)?.title.text(settings.language) ?? id).lineLimit(1)
                                    Spacer()
                                    Button(role: .destructive) { library.forget(taught: id) } label: { Image(systemName: "trash") }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel(settings.t("انسَ", "Forget"))
                                }
                                .padding(Theme.Spacing.s)
                                .background(Theme.card, in: .rect(cornerRadius: 14))
                            }
                        }
                    }

                    storage
                }
                .padding(Theme.Spacing.l)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(settings.t("الاستوديو", "Studio"))
            .navigationDestination(for: ScannedObject.self) { ScanDetailView(scan: $0) }
            .navigationDestination(isPresented: $twin) { DigitalTwinView() }
            .navigationDestination(isPresented: $memories) { MemoriesView() }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
            .fullScreenCover(isPresented: $capturing) { ObjectCaptureFlowView() }
            .fullScreenCover(isPresented: $meshing) { MeshScanView() }
            .sheet(isPresented: $teaching) { NavigationStack { TeachPicker() } }
            .onAppear { cacheBytes = ModelCache.cachedBytes() }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text(settings.t("اصنع متحفك ثلاثي الأبعاد", "Make your own 3D museum"))
                .font(.title2.weight(.bold))
            Text(settings.t("امسح القطع الحقيقية بكاميرا iPhone ومستشعر LiDAR، كل شيء على جهازك.",
                            "Scan real objects with the iPhone's camera and LiDAR, all on your device."))
                .font(.callout).foregroundStyle(.secondary)
            HStack(spacing: Theme.Spacing.m) {
                stat("\(library.scans.count)", settings.t("مسوحات", "Scans"), "cube")
                stat("\(library.taughtObjects.count)", settings.t("قطع مُعلّمة", "Taught"), "viewfinder")
                stat(Int64(cacheBytes).formatted(.byteCount(style: .file)), settings.t("دون إنترنت", "Offline"), "arrow.down.circle")
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Theme.gold.opacity(0.22), Theme.card], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: .rect(cornerRadius: Theme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.cornerRadius).strokeBorder(Theme.gold.opacity(0.25)))
    }

    private func stat(_ value: String, _ label: String, _ systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(value, systemImage: systemImage).font(.headline.monospacedDigit()).foregroundStyle(Theme.gold).lineLimit(1)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tool(_ title: String, _ text: String, systemImage: String, available: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 48, height: 48)
                    .background(LinearGradient(colors: [Theme.gold, Theme.gold.opacity(0.7)], startPoint: .top, endPoint: .bottom),
                                in: .rect(cornerRadius: 14))
                Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading).lineLimit(2, reservesSpace: true)
                Text(available ? text : settings.t("يحتاج iPhone بمستشعر LiDAR", "Needs an iPhone with LiDAR"))
                    .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.leading).lineLimit(3, reservesSpace: true)
            }
            .padding(Theme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: .rect(cornerRadius: 20))
            .opacity(available ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .disabled(!available)
    }

    @ViewBuilder
    private var scansSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(settings.t("مسوحاتي", "My scans")).font(.headline)
            if library.scans.isEmpty {
                Text(settings.t("لا توجد مسوحات بعد. ابدأ بمسح قطعة لديك.", "No scans yet. Start by scanning something you own."))
                    .font(.callout).foregroundStyle(.secondary)
                    .padding(Theme.Spacing.l)
                    .frame(maxWidth: .infinity)
                    .background(Theme.card, in: .rect(cornerRadius: 16))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Theme.Spacing.m)], spacing: Theme.Spacing.m) {
                    ForEach(library.scans) { scan in
                        NavigationLink(value: scan) {
                            VStack(alignment: .leading, spacing: 4) {
                                Image(systemName: "cube.fill")
                                    .font(.largeTitle)
                                    .foregroundStyle(Theme.gold)
                                    .frame(maxWidth: .infinity, minHeight: 80)
                                    .background(.white.opacity(0.05), in: .rect(cornerRadius: 12))
                                Text(scan.name).font(.subheadline.weight(.medium)).lineLimit(1)
                                Text(scan.created, format: .dateTime.day().month().year()).font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(Theme.Spacing.s)
                            .background(Theme.card, in: .rect(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(settings.t("حذف", "Delete"), systemImage: "trash", role: .destructive) { library.delete(scan) }
                        }
                    }
                }
            }
        }
    }

    private var storage: some View {
        HStack {
            Label(settings.t("نماذج محفوظة للعمل دون إنترنت", "Models saved for offline use"), systemImage: "internaldrive")
                .font(.footnote)
            Spacer()
            Button(settings.t("تفريغ", "Clear"), role: .destructive) {
                ModelCache.clear()
                cacheBytes = ModelCache.cachedBytes()
            }
            .font(.footnote)
        }
        .padding(Theme.Spacing.m)
        .background(Theme.card, in: .rect(cornerRadius: 16))
    }
}

struct ScanDetailView: View {
    let scan: ScannedObject
    @Environment(AppSettings.self) private var settings
    @State private var showAR = false
    /// The 3D viewer is taken down first, and the AR screen opens only once it's gone: a RealityKit view still
    /// alive under the AR screen leaves its camera black.
    @State private var viewerOff = false

    private func openAR() {
        viewerOff = true
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            showAR = true
        }
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            ModelViewer(paused: viewerOff || showAR) { [scan] in scan.modelURL }
                .frame(height: 380)
                .clipShape(.rect(cornerRadius: Theme.cornerRadius))
                .overlay(alignment: .bottomLeading) {
                    ProvenanceBadge(provenance: .scan, method: settings.t("Apple Object Capture على هذا الجهاز", "Apple Object Capture on this device"))
                        .padding(10)
                }
            Button(settings.t("بحجمه الحقيقي", "Real size in AR"), systemImage: "arkit") { openAR() }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
            ShareLink(item: scan.modelURL) {
                Label(settings.t("مشاركة USDZ", "Share USDZ"), systemImage: "square.and.arrow.up")
            }
            Spacer()
        }
        .padding(Theme.Spacing.l)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(scan.name)
        .onChange(of: showAR) { _, open in if !open { viewerOff = false } }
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
