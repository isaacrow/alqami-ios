import ARKit
import Combine
import Observation
import RealityKit
import SwiftUI
import UIKit

/// The virtual museum: a whole gallery set up in your room or any open space. Plinths stand in an arc around you,
/// each holding one piece of the collection at its real size with its name; you walk between them for real.
///
/// Every piece is in reach of your hand: point at one (or look at it), pinch, and it lifts off its plinth and floats
/// in front of you; move your pinched hand to turn it and to bring it nearer or farther, and it tells its story in its
/// own voice. Pinch again to put it back. Fingers on the screen do the same. Rooms follow the collection's sections.
struct VirtualMuseumView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var model = VirtualMuseumModel()
    @State private var record: String?
    @State private var dragStart: CGSize = .zero

    var body: some View {
        ZStack {
            MuseumContainer(model: model)
                .arSurface()
                .onTapGesture(coordinateSpace: .local) { point in
                    if model.status == .aim { model.open(at: point, pieces: pieces) } else { model.tap(at: point) }
                }
                .gesture(DragGesture(minimumDistance: 14)
                    .onChanged { value in
                        let delta = CGVector(dx: (value.translation.width - dragStart.width) / 400,
                                             dy: (value.translation.height - dragStart.height) / 400)
                        dragStart = value.translation
                        model.turn(delta)
                    }
                    .onEnded { _ in dragStart = .zero })
            HandIndicator(hand: model.hands.hand)
        }
        .overlay(alignment: .top) { header }
        .overlay(alignment: .bottom) { controls }
        .overlay { if model.cameraStuck { CameraStuckBanner { model.retryCamera() } } }
        .sheet(isPresented: Binding(get: { record != nil }, set: { if !$0 { record = nil } })) {
            if let record { LensResultSheet(key: record) }
        }
        .animation(.smooth, value: model.status)
        .animation(.smooth, value: model.focused)
        .onChange(of: model.room) { _, _ in if model.status != .aim { model.rebuild(pieces: pieces) } }
        .onAppear {
            model.store = store
            model.language = settings.language
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    /// This room's pieces: a section of the collection, eight at a time.
    private var pieces: [Artifact] {
        let section = store.artifacts.filter { model.room.category == nil || $0.category == model.room.category }
        guard !section.isEmpty else { return [] }
        let start = (model.room.page * VirtualMuseumModel.perRoom) % section.count
        return Array((section + section).dropFirst(start).prefix(min(VirtualMuseumModel.perRoom, section.count)))
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(settings.t("المتحف الافتراضي", "Virtual museum")).font(.headline)
                Text(statusText).font(.caption).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel()
            Menu {
                Picker(settings.t("القاعة", "Room"), selection: Binding(get: { model.room.category ?? "" },
                                                                         set: { model.room = .init(category: $0.isEmpty ? nil : $0, page: 0) })) {
                    Text(settings.t("كل المجموعة", "The whole collection")).tag("")
                    ForEach(store.categories, id: \.0) { id, name in Text(name.text(settings.language)).tag(id) }
                }
            } label: {
                Image(systemName: "building.columns").frame(width: Theme.controlSize, height: Theme.controlSize)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel(settings.t("اختر القاعة", "Choose the room"))
            GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
        }
        .padding(.horizontal, Theme.Spacing.l)
    }

    @ViewBuilder private var controls: some View {
        VStack(spacing: Theme.Spacing.m) {
            if let artifact = model.focused.flatMap({ id in store.artifact(id: id) }) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text(artifact.title.text(settings.language)).font(.headline).foregroundStyle(Theme.gold).lineLimit(2)
                    Text(artifact.period.text(settings.language)).font(.caption).foregroundStyle(.secondary)
                    if model.lifted != nil {
                        Text(artifact.description.text(settings.language)).font(.footnote).lineLimit(4)
                    }
                    HStack(spacing: Theme.Spacing.s) {
                        Button(model.lifted == nil ? settings.t("ارفعها", "Lift it") : settings.t("أعدها", "Put it back"),
                               systemImage: model.lifted == nil ? "hand.raised" : "arrow.down.to.line") { model.toggleLift() }
                            .buttonStyle(.glassProminent)
                        GlassIconButton(systemImage: model.speaking ? "speaker.slash" : "speaker.wave.2",
                                        label: settings.t("اسمع قصتها", "Hear its story")) {
                            model.toggleVoice("\(artifact.title.text(settings.language)). \(artifact.description.text(settings.language))")
                        }
                        GlassIconButton(systemImage: "doc.text", label: settings.t("بطاقة المتحف", "Museum record")) {
                            record = LensKey.artifact(artifact.id)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if model.status == .open {
                HStack {
                    Button(settings.t("القاعة التالية", "Next room"), systemImage: "arrow.forward") {
                        model.room = .init(category: model.room.category, page: model.room.page + 1)
                    }
                    .buttonStyle(.glass)
                    Spacer()
                    GlassIconButton(systemImage: "arrow.counterclockwise", label: settings.t("أعد القاعة أمامي", "Move the room in front of me")) {
                        model.recenter()
                    }
                }
            }
        }
        .padding(Theme.Spacing.l)
    }

    private var statusText: String {
        switch model.status {
        case .aim: return settings.t("وجّه الكاميرا نحو أرض فسيحة واضغط: تُفتح القاعة حولك.", "Point at open floor and tap: the gallery opens around you.")
        case .loading(let done, let total): return settings.t("تُنصب القطع… \(done) من \(total)", "Setting out the pieces… \(done) of \(total)")
        case .open:
            return settings.t("تجوّل بين القطع. أشر إلى قطعة بيدك واقرص لترفعها، وحرّك يدك لتديرها.",
                              "Walk among the pieces. Point at one with your hand and pinch to lift it; move your hand to turn it.")
        }
    }
}

@Observable
final class VirtualMuseumModel {
    enum Status: Equatable { case aim, loading(Int, Int), open }
    struct Room: Equatable { var category: String?; var page: Int }

    static let perRoom = 8

    private(set) var status: Status = .aim
    var room = Room(category: nil, page: 0)
    /// The piece the visitor is pointing at or looking at.
    private(set) var focused: String?
    /// The piece floating in front of the visitor.
    private(set) var lifted: String?
    private(set) var speaking = false
    private(set) var cameraStuck = false
    private(set) var backdrop: UIImage?
    let hands = HandGestures()

    private struct Station {
        let id: String
        let root: Entity
        let piece: ModelEntity
        let ring: Entity
        var home: Transform
    }

    @ObservationIgnored var store: ArtifactStore?
    @ObservationIgnored var language: AppLanguage = .ar
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private var stations: [Station] = []
    @ObservationIgnored private var update: (any Cancellable)?
    @ObservationIgnored private let handDelegate = HandSessionDelegate()
    @ObservationIgnored private var buildTask: Task<Void, Never>?

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        self.config = config
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
        // The camera picture drawn by the app itself (RealityKit's own camera background stays black on some iPhones).
        view.environment.background = .color(.clear)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.layer.isOpaque = false
        handDelegate.onCamera = { [weak self] picture in self?.backdrop = UIImage(cgImage: picture) }
        handDelegate.onHand = { [weak self] reading in self?.hands.handle(reading) }
        handDelegate.attach(to: view.session)
        hands.onDrag = { [weak self] delta in self?.turn(CGVector(dx: delta.dx, dy: delta.dy)) }
        hands.onTap = { [weak self] in self?.toggleLift() }
        let sun = AnchorEntity(world: .zero)
        sun.addChild(RealityToolkit.makeSun(hour: 14))
        view.scene.addAnchor(sun)
        update = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in self?.everyFrame(Float(event.deltaTime)) }
    }

    func retryCamera() {
        guard let view, let config else { return }
        cameraStuck = false
        ARCameraWatchdog.restart(view.session, with: config)
    }

    func stop() {
        buildTask?.cancel()
        update?.cancel()
        handDelegate.backdrop.isOn = false
        stations.forEach { $0.piece.stopAllAudio() }
        view?.session.pause()
    }

    // MARK: Setting out the gallery

    func open(at point: CGPoint, pieces: [Artifact]) {
        guard let view, let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        let anchor = AnchorEntity(world: hit.worldTransform)
        let camera = view.cameraTransform.translation
        let here = anchor.position(relativeTo: nil)
        anchor.orientation = simd_quatf(angle: atan2(camera.x - here.x, camera.z - here.z), axis: [0, 1, 0])
        view.scene.addAnchor(anchor)
        self.anchor = anchor
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        rebuild(pieces: pieces)
    }

    /// Moves the whole gallery to the floor in front of the visitor, facing them.
    func recenter() {
        guard let view, let anchor else { return }
        let camera = view.cameraTransform
        let back = camera.matrix.columns.2
        let yaw = atan2(back.x, back.z)
        var spot = camera.translation + SIMD3(-sin(yaw), 0, -cos(yaw)) * 0.8
        spot.y = anchor.position(relativeTo: nil).y
        anchor.move(to: Transform(scale: .one, rotation: simd_quatf(angle: yaw, axis: [0, 1, 0]), translation: spot),
                    relativeTo: nil, duration: 0.6, timingFunction: .easeInOut)
    }

    func rebuild(pieces: [Artifact]) {
        guard let anchor else { return }
        buildTask?.cancel()
        stations.forEach { $0.root.removeFromParent() }
        stations = []
        focused = nil
        lifted = nil
        anchor.children.removeAll()
        anchor.addChild(Self.floor())
        status = .loading(0, pieces.count)
        buildTask = Task { [weak self] in
            guard let self else { return }
            for (index, artifact) in pieces.enumerated() {
                if Task.isCancelled { return }
                if let store, let station = await Self.station(for: artifact, index: index, of: pieces.count, store: store, language: language) {
                    anchor.addChild(station.root)
                    stations.append(station)
                    if !AccessibilityPrefs.comfort { Self.rise(station.root) }
                }
                status = .loading(index + 1, pieces.count)
            }
            status = .open
            AccessibilityPrefs.describe(ar: "القاعة مفتوحة حولك. تجوّل بين القطع.", en: "The gallery is open around you. Walk among the pieces.")
        }
    }

    /// A plinth on an arc in front of the visitor, the piece on it at real size, and its name.
    private static func station(for artifact: Artifact, index: Int, of count: Int, store: ArtifactStore,
                                language: AppLanguage) async -> Station? {
        guard let url = try? await store.localModel(for: artifact), let entity = try? await Entity(contentsOf: url) else { return nil }
        let root = Entity()
        root.name = artifact.id
        // An arc of 200° and 2.4 m radius, opening toward the visitor (the anchor's +z).
        let spread = Float.pi * 1.1
        let angle = count > 1 ? -spread / 2 + spread * Float(index) / Float(count - 1) : 0
        let radius: Float = 2.4
        root.position = [sin(angle) * radius, 0, -cos(angle) * radius + 0.6]
        root.orientation = simd_quatf(angle: -angle, axis: [0, 1, 0]) // faces the middle

        let real = artifact.realSizeMeters
        let big = (real ?? 0) > 1.1
        let plinthHeight: Float = big ? 0.06 : 0.9
        var stone = PhysicallyBasedMaterial()
        stone.baseColor = .init(tint: UIColor(red: 0.78, green: 0.74, blue: 0.67, alpha: 1))
        stone.roughness = 0.55
        stone.clearcoat = 0.3
        let plinth = ModelEntity(mesh: .generateBox(width: 0.5, height: plinthHeight, depth: 0.5, cornerRadius: 0.012), materials: [stone])
        plinth.position.y = plinthHeight / 2
        root.addChild(plinth)
        var dark = PhysicallyBasedMaterial()
        dark.baseColor = .init(tint: UIColor(red: 0.16, green: 0.12, blue: 0.09, alpha: 1))
        dark.roughness = 0.4
        let foot = ModelEntity(mesh: .generateBox(width: 0.58, height: 0.06, depth: 0.58, cornerRadius: 0.01), materials: [dark])
        foot.position.y = 0.03
        root.addChild(foot)
        var gold = PhysicallyBasedMaterial()
        gold.baseColor = .init(tint: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))
        gold.metallic = 1.0
        gold.roughness = 0.25
        let cap = ModelEntity(mesh: .generateBox(width: 0.54, height: 0.018, depth: 0.54, cornerRadius: 0.006), materials: [gold])
        cap.position.y = plinthHeight - 0.009
        root.addChild(cap)
        let plate = ModelEntity(mesh: .generatePlane(width: 0.44, height: 0.09, cornerRadius: 0.01), materials: [dark])
        plate.position = [0, max(plinthHeight - 0.12, 0.08), 0.2505]
        root.addChild(plate)
        // A soft shadow round the plinth's foot.
        RealityToolkit.addContactShadow(to: root)

        let sizing: RealityToolkit.Sizing = real.map { .largest(min($0, 3)) } ?? .fit(0.4)
        let piece = RealityToolkit.holder(for: entity, sizing: sizing)
        piece.position.y = plinthHeight
        piece.generateCollisionShapes(recursive: true)
        RealityToolkit.castShadows(piece)
        RealityToolkit.addContactShadow(to: piece)
        root.addChild(piece)

        // A gold ring that lights up while the piece is in focus.
        let ring = ModelEntity(mesh: .generateBox(width: 0.6, height: 0.012, depth: 0.6, cornerRadius: 0.006),
                               materials: [UnlitMaterial(color: UIColor(red: 0.95, green: 0.78, blue: 0.4, alpha: 1))])
        ring.position.y = plinthHeight + 0.004
        ring.isEnabled = false
        root.addChild(ring)

        // Its name on a small label in front, in the visitor's language.
        let title = artifact.title.text(language)
        let text = ModelEntity(mesh: .generateText(String(title.prefix(34)), extrusionDepth: 0.001,
                                                   font: .systemFont(ofSize: 0.035, weight: .semibold),
                                                   containerFrame: CGRect(x: -0.21, y: -0.04, width: 0.42, height: 0.08),
                                                   alignment: .center, lineBreakMode: .byTruncatingTail),
                               materials: [UnlitMaterial(color: UIColor(red: 0.95, green: 0.8, blue: 0.48, alpha: 1))])
        text.position = [0, max(plinthHeight - 0.12, 0.08), 0.2515]
        root.addChild(text)
        return Station(id: artifact.id, root: root, piece: piece, ring: ring, home: piece.transform)
    }

    private static func floor() -> Entity {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: UIColor(red: 0.18, green: 0.13, blue: 0.08, alpha: 1))
        material.roughness = 0.9
        material.blending = .transparent(opacity: 0.3)
        let floor = ModelEntity(mesh: .generatePlane(width: 6, depth: 4.4, cornerRadius: 0.4), materials: [material])
        floor.position = [0, 0.002, -1.2]
        return floor
    }

    private static func rise(_ entity: Entity) {
        let end = entity.transform
        var start = end
        start.scale = SIMD3(repeating: 0.01)
        entity.transform = start
        entity.move(to: end, relativeTo: entity.parent, duration: 0.6, timingFunction: .easeOut)
    }

    // MARK: Hands and fingers

    /// A finger on a piece focuses it, or lifts it if it's already in focus.
    func tap(at point: CGPoint) {
        guard let view, let hit = view.entity(at: point), let station = station(containing: hit) else { return }
        if focused == station.id { toggleLift() } else { setFocus(station.id) }
    }

    /// Pinch-drag or finger-drag: sideways turns the piece, up and down brings a lifted piece nearer or farther
    /// (or, on its plinth, makes it bigger or smaller).
    func turn(_ delta: CGVector) {
        guard let id = lifted ?? focused, let station = stations.first(where: { $0.id == id }) else { return }
        station.piece.orientation = simd_quatf(angle: Float(delta.dx) * 5, axis: [0, 1, 0]) * station.piece.orientation
        if lifted != nil, let view {
            let toCamera = normalize(view.cameraTransform.translation - station.piece.position(relativeTo: nil))
            station.piece.setPosition(station.piece.position(relativeTo: nil) + toCamera * Float(delta.dy) * 1.5, relativeTo: nil)
        } else {
            let factor = Float(max(0.6, min(1.4, 1 - delta.dy * 2)))
            station.piece.scale = simd_clamp(station.piece.scale * factor, station.home.scale * 0.3, station.home.scale * 3)
        }
    }

    /// Lifts the focused piece off its plinth to float in front of the visitor, or puts it back.
    func toggleLift() {
        if let id = lifted, let station = stations.first(where: { $0.id == id }) {
            station.piece.move(to: station.home, relativeTo: station.root, duration: 0.7, timingFunction: .easeInOut)
            station.piece.stopAllAudio()
            speaking = false
            lifted = nil
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            return
        }
        guard let view, let id = focused, let station = stations.first(where: { $0.id == id }) else { return }
        let camera = view.cameraTransform
        let back = camera.matrix.columns.2
        let forward = -SIMD3(back.x, back.y, back.z)
        let target = camera.translation + forward * 0.6 + SIMD3(0, -0.05, 0)
        let size = max(station.piece.visualBounds(relativeTo: nil).extents.max(), 0.01)
        let scale = station.piece.scale(relativeTo: nil) * (0.32 / size)
        let yaw = atan2(back.x, back.z)
        station.piece.move(to: Transform(scale: scale, rotation: simd_quatf(angle: yaw, axis: [0, 1, 0]), translation: target),
                           relativeTo: nil, duration: 0.8, timingFunction: .easeInOut)
        lifted = id
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        AccessibilityPrefs.describe(ar: "رفعت القطعة أمامك.", en: "The piece is floating in front of you.")
    }

    func toggleVoice(_ text: String) {
        guard let id = lifted ?? focused, let station = stations.first(where: { $0.id == id }) else { return }
        if speaking {
            station.piece.stopAllAudio()
            speaking = false
            return
        }
        speaking = true
        Task { [weak self] in
            guard let url = await SpatialVoice.render(String(text.prefix(700))),
                  let resource = try? AudioFileResource.load(contentsOf: url, inputMode: .spatial) else {
                self?.speaking = false
                return
            }
            station.piece.components.set(SpatialAudioComponent())
            let playback = station.piece.playAudio(resource)
            playback.completionHandler = { [weak self] in Task { @MainActor in self?.speaking = false } }
        }
    }

    private func setFocus(_ id: String?) {
        guard id != focused else { return }
        if let speakingStation = stations.first(where: { $0.id == focused }), speaking, lifted == nil {
            speakingStation.piece.stopAllAudio()
            speaking = false
        }
        focused = id
        for station in stations { station.ring.isEnabled = station.id == id }
        if id != nil { UISelectionFeedbackGenerator().selectionChanged() }
    }

    private func station(containing entity: Entity) -> Station? {
        var current: Entity? = entity
        while let node = current {
            if let station = stations.first(where: { $0.root === node }) { return station }
            current = node.parent
        }
        return nil
    }

    // MARK: Every frame

    /// Focus follows the visitor's pinching hand when it's in view, else the middle of the screen; a lifted piece
    /// turns slowly on its own.
    private func everyFrame(_ delta: Float) {
        guard let view, status == .open, lifted == nil else {
            if let id = lifted, let station = stations.first(where: { $0.id == id }), !AccessibilityPrefs.comfort, hands.hand?.pinched != true {
                station.piece.orientation = simd_quatf(angle: delta * 0.35, axis: [0, 1, 0]) * station.piece.orientation
            }
            return
        }
        let size = view.bounds.size
        let aim = hands.hand.map { CGPoint(x: $0.point.x * size.width, y: $0.point.y * size.height) }
            ?? CGPoint(x: size.width / 2, y: size.height / 2)
        var best: (id: String, distance: CGFloat)?
        let camera = view.cameraTransform.translation
        for station in stations {
            let center = station.piece.visualBounds(relativeTo: nil).center
            guard simd_distance(center, camera) < 5, let screen = view.project(center) else { continue }
            let distance = hypot(screen.x - aim.x, screen.y - aim.y)
            if distance < 110, distance < (best?.distance ?? .infinity) { best = (station.id, distance) }
        }
        setFocus(best?.id)
    }
}

private struct MuseumContainer: UIViewRepresentable {
    let model: VirtualMuseumModel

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
