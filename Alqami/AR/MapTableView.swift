import ARKit
import Combine
import MapKit
import Observation
import RealityKit
import SwiftUI
import UIKit

/// The map on the table: a real map laid on a table or the floor in AR, Iraq from satellite imagery or the museum's
/// floor plan, with 3D miniatures standing where they really are: the monuments at their latitude and longitude,
/// the collection in its galleries. Point the phone at one, or lean in close to it, and its record rises over it.
struct MapTableView: View {
    enum Kind: String, CaseIterable, Identifiable {
        case iraq, museum
        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @State private var model = MapTableModel()
    @State private var kind: Kind = .iraq
    @State private var opened: MapTableModel.Item?

    var body: some View {
        ZStack {
            MapTableContainer(model: model)
                .arSurface()
                .onTapGesture { if let focus = model.focus { opened = focus } }
            if model.placed {
                // The pointer: whatever is under it lights up.
                Circle()
                    .strokeBorder(.white.opacity(model.focus == nil ? 0.5 : 1), lineWidth: model.focus == nil ? 1.5 : 3)
                    .frame(width: model.focus == nil ? 34 : 46, height: model.focus == nil ? 34 : 46)
                    .shadow(radius: 3)
                    .animation(.snappy, value: model.focus)
                    .allowsHitTesting(false)
            } else {
                Image(systemName: "plus").font(.system(size: 30, weight: .light)).foregroundStyle(.white).shadow(radius: 3)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            VStack(spacing: Theme.Spacing.s) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(settings.t("الخريطة على الطاولة", "The map on the table")).font(.headline)
                        Text(hint).font(.caption)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassPanel()
                    GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
                }
                Picker(settings.t("الخريطة", "Map"), selection: $kind) {
                    Text(settings.t("العراق", "Iraq")).tag(Kind.iraq)
                    Text(settings.t("المتحف", "The museum")).tag(Kind.museum)
                }
                .pickerStyle(.segmented)
                .glassPanel()
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                if let focus = model.focus {
                    Button { opened = focus } label: {
                        HStack(spacing: Theme.Spacing.m) {
                            Image(systemName: focus.systemImage).font(.title2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(focus.title).font(.headline).lineLimit(1)
                                if let subtitle = focus.subtitle { Text(subtitle).font(.caption).lineLimit(2).foregroundStyle(.secondary) }
                            }
                            Spacer(minLength: 0)
                            if focus.opens { Image(systemName: "chevron.forward").foregroundStyle(.secondary) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .glassPanel()
                    .id(focus.id)
                    .transition(.opacity)
                }
                HStack(spacing: Theme.Spacing.m) {
                    if model.placed {
                        GlassIconButton(systemImage: "arrow.counterclockwise", label: settings.t("ضعها في مكان آخر", "Place it again")) { model.remove() }
                        if model.loading > 0 {
                            Label(settings.t("يجهّز \(model.loading) نموذجاً…", "Bringing \(model.loading) models…"), systemImage: "cube.transparent")
                                .font(.caption).glassPanel()
                        }
                    } else {
                        Button {
                            place()
                        } label: {
                            Label(settings.t("ضع الخريطة هنا", "Place the map here"), systemImage: "map").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                        .controlSize(.large)
                        .disabled(model.building)
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .animation(.snappy, value: model.focus)
        }
        .onChange(of: kind) {
            if model.placed { model.remove(); place() }
        }
        .sheet(item: $opened) { item in
            NavigationStack {
                switch item.target {
                case .artifact(let id):
                    if let artifact = artifacts.artifact(id: id) { ArtifactDetailView(artifact: artifact) }
                case .monument(let id):
                    if let monument = monuments.monuments.first(where: { $0.id == id }) { MonumentDetailView(monument: monument) }
                case .room:
                    EmptyView()
                }
            }
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private var hint: String {
        if !model.placed {
            return model.building ? settings.t("يرسم الخريطة…", "Drawing the map…")
                : settings.t("وجّه الصليب إلى طاولة أو إلى الأرض واضغط «ضع الخريطة».", "Aim the cross at a table or the floor and tap Place.")
        }
        return settings.t("وجّه الدائرة إلى نموذج أو اقترب منه لترى سجله. اسحب الخريطة لتحريكها، وأدرها وكبّرها بإصبعين.",
                          "Aim the circle at a model, or lean in close, to see its record. Drag the map to move it; twist and pinch to turn and resize it.")
    }

    private func place() {
        Task {
            switch kind {
            case .iraq: await model.placeIraq(monuments.monuments, language: settings.language) { monument in try await monuments.localModel(monument) }
            case .museum: await model.placeMuseum(FloorPlan.load(), artifacts: artifacts, language: settings.language)
            }
        }
    }
}

@Observable
final class MapTableModel {
    struct Item: Identifiable, Hashable {
        enum Target: Hashable {
            case artifact(String), monument(String), room
        }

        let id: String
        let title: String
        let subtitle: String?
        let rows: [String]
        let systemImage: String
        let target: Target
        var opens: Bool { target != .room }
    }

    private(set) var placed = false
    private(set) var building = false
    private(set) var focus: Item?
    /// Miniatures still on their way.
    private(set) var loading = 0

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private var table: ModelEntity?
    /// Each item's spot on the map: the node its miniature stands on.
    @ObservationIgnored private var nodes: [(item: Item, node: Entity)] = []
    @ObservationIgnored private var card: Entity?
    @ObservationIgnored private var updates: Cancellable?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var gestures: [EntityGestureRecognizer] = []
    /// What's under the circle now, and since when (the record changes only once it stays there).
    @ObservationIgnored private var candidate: (id: String?, since: Date)?

    /// How wide the map is on the table, in metres.
    static let size: Float = 1.1

    func start(in view: ARView) {
        self.view = view
        // North is real north: with heading, ARKit's -z points north, and the map's top is its -z edge.
        let config = RealityToolkit.worldTracking(for: view, heading: true)
        config.planeDetection = [.horizontal]
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) { config.sceneReconstruction = .mesh }
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.track() }
    }

    func stop() {
        updates?.cancel()
        view?.session.pause()
    }

    func remove() {
        generation += 1
        for gesture in gestures { view?.removeGestureRecognizer(gesture) }
        gestures = []
        anchor?.removeFromParent()
        anchor = nil
        table = nil
        nodes = []
        card = nil
        focus = nil
        placed = false
        loading = 0
    }

    // MARK: Placing

    /// Where the cross meets a table or the floor.
    private func spot() -> simd_float4x4? {
        guard let view else { return nil }
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        let hit = view.raycast(from: center, allowing: .existingPlaneGeometry, alignment: .horizontal).first
            ?? view.raycast(from: center, allowing: .estimatedPlane, alignment: .horizontal).first
        return hit?.worldTransform
    }

    /// The table itself: a thin dark slab with the map's picture on top. Drag, twist and pinch move it.
    private func makeTable(width: Float, depth: Float, picture: CGImage?) async -> ModelEntity {
        var slabMaterial = PhysicallyBasedMaterial()
        slabMaterial.baseColor = .init(tint: UIColor(white: 0.08, alpha: 1))
        slabMaterial.roughness = 0.4
        let slab = ModelEntity(mesh: .generateBox(width: width + 0.03, height: 0.012, depth: depth + 0.03, cornerRadius: 0.004),
                               materials: [slabMaterial])
        slab.position.y = 0.006
        slab.generateCollisionShapes(recursive: false)

        let surface: ModelEntity
        if let picture, let texture = try? await TextureResource(image: picture, options: .init(semantic: .color)) {
            var material = UnlitMaterial()
            material.color = .init(tint: .white, texture: .init(texture))
            surface = ModelEntity(mesh: .generatePlane(width: width, depth: depth), materials: [material])
        } else {
            surface = ModelEntity(mesh: .generatePlane(width: width, depth: depth), materials: [UnlitMaterial(color: UIColor(white: 0.14, alpha: 1))])
        }
        surface.position.y = 0.0062
        slab.addChild(surface)
        return slab
    }

    private func put(_ table: ModelEntity, at transform: simd_float4x4, turn: Float = 0) {
        guard let view else { return }
        let position = SIMD3(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
        let anchor = AnchorEntity(world: position)
        table.orientation = simd_quatf(angle: turn, axis: [0, 1, 0])
        anchor.addChild(table)
        view.scene.addAnchor(anchor)
        gestures = view.installGestures([.translation, .rotation, .scale], for: table)
        self.anchor = anchor
        self.table = table
        // Unfolding onto the table.
        var start = table.transform
        start.scale = SIMD3(0.05, 1, 0.05)
        let end = table.transform
        table.transform = start
        table.move(to: end, relativeTo: anchor, duration: 0.6, timingFunction: .easeOut)
        placed = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// A spot on the map that can hold a miniature, with a small glowing marker under it.
    private func addNode(_ item: Item, at position: SIMD3<Float>, on table: Entity) -> Entity {
        let node = Entity()
        node.position = position
        var glow = UnlitMaterial(color: .white)
        glow.blending = .transparent(opacity: 0.9)
        let marker = ModelEntity(mesh: .generateCylinder(height: 0.002, radius: 0.005), materials: [glow])
        marker.name = "marker"
        node.addChild(marker)
        table.addChild(node)
        nodes.append((item, node))
        return node
    }

    // MARK: Iraq

    func placeIraq(_ monuments: [Monument], language: AppLanguage, model: @escaping (Monument) async throws -> URL) async {
        guard let where_ = spot(), !building else { return }
        building = true
        defer { building = false }
        let mine = generation

        // Satellite imagery of the whole country (Apple Maps); the monuments placed through the snapshot's own projection.
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 33.25, longitude: 43.75),
                                            span: MKCoordinateSpan(latitudeDelta: 8.9, longitudeDelta: 10.6))
        options.size = CGSize(width: 1400, height: 1400)
        options.traitCollection = UITraitCollection(displayScale: 2)
        options.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .flat)
        let snapshot = try? await MKMapSnapshotter(options: options).start()
        guard mine == generation else { return }

        let side = Self.size
        let table = await makeTable(width: side, depth: side, picture: snapshot?.image.cgImage)
        guard mine == generation else { return }
        put(table, at: where_)

        // Each monument where it really is; its miniature's height grows with the real one's.
        var queue: [(Monument, Entity)] = []
        for monument in monuments {
            let point: CGPoint
            if let snapshot {
                point = snapshot.point(for: CLLocationCoordinate2D(latitude: monument.latitude, longitude: monument.longitude))
            } else {
                point = CGPoint(x: (monument.longitude - 38.45) / 10.6 * 1400, y: (37.7 - monument.latitude) / 8.9 * 1400)
            }
            guard (0...1400).contains(point.x), (0...1400).contains(point.y) else { continue }
            let position = SIMD3(Float(point.x / 1400 - 0.5) * side, 0.0065, Float(point.y / 1400 - 0.5) * side)
            var rows: [String] = []
            if let summary = monument.summary(language) { rows.append(String(summary.prefix(140))) }
            rows.append((language == .ar ? "الارتفاع" : "Height") + ": \(Int(monument.realHeight)) " + (language == .ar ? "م" : "m"))
            if monument.isWorldHeritage { rows.append(language == .ar ? "موقع تراث عالمي (يونسكو)" : "UNESCO World Heritage Site") }
            let item = Item(id: "monument:\(monument.id)", title: monument.name(language),
                            subtitle: monument.summary(language).map { String($0.prefix(110)) }, rows: rows,
                            systemImage: "building.columns", target: .monument(monument.id))
            queue.append((monument, addNode(item, at: position, on: table)))
        }

        // One model per neighbourhood: where monuments crowd together (Samarra, Mosul, Karbala, Najaf), the tallest
        // stands and the rest keep their glowing marker, each still showing its record when aimed at.
        var standing: [SIMD3<Float>] = []
        queue = queue.filter { _, node in
            guard standing.allSatisfy({ simd_distance($0, node.position) > 0.07 }) else { return false }
            standing.append(node.position)
            return true
        }
        // The miniatures arrive one by one, tallest first.
        loading = queue.count
        for (monument, node) in queue {
            guard mine == generation else { return }
            defer { loading = max(0, loading - 1) }
            guard let url = try? await model(monument), let entity = try? await Entity(contentsOf: url), mine == generation else { continue }
            // Small enough not to cover the map: 2.5 to 4.5 cm across at most.
            let size = min(0.045, max(0.025, 0.025 + 0.02 * log10(max(monument.realHeight, 1)) / log10(150)))
            let holder = RealityToolkit.holder(for: entity, sizing: .fit(Double(size)))
            Self.rise(holder, into: node)
        }
    }

    // MARK: The museum

    func placeMuseum(_ plan: FloorPlan?, artifacts: ArtifactStore, language: AppLanguage) async {
        guard let where_ = spot(), !building, let floor = plan?.floors.first else { return }
        building = true
        defer { building = false }
        let mine = generation

        let scale = Self.size / Float(max(floor.width, floor.height))
        let width = Float(floor.width) * scale
        let depth = Float(floor.height) * scale
        let table = await makeTable(width: width, depth: depth, picture: nil)
        guard mine == generation else { return }
        // The plan's top edge faces the compass direction the museum gave.
        put(table, at: where_, turn: -Float((floor.northDegrees ?? 0) * .pi / 180))

        var queue: [(Artifact, Entity, Float)] = []
        for room in floor.rooms {
            let w = Float(room.w) * scale, d = Float(room.h) * scale
            let center = SIMD3(Float(room.x + room.w / 2) * scale - width / 2, 0, Float(room.y + room.h / 2) * scale - depth / 2)
            // The room as a raised tile in its colour, a gallery a little higher.
            let tall: Float = room.kind == "gallery" ? 0.012 : 0.006
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: Self.color(room.kind))
            material.roughness = 0.7
            let tile = ModelEntity(mesh: .generateBox(width: max(w - 0.004, 0.004), height: tall, depth: max(d - 0.004, 0.004), cornerRadius: 0.0015),
                                   materials: [material])
            tile.position = center + [0, 0.0065 + tall / 2, 0]
            table.addChild(tile)

            let held = room.prefixes.map { prefixes in artifacts.artifacts.filter { a in prefixes.contains { a.id.hasPrefix($0) } } } ?? []
            let label = RealityToolkit.label(room.name.text(language))
            label.position = center + [0, 0.0065 + tall + (held.isEmpty ? 0.015 : 0.075), 0]
            label.scale = SIMD3(repeating: 0.8)
            table.addChild(label)

            var rows = [language == .ar ? "قاعة" : Self.kindName(room.kind)]
            if !held.isEmpty { rows.append((language == .ar ? "فيها" : "Holds") + ": \(held.count) " + (language == .ar ? "قطعة" : "objects")) }
            rows += held.prefix(4).map { "· " + $0.title.text(language) }
            let roomItem = Item(id: "room:\(room.id)", title: room.name.text(language), subtitle: rows.dropFirst().first,
                                rows: rows, systemImage: room.systemImage, target: .room)
            _ = addNode(roomItem, at: center + [0, 0.0065 + tall, 0], on: table)

            // Up to three of its pieces stand in the gallery, side by side.
            let shown = held.filter { artifacts.lensReady.contains($0.id) || $0.glb != nil }.prefix(3)
            let fit = min(0.06, min(w, d) * 0.45)
            for (index, artifact) in shown.enumerated() {
                let offset = (Float(index) - Float(shown.count - 1) / 2) * min(w * 0.3, 0.07)
                var artifactRows = [(language == .ar ? "الحقبة" : "Period") + ": " + artifact.period.text(language)]
                if let material = artifact.material { artifactRows.append((language == .ar ? "المادة" : "Material") + ": " + material.text(language)) }
                if let dimensions = artifact.dimensions { artifactRows.append((language == .ar ? "الأبعاد" : "Size") + ": " + dimensions) }
                artifactRows.append((language == .ar ? "في" : "In") + ": " + room.name.text(language))
                let item = Item(id: "artifact:\(artifact.id)", title: artifact.title.text(language),
                                subtitle: artifact.period.text(language), rows: artifactRows,
                                systemImage: "cube", target: .artifact(artifact.id))
                let node = addNode(item, at: center + [offset, 0.0065 + tall, 0], on: table)
                queue.append((artifact, node, fit))
            }
        }

        loading = queue.count
        for (artifact, node, fit) in queue {
            guard mine == generation else { return }
            defer { loading = max(0, loading - 1) }
            guard let url = try? await artifacts.localModel(for: artifact), let entity = try? await Entity(contentsOf: url),
                  mine == generation else { continue }
            Self.rise(RealityToolkit.holder(for: entity, sizing: .fit(Double(fit))), into: node)
        }
    }

    private static func rise(_ holder: Entity, into node: Entity) {
        holder.name = "miniature"
        node.addChild(holder)
        var start = holder.transform
        start.scale = SIMD3(repeating: 0.01)
        let end = holder.transform
        holder.transform = start
        holder.move(to: end, relativeTo: node, duration: 0.4, timingFunction: .easeOut)
    }

    private static func color(_ kind: String) -> UIColor {
        switch kind {
        case "gallery": UIColor(white: 0.92, alpha: 1)
        case "prayer", "ablution": UIColor(red: 0.35, green: 0.7, blue: 0.45, alpha: 1)
        case "exit", "entrance": UIColor(red: 0.95, green: 0.6, blue: 0.25, alpha: 1)
        case "wc": UIColor(red: 0.35, green: 0.55, blue: 0.9, alpha: 1)
        default: UIColor(white: 0.5, alpha: 1)
        }
    }

    private static func kindName(_ kind: String) -> String {
        switch kind {
        case "gallery": "Gallery"
        case "prayer": "Prayer room"
        case "ablution": "Ablution"
        case "wc": "Toilets"
        case "exit": "Exit"
        case "entrance": "Entrance"
        case "info": "Information"
        case "cafe": "Café"
        case "shop": "Shop"
        default: "Room"
        }
    }

    // MARK: Pointing and reaching

    /// Every frame: the item nearest the circle in the middle of the screen, or the one the phone is leaning close to.
    private func track() {
        guard placed, let view, !nodes.isEmpty else { return }
        let camera = view.cameraTransform.translation
        let forward = view.cameraTransform.rotation.act([0, 0, -1])
        let middle = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        let reach: Float = 0.2

        var best: (index: Int, score: CGFloat)?
        for (index, entry) in nodes.enumerated() {
            let position = entry.node.position(relativeTo: nil) + [0, 0.02, 0]
            let toward = position - camera
            let distance = simd_length(toward)
            // Leaning in: closest wins outright.
            if distance < reach {
                let score = CGFloat(distance) - 1_000
                if best == nil || score < best!.score { best = (index, score) }
                continue
            }
            guard simd_dot(toward, forward) > 0, let screen = view.project(position) else { continue }
            let offset = hypot(screen.x - middle.x, screen.y - middle.y)
            guard offset < 40 else { continue }
            // Nearer the circle, and nearer the phone, wins.
            let score = offset + CGFloat(distance) * 20
            if best == nil || score < best!.score { best = (index, score) }
        }

        let next = best.map { nodes[$0.index] }
        guard next?.item != focus else { candidate = nil; return }
        if candidate?.id != next?.item.id {
            candidate = (next?.item.id, Date())
            return
        }
        guard let since = candidate?.since, Date().timeIntervalSince(since) > 0.25 else { return }
        candidate = nil
        setFocus(next)
    }

    private func setFocus(_ next: (item: Item, node: Entity)?) {
        // The old one settles back.
        if let old = focus, let entry = nodes.first(where: { $0.item == old }) {
            entry.node.move(to: Transform(translation: entry.node.position), relativeTo: entry.node.parent, duration: 0.2)
        }
        card?.removeFromParent()
        card = nil
        focus = next?.item
        guard let next, let anchor else { return }

        // It lifts a little and grows, and its record rises over it.
        var lifted = Transform(translation: next.node.position)
        lifted.scale = SIMD3(repeating: 1.35)
        next.node.move(to: lifted, relativeTo: next.node.parent, duration: 0.2, timingFunction: .easeOut)

        let card = RealityToolkit.infoCard(title: next.item.title, rows: next.item.rows, width: 0.3)
        anchor.addChild(card)
        let top = next.node.visualBounds(relativeTo: nil).max.y
        let base = next.node.position(relativeTo: nil)
        card.setPosition([base.x, max(top, base.y) + 0.06, base.z], relativeTo: nil)
        card.setScale(SIMD3(repeating: 0.55), relativeTo: nil)
        var start = card.transform
        start.scale *= 0.05
        let end = card.transform
        card.transform = start
        card.move(to: end, relativeTo: anchor, duration: 0.3, timingFunction: .easeOut)
        self.card = card
        UISelectionFeedbackGenerator().selectionChanged()
        AccessibilityPrefs.describe(ar: next.item.title, en: next.item.title)
    }
}

private struct MapTableContainer: UIViewRepresentable {
    let model: MapTableModel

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
