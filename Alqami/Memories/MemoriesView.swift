import Observation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// A photo (or a SHARP splat scene) kept to walk into again.
nonisolated struct Memory: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var title: String
    let created: Date
    /// "photo.jpg" or "scene.ply" inside the memory's folder.
    let file: String

    var folder: URL { MemoryLibrary.root.appending(path: id.uuidString, directoryHint: .isDirectory) }
    var url: URL { folder.appending(path: file) }
    var isSplats: Bool { file.hasSuffix(".ply") }
}

@Observable
final class MemoryLibrary {
    private(set) var memories: [Memory] = []

    nonisolated static let root: URL = {
        let documents = (try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return documents.appending(path: "Memories", directoryHint: .isDirectory)
    }()
    private static var index: URL { root.appending(path: "index.json") }

    init() {
        try? FileManager.default.createDirectory(at: Self.root, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: Self.index), let list = try? JSONDecoder().decode([Memory].self, from: data) {
            memories = list
        }
    }

    func add(data: Data, file: String, title: String) throws -> Memory {
        let memory = Memory(id: UUID(), title: title, created: .now, file: file)
        try FileManager.default.createDirectory(at: memory.folder, withIntermediateDirectories: true)
        try data.write(to: memory.url, options: .atomic)
        memories.insert(memory, at: 0)
        persist()
        return memory
    }

    func delete(_ memory: Memory) {
        try? FileManager.default.removeItem(at: memory.folder)
        memories.removeAll { $0.id == memory.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(memories) { try? data.write(to: Self.index, options: .atomic) }
    }
}

/// Memories: walk into a photo. Pick one and Alqami opens it as a doorway in your room.
struct MemoriesView: View {
    @Environment(AppSettings.self) private var settings
    @State private var library = MemoryLibrary()
    @State private var picked: PhotosPickerItem?
    @State private var importingPLY = false
    @State private var importingDepthModel = false
    @State private var opened: Memory?
    @State private var error: String?

    var body: some View {
        List {
            Section {
                PhotosPicker(selection: $picked, matching: .images, preferredItemEncoding: .current) {
                    Label(settings.t("اختر صورة لتدخلها", "Choose a photo to step into"), systemImage: "photo.on.rectangle.angled")
                }
                Button {
                    importingPLY = true
                } label: {
                    Label(settings.t("استيراد مشهد SHARP ‏(.ply)", "Import a SHARP scene (.ply)"), systemImage: "circle.hexagongrid")
                }
            } footer: {
                Text(settings.t("صور البورتريه والصور المكانية تحمل عمقها الخاص. للحصول على مشهد كامل من صورة عادية، شغّل SHARP من Apple ‏(github.com/apple/ml-sharp) على حاسوبك واستورد ملف ‎.ply الناتج، أو ثبّت نموذج عمق Core ML.",
                                "Portrait and spatial photos carry their own depth. For a full scene from any photo, run Apple's SHARP (github.com/apple/ml-sharp) on a computer and import the .ply it makes, or install a Core ML depth model."))
            }

            Section(settings.t("ذكرياتي", "My memories")) {
                if library.memories.isEmpty {
                    Text(settings.t("لا توجد ذكريات بعد.", "No memories yet.")).foregroundStyle(.secondary)
                }
                ForEach(library.memories) { memory in
                    Button {
                        opened = memory
                    } label: {
                        HStack {
                            Image(systemName: memory.isSplats ? "circle.hexagongrid.fill" : "photo.fill").foregroundStyle(Theme.gold)
                            VStack(alignment: .leading) {
                                Text(memory.title)
                                Text(memory.created, format: .dateTime.day().month().year()).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets { library.delete(library.memories[index]) }
                }
            }

            Section {
                Button(settings.t("تثبيت نموذج عمق Core ML…", "Install a Core ML depth model…"), systemImage: "cpu") {
                    importingDepthModel = true
                }
            }
            if let error {
                Text(error).foregroundStyle(.red).font(.footnote)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("ذكريات", "Memories"))
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                defer { picked = nil }
                guard let data = try? await item.loadTransferable(type: Data.self) else { return }
                do {
                    opened = try library.add(data: data, file: "photo.jpg", title: settings.t("ذكرى", "Memory"))
                } catch {
                    self.error = error.localizedDescription
                }
            }
        }
        .fileImporter(isPresented: $importingPLY, allowedContentTypes: [UTType(filenameExtension: "ply") ?? .data]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                opened = try library.add(data: data, file: "scene.ply", title: url.deletingPathExtension().lastPathComponent)
            } catch {
                self.error = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $importingDepthModel,
                      allowedContentTypes: ["mlmodel", "mlpackage"].compactMap { UTType(filenameExtension: $0) }) { result in
            guard case .success(let url) = result else { return }
            Task {
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do { try await DepthModelStore.install(from: url) } catch { self.error = error.localizedDescription }
            }
        }
        .fullScreenCover(item: $opened) { MemoryPortalView(memory: $0) }
    }
}
