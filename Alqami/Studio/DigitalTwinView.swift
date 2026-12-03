import RealityKit
import RoomPlan
import SwiftUI
import UIKit

/// The gallery's digital twin: walk round a hall with a LiDAR iPhone and Apple's RoomPlan builds a measured 3D
/// model of it (walls, doors, windows, cases). The collection is then set out inside it on plinths along the walls,
/// and anyone can visit the twin from anywhere as a dollhouse to turn and zoom, or share it as a USDZ file.
struct DigitalTwinView: View {
    @Environment(AppSettings.self) private var settings
    @State private var twins: [Twin] = TwinStore.all()
    @State private var scanning = false

    var body: some View {
        List {
            Section {
                Button {
                    scanning = true
                } label: {
                    Label(settings.t("امسح قاعة", "Scan a hall"), systemImage: "camera.viewfinder")
                }
                .disabled(!RoomCaptureSession.isSupported)
            } footer: {
                Text(RoomCaptureSession.isSupported
                     ? settings.t("تجوّل ببطء في القاعة ووجّه الهاتف إلى الجدران والأبواب والخزائن. يبني RoomPlan نموذجاً مقاساً لها.",
                                  "Walk slowly round the hall, pointing at walls, doors and cases. RoomPlan builds a measured model of it.")
                     : settings.t("يحتاج iPhone أو iPad مع LiDAR (طرازات Pro).", "Needs an iPhone or iPad with LiDAR (Pro models)."))
            }
            if !twins.isEmpty {
                Section(settings.t("القاعات المحفوظة", "Saved halls")) {
                    ForEach(twins) { twin in
                        NavigationLink {
                            TwinVisitView(twin: twin)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(twin.name).font(.headline)
                                Text(settings.t("\(twin.walls.count) جدران · \(twin.date.formatted(date: .abbreviated, time: .shortened))",
                                                "\(twin.walls.count) walls · \(twin.date.formatted(date: .abbreviated, time: .shortened))"))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets { TwinStore.delete(twins[index]) }
                        twins = TwinStore.all()
                    }
                }
            }
        }
        .navigationTitle(settings.t("التوأم الرقمي للقاعة", "The hall's digital twin"))
        .fullScreenCover(isPresented: $scanning, onDismiss: { twins = TwinStore.all() }) { RoomScanView() }
    }
}

// MARK: Saved twins

nonisolated struct Twin: Codable, Identifiable, Hashable, Sendable {
    struct Wall: Codable, Hashable, Sendable {
        /// Column-major 4×4.
        let transform: [Float]
        let width: Float
        let height: Float
    }

    let id: UUID
    let name: String
    let date: Date
    let walls: [Wall]
    var file: URL { TwinStore.folder.appending(path: "\(id.uuidString).usdz") }
}

nonisolated enum TwinStore {
    static var folder: URL {
        let support = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        let folder = support.appending(path: "Twins", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static func all() -> [Twin] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(Twin.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date > $1.date }
    }

    static func save(_ twin: Twin) {
        if let data = try? JSONEncoder().encode(twin) {
            try? data.write(to: folder.appending(path: "\(twin.id.uuidString).json"), options: .atomic)
        }
    }

    static func delete(_ twin: Twin) {
        try? FileManager.default.removeItem(at: twin.file)
        try? FileManager.default.removeItem(at: folder.appending(path: "\(twin.id.uuidString).json"))
    }
}

// MARK: Scanning

struct RoomScanView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var finishing = false
    @State private var stopRequest = 0

    var body: some View {
        RoomCaptureContainer(stopRequest: stopRequest) { room in
            save(room)
            dismiss()
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            HStack {
                Text(settings.t("امسح القاعة", "Scan the hall")).font(.headline).glassPanel()
                Spacer()
                GlassIconButton(systemImage: "xmark", label: settings.t("إلغاء", "Cancel")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            Button {
                finishing = true
                stopRequest += 1
            } label: {
                Label(finishing ? settings.t("يبني النموذج…", "Building the model…") : settings.t("انتهيت", "Done"), systemImage: "checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent).foregroundStyle(.black)
            .controlSize(.large)
            .disabled(finishing)
            .padding(Theme.Spacing.l)
        }
        .statusBarHidden()
    }

    private func save(_ room: CapturedRoom) {
        let id = UUID()
        let walls = room.walls.map { wall in
            let m = wall.transform
            return Twin.Wall(transform: [m.columns.0, m.columns.1, m.columns.2, m.columns.3].flatMap { [$0.x, $0.y, $0.z, $0.w] },
                             width: wall.dimensions.x, height: wall.dimensions.y)
        }
        let name = settings.t("قاعة", "Hall") + " " + Date.now.formatted(date: .abbreviated, time: .shortened)
        let twin = Twin(id: id, name: name, date: .now, walls: walls)
        do {
            try room.export(to: twin.file, exportOptions: .parametric)
            TwinStore.save(twin)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}

private struct RoomCaptureContainer: UIViewRepresentable {
    let stopRequest: Int
    let onFinished: (CapturedRoom) -> Void

    func makeUIView(context: Context) -> RoomCaptureView {
        let view = RoomCaptureView(frame: .zero)
        view.delegate = context.coordinator
        view.captureSession.run(configuration: RoomCaptureSession.Configuration())
        return view
    }

    func updateUIView(_ view: RoomCaptureView, context: Context) {
        if stopRequest != context.coordinator.stops {
            context.coordinator.stops = stopRequest
            view.captureSession.stop()
        }
    }

    static func dismantleUIView(_ view: RoomCaptureView, coordinator: RoomCaptureCoordinator) {
        view.captureSession.stop()
    }

    func makeCoordinator() -> RoomCaptureCoordinator { RoomCaptureCoordinator(onFinished: onFinished) }
}

/// RoomPlan's delegate. Top-level with a fixed Objective-C name, because its protocol inherits NSCoding.
@objc(AlqamiRoomCaptureCoordinator)
final class RoomCaptureCoordinator: NSObject, RoomCaptureViewDelegate {
    let onFinished: (CapturedRoom) -> Void
    var stops = 0

    init(onFinished: @escaping (CapturedRoom) -> Void) {
        self.onFinished = onFinished
        super.init()
    }

    required init?(coder: NSCoder) { nil }
    func encode(with coder: NSCoder) {}

    func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: (any Error)?) -> Bool { true }

    func captureView(didPresent processedResult: CapturedRoom, error: (any Error)?) {
        onFinished(processedResult)
    }
}

// MARK: Visiting

/// The twin as a dollhouse: the scanned hall, with pieces of the collection on plinths along its walls.
struct TwinVisitView: View {
    let twin: Twin
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var stage: Entity?

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.1), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            if let stage {
                OrbitViewer(stage: stage).ignoresSafeArea()
            } else {
                ProgressView(settings.t("يجهّز القاعة…", "Setting out the hall…")).tint(.white)
            }
        }
        .navigationTitle(twin.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: twin.file) { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel(settings.t("شارك القاعة (USDZ)", "Share the hall (USDZ)"))
            }
        }
        .task { stage = await build() }
    }

    private func build() async -> Entity? {
        guard let room = try? await Entity(contentsOf: twin.file) else { return nil }
        let content = Entity()
        content.addChild(room)
        // The scan's walls are plain grey in RealityKit; light them softly.
        let light = DirectionalLight()
        light.light.intensity = 2_500
        light.look(at: .zero, from: [2, 4, 3], relativeTo: nil)
        content.addChild(light)

        // One piece in front of each wall, facing into the room.
        let pieces = store.artifacts.filter { store.lensReady.contains($0.id) }.shuffled()
        for (index, wall) in twin.walls.prefix(10).enumerated() where index < pieces.count {
            let t = wall.transform
            guard t.count == 16 else { continue }
            let matrix = simd_float4x4(SIMD4(t[0], t[1], t[2], t[3]), SIMD4(t[4], t[5], t[6], t[7]),
                                       SIMD4(t[8], t[9], t[10], t[11]), SIMD4(t[12], t[13], t[14], t[15]))
            let center = SIMD3(matrix.columns.3.x, matrix.columns.3.y, matrix.columns.3.z)
            let normal = normalize(SIMD3(matrix.columns.2.x, 0, matrix.columns.2.z) + 0.0001)
            let floorY = center.y - wall.height / 2
            guard let url = try? await store.localModel(for: pieces[index]), let model = try? await Entity(contentsOf: url) else { continue }
            let holder = RealityToolkit.holder(for: model, sizing: pieces[index].realSizeMeters.map { .largest(min($0, 0.6)) } ?? .fit(0.35))
            var stone = PhysicallyBasedMaterial()
            stone.baseColor = .init(tint: UIColor(white: 0.85, alpha: 1))
            stone.roughness = 0.6
            let plinth = ModelEntity(mesh: .generateBox(width: 0.45, height: 0.9, depth: 0.45, cornerRadius: 0.01), materials: [stone])
            // Inward from the wall: try both sides of the wall's plane and keep the one nearer the room's middle later.
            let spot = center + normal * 0.6
            plinth.position = [spot.x, floorY + 0.45, spot.z]
            holder.position = [spot.x, floorY + 0.9, spot.z]
            content.addChild(plinth)
            content.addChild(holder)
        }
        // Fit the whole hall to the orbit camera.
        let bounds = content.visualBounds(relativeTo: nil)
        let scale = 3.4 / max(bounds.extents.x, bounds.extents.y, bounds.extents.z, 0.001)
        let stage = Entity()
        content.scale = SIMD3(repeating: scale)
        content.position = -bounds.center * scale
        stage.addChild(content)
        return stage
    }
}
