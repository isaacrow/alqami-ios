import ARKit
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Notes in the room (like Adobe Aero's anchored content, for a museum): pin a note to a spot, "the inscription is on
/// the back", "start the tour here", "look up at the dome". The room is saved as an ARKit world map on this iPhone; open
/// it again in the same room and, once ARKit recognises it, every note comes back where it was. Staff can use it to
/// leave guidance for a kiosk iPad; families to leave each other clues.
struct RoomNotesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = RoomNotesModel()
    @State private var writing = false
    @State private var draft = ""

    var body: some View {
        ZStack {
            NotesContainer(model: model).arSurface()
            Image(systemName: "plus").font(.system(size: 28, weight: .light)).foregroundStyle(.white).shadow(radius: 3)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("ملاحظات في المكان", "Notes in the room")).font(.headline)
                    Text(statusText).font(.caption).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: Theme.Spacing.m) {
                Button { writing = true } label: {
                    Label(settings.t("ثبّت ملاحظة هنا", "Pin a note here"), systemImage: "note.text.badge.plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
                .controlSize(.large)
                if model.count > 0 {
                    GlassIconButton(systemImage: "trash", label: settings.t("احذف كل الملاحظات", "Delete all notes")) { model.deleteAll() }
                }
            }
            .padding(Theme.Spacing.l)
        }
        .alert(settings.t("ملاحظة", "A note"), isPresented: $writing) {
            TextField(settings.t("ماذا تريد أن تقول هنا؟", "What do you want to say here?"), text: $draft)
            Button(settings.t("ثبّت", "Pin")) {
                let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { model.pin(text) }
                draft = ""
            }
            Button(settings.t("إلغاء", "Cancel"), role: .cancel) { draft = "" }
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private var statusText: String {
        switch model.state {
        case .looking: return settings.t("تجوّل قليلاً حتى يتعرّف الهاتف على المكان.", "Move around a little while the iPhone learns the room.")
        case .relocalizing: return settings.t("وُجدت ملاحظات محفوظة لهذا المكان: انظر حولك حتى يتعرّف عليه.", "Saved notes found for this room: look around until it's recognised.")
        case .ready: return model.count == 0
            ? settings.t("ضع الصليب على مكان واضغط «ثبّت ملاحظة هنا».", "Put the cross on a spot and tap “Pin a note here”.")
            : settings.t("\(model.count) ملاحظات في هذا المكان، محفوظة على هذا الجهاز.", "\(model.count) notes in this room, saved on this iPhone.")
        }
    }
}

@Observable
final class RoomNotesModel: NSObject, ARSessionDelegate {
    enum State { case looking, relocalizing, ready }
    private(set) var state: State = .looking
    private(set) var count = 0

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var texts: [String: String] = [:]
    @ObservationIgnored private var shown: [UUID: AnchorEntity] = [:]

    private static var folder: URL {
        let support = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        let folder = support.appending(path: "RoomNotes", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
    private static var mapFile: URL { folder.appending(path: "room.worldmap") }
    private static var textFile: URL { folder.appending(path: "notes.json") }

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        config.planeDetection = [.horizontal, .vertical]
        if let data = try? Data(contentsOf: Self.textFile), let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            texts = saved
        }
        if let data = try? Data(contentsOf: Self.mapFile),
           let map = try? NSKeyedUnarchiver.unarchivedObject(ofClass: ARWorldMap.self, from: data) {
            config.initialWorldMap = map
            state = .relocalizing
        }
        view.session.delegate = self
        view.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
    }

    func stop() { view?.session.pause() }

    func pin(_ text: String) {
        guard let view else { return }
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        guard let hit = view.raycast(from: center, allowing: .estimatedPlane, alignment: .any).first else { return }
        let id = UUID()
        texts[id.uuidString] = text
        let anchor = ARAnchor(name: "note:\(id.uuidString)", transform: hit.worldTransform)
        view.session.add(anchor: anchor)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        save()
    }

    func deleteAll() {
        guard let view else { return }
        for anchor in view.session.currentFrame?.anchors ?? [] where anchor.name?.hasPrefix("note:") == true {
            view.session.remove(anchor: anchor)
        }
        shown.values.forEach { $0.removeFromParent() }
        shown = [:]
        texts = [:]
        count = 0
        try? FileManager.default.removeItem(at: Self.mapFile)
        try? FileManager.default.removeItem(at: Self.textFile)
    }

    /// The room and its notes, saved together.
    private func save() {
        if let data = try? JSONEncoder().encode(texts) { try? data.write(to: Self.textFile, options: .atomic) }
        view?.session.getCurrentWorldMap { map, _ in
            guard let map, let data = try? NSKeyedArchiver.archivedData(withRootObject: map, requiringSecureCoding: true) else { return }
            try? data.write(to: Self.mapFile, options: .atomic)
        }
    }

    // MARK: ARSessionDelegate

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        let notes = anchors.compactMap { anchor -> (UUID, String, simd_float4x4)? in
            guard let name = anchor.name, name.hasPrefix("note:") else { return nil }
            return (anchor.identifier, String(name.dropFirst(5)), anchor.transform)
        }
        guard !notes.isEmpty else { return }
        Task { @MainActor in
            for (identifier, key, transform) in notes { self.show(identifier, key: key, transform: transform) }
        }
    }

    nonisolated func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        let ready: Bool
        if case .normal = camera.trackingState { ready = true } else { ready = false }
        Task { @MainActor in
            if ready { self.state = .ready } else if self.state == .ready { self.state = .looking }
        }
    }

    private func show(_ identifier: UUID, key: String, transform: simd_float4x4) {
        guard let view, shown[identifier] == nil, let text = texts[key] else { return }
        let anchor = AnchorEntity(.anchor(identifier: identifier))
        let card = RealityToolkit.infoCard(title: text, rows: [])
        card.position = [0, 0.12, 0]
        // A pin down to the spot.
        let stem = ModelEntity(mesh: .generateBox(width: 0.003, height: 0.1, depth: 0.003), materials: [UnlitMaterial(color: .white)])
        stem.position = [0, 0.05, 0]
        anchor.addChild(stem)
        anchor.addChild(RealityToolkit.pin())
        anchor.addChild(card)
        view.scene.addAnchor(anchor)
        shown[identifier] = anchor
        count = shown.count
    }
}

private struct NotesContainer: UIViewRepresentable {
    let model: RoomNotesModel

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
