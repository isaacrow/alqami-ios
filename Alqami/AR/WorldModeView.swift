import ARKit
import Combine
import CoreLocation
import Observation
import RealityKit
import SwiftUI
import UIKit

/// World mode, from Alqami 8's Spatial World: the app's windows float as glass panels in your real room, as on Vision
/// Pro. Each panel has its own place around you (direction, height, distance). Drag a panel to carry it with your
/// gaze, pinch to push it away or bring it closer, tap a tile to bring that object into the room. Layouts (arc,
/// theater, grid), an immersion dial that blends a sky around you, an air pen for glowing ribbons, a 360° radar,
/// 3D objects on the floor with their own controls, hands, and a spatial photo.
struct WorldModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @Environment(LocationService.self) private var location
    @State private var model = WorldModel()
    @State private var dragStart: CGSize = .zero
    @State private var zoomStart: CGFloat = 1
    @State private var tool: Tool?
    @State private var record: String?

    enum Tool { case layouts, immersion }

    var body: some View {
        ZStack {
            WorldContainer(model: model)
                .arSurface()
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if model.penOn {
                            model.draw(at: value.location)
                        } else if dragStart == .zero, abs(value.translation.width) + abs(value.translation.height) < 1 {
                            model.beginCarry(at: value.location)
                            dragStart = CGSize(width: 0.001, height: 0)
                        } else {
                            model.carry(by: CGVector(dx: (value.translation.width - dragStart.width) / 300,
                                                     dy: (value.translation.height - dragStart.height) / 300))
                            dragStart = value.translation
                        }
                    }
                    .onEnded { value in
                        let moved = abs(value.translation.width) + abs(value.translation.height)
                        if moved < 8, !model.penOn { record = model.tap(at: value.location) }
                        model.endCarry()
                        model.endStroke()
                        dragStart = .zero
                    })
                .simultaneousGesture(MagnifyGesture()
                    .onChanged { value in
                        model.depth(by: Float(zoomStart / value.magnification))
                        zoomStart = value.magnification
                    }
                    .onEnded { _ in zoomStart = 1 })
            HandIndicator(hand: model.hands.hand)
            if model.flash { Color.white.ignoresSafeArea().allowsHitTesting(false) }
        }
        .overlay(alignment: .topLeading) { radar.padding(.leading, Theme.Spacing.l).padding(.top, 70) }
        .overlay(alignment: .top) {
            HStack {
                Label(settings.t("عالم علقمي", "Alqami World"), systemImage: "visionpro")
                    .font(.headline)
                    .glassPanel()
                Spacer()
                GlassIconButton(systemImage: "xmark", label: settings.t("خروج", "Exit")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) { VStack(spacing: Theme.Spacing.s) { popover; selectedObjectBar; hud }.padding(Theme.Spacing.m) }
        .sheet(isPresented: Binding(get: { record != nil }, set: { if !$0 { record = nil } })) {
            if let record { LensResultSheet(key: record) }
        }
        .onAppear {
            location.start()
            model.prepare(store: store, language: settings.language, coordinate: location.location?.coordinate)
        }
        .onDisappear { model.stop() }
        .animation(.smooth, value: tool)
        .animation(.smooth, value: model.selectedObject)
        .animation(.easeOut(duration: 0.2), value: model.flash)
        .statusBarHidden()
    }

    // MARK: The toolbar

    private var hud: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.s) {
                hudButton("scope", settings.t("أمامي", "Recenter")) { model.recenter() }
                hudButton("rectangle.3.group", settings.t("التخطيط", "Layouts"), on: tool == .layouts) { tool = tool == .layouts ? nil : .layouts }
                hudButton("mountain.2", settings.t("الانغماس", "Immersion"), on: tool == .immersion) { tool = tool == .immersion ? nil : .immersion }
                hudButton("pencil.tip", settings.t("قلم الهواء", "Air pen"), on: model.penOn) { model.penOn.toggle() }
                if model.penOn {
                    hudButton("arrow.uturn.backward", settings.t("تراجع", "Undo")) { model.undoStroke() }
                }
                hudButton("cube.transparent", settings.t("ضع قطعة", "Place a piece")) { Task { await model.placeRandom() } }
                hudButton("camera", settings.t("صورة", "Photo")) { model.photo() }
                hudButton("trash", settings.t("أزل القطع", "Clear pieces")) { model.clearObjects() }
            }
            .padding(6)
        }
        .glassEffect(.regular, in: .capsule)
    }

    private func hudButton(_ symbol: String, _ label: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 44, height: 44)
                .foregroundStyle(on ? Theme.ink : .white)
                .background(on ? AnyShapeStyle(Theme.gold) : AnyShapeStyle(.white.opacity(0.08)), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    @ViewBuilder private var popover: some View {
        switch tool {
        case .layouts:
            VStack(spacing: 6) {
                layoutRow(settings.t("قوس ١٨٠°", "180° arc"), settings.t("حولك", "Around you"), .arc)
                layoutRow(settings.t("المسرح", "Theater"), settings.t("واحدة كبيرة في الوسط", "One big, front and centre"), .theater)
                layoutRow(settings.t("الشبكة", "Grid"), settings.t("جنباً إلى جنب", "Side by side"), .grid)
            }
            .frame(maxWidth: 320)
            .glassPanel()
        case .immersion:
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                HStack {
                    Label(settings.t("الانغماس", "Immersion"), systemImage: "mountain.2")
                    Spacer()
                    Text("\(Int(model.immersion * 100))%").monospacedDigit()
                }
                .font(.subheadline.weight(.semibold))
                Slider(value: $model.immersion, in: 0...1)
                Picker("", selection: $model.environment) {
                    ForEach(WorldModel.Environment.allCases) { env in Text(env.name(settings.language)).tag(env) }
                }
                .pickerStyle(.segmented)
            }
            .frame(maxWidth: 340)
            .glassPanel()
        case nil:
            EmptyView()
        }
    }

    private func layoutRow(_ title: String, _ note: String, _ layout: WorldModel.Layout) -> some View {
        Button {
            model.apply(layout)
            tool = nil
        } label: {
            HStack {
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
            .padding(10)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    /// The ornament under a selected 3D piece: smaller, bigger, lift onto a table, lower, its record, remove.
    @ViewBuilder private var selectedObjectBar: some View {
        if let id = model.selectedObject {
            HStack(spacing: Theme.Spacing.s) {
                GlassIconButton(systemImage: "minus", label: settings.t("أصغر", "Smaller")) { model.scaleSelected(0.8) }
                GlassIconButton(systemImage: "plus", label: settings.t("أكبر", "Bigger")) { model.scaleSelected(1.25) }
                GlassIconButton(systemImage: "arrow.up", label: settings.t("ارفعها إلى الطاولة", "Lift onto a table")) { model.liftSelected(0.75) }
                GlassIconButton(systemImage: "arrow.down", label: settings.t("أنزلها", "Lower")) { model.liftSelected(-0.75) }
                GlassIconButton(systemImage: "doc.text", label: settings.t("بطاقة المتحف", "Museum record")) { record = LensKey.artifact(id) }
                GlassIconButton(systemImage: "trash", label: settings.t("أزلها", "Remove")) { model.removeSelected() }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    /// The 360° radar: north up, you in the middle, panels as gold bars and pieces as dots.
    private var radar: some View {
        ZStack {
            Circle().fill(.black.opacity(0.35))
            Circle().strokeBorder(.white.opacity(0.3), lineWidth: 1)
            Text("N").font(.system(size: 9, weight: .bold)).foregroundStyle(.red).offset(y: -34)
            ForEach(model.radarDots) { dot in
                RoundedRectangle(cornerRadius: 2)
                    .fill(dot.isPanel ? Theme.gold : .cyan)
                    .frame(width: dot.isPanel ? 10 : 6, height: dot.isPanel ? 4 : 6)
                    .rotationEffect(.radians(dot.isPanel ? dot.bearing : 0))
                    .offset(x: CGFloat(sin(dot.bearing)) * CGFloat(dot.radius) * 30,
                            y: -CGFloat(cos(dot.bearing)) * CGFloat(dot.radius) * 30)
            }
            // Where you're looking.
            Image(systemName: "arrowtriangle.up.fill").font(.system(size: 9)).foregroundStyle(.white)
                .offset(y: -10)
                .rotationEffect(.radians(model.heading))
            Circle().fill(.white).frame(width: 5, height: 5)
        }
        .frame(width: 84, height: 84)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(settings.t("رادار الغرفة", "Room radar"))
    }
}

// MARK: The world

@Observable
final class WorldModel {
    enum Layout { case arc, theater, grid }

    enum Environment: String, CaseIterable, Identifiable {
        case desertNight, babylonDusk, sunrise
        var id: String { rawValue }
        func name(_ language: AppLanguage) -> String {
            switch self {
            case .desertNight: language == .ar ? "ليل الصحراء" : "Desert night"
            case .babylonDusk: language == .ar ? "غروب بابل" : "Babylon dusk"
            case .sunrise: language == .ar ? "فجر الرافدين" : "River dawn"
            }
        }
        var colors: [UIColor] {
            switch self {
            case .desertNight: [UIColor(red: 0.02, green: 0.03, blue: 0.1, alpha: 1), UIColor(red: 0.08, green: 0.1, blue: 0.25, alpha: 1), UIColor(red: 0.25, green: 0.18, blue: 0.12, alpha: 1)]
            case .babylonDusk: [UIColor(red: 0.15, green: 0.1, blue: 0.3, alpha: 1), UIColor(red: 0.85, green: 0.4, blue: 0.25, alpha: 1), UIColor(red: 0.95, green: 0.75, blue: 0.45, alpha: 1)]
            case .sunrise: [UIColor(red: 0.45, green: 0.65, blue: 0.9, alpha: 1), UIColor(red: 0.95, green: 0.8, blue: 0.6, alpha: 1), UIColor(red: 0.55, green: 0.5, blue: 0.35, alpha: 1)]
            }
        }
    }

    struct RadarDot: Identifiable {
        let id: String
        let bearing: Double
        let radius: Double
        let isPanel: Bool
    }

    private struct Panel {
        let id: String
        let entity: ModelEntity
        let width: Float
        let height: Float
        var yaw: Float
        var pitch: Float
        var distance: Float
        /// Tiles on the panel (UV rectangles) and the object each opens.
        var tiles: [(CGRect, String)]
    }

    var immersion: Double = 0 { didSet { updateSky() } }
    var environment: Environment = .desertNight { didSet { buildSky() } }
    var penOn = false
    private(set) var selectedObject: String?
    private(set) var radarDots: [RadarDot] = []
    private(set) var heading: Double = 0
    private(set) var flash = false
    let hands = HandGestures()

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var store: ArtifactStore?
    @ObservationIgnored private var language: AppLanguage = .ar
    @ObservationIgnored private var coordinate: CLLocationCoordinate2D?
    @ObservationIgnored private let root = AnchorEntity(world: .zero)
    @ObservationIgnored private var eye: SIMD3<Float> = [0, 1.45, 0]
    @ObservationIgnored private var panels: [Panel] = []
    @ObservationIgnored private var carried: Int?
    @ObservationIgnored private var carryOffset: (yaw: Float, pitch: Float) = (0, 0)
    @ObservationIgnored private var objects: [(id: String, entity: Entity)] = []
    @ObservationIgnored private var strokes: [Entity] = []
    @ObservationIgnored private var stroke: Entity?
    @ObservationIgnored private var lastInk: SIMD3<Float>?
    @ObservationIgnored private var sky: ModelEntity?
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private let handDelegate = HandSessionDelegate()
    @ObservationIgnored private var lastRadar: TimeInterval = 0

    func prepare(store: ArtifactStore, language: AppLanguage, coordinate: CLLocationCoordinate2D?) {
        self.store = store
        self.language = language
        self.coordinate = coordinate
    }

    func start(in view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view, heading: true)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        view.scene.addAnchor(root)
        let sun = AnchorEntity(world: .zero)
        sun.addChild(RealityToolkit.makeSun(hour: 14))
        view.scene.addAnchor(sun)
        handDelegate.onHand = { [weak self] reading in self?.hands.handle(reading) }
        HandEverywhere.showOnly(in: view) // this screen's own pinch controls move things
        handDelegate.attach(to: view.session)
        hands.onDrag = { [weak self] delta in self?.carry(by: CGVector(dx: delta.dx, dy: delta.dy)) }
        hands.onTap = { [weak self] in
            guard let self, let view = self.view, let hand = self.hands.hand else { return }
            let point = CGPoint(x: hand.point.x * view.bounds.width, y: hand.point.y * view.bounds.height)
            _ = self.tap(at: point)
        }
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.tick() }
        Task {
            for _ in 0..<30 where view.session.currentFrame == nil { try? await Task.sleep(for: .milliseconds(100)) }
            eye = view.cameraTransform.translation
            buildSky()
            await buildPanels()
            apply(.arc)
        }
    }

    func stop() {
        updates?.cancel()
        view?.session.pause()
    }

    // MARK: Panels

    private func buildPanels() async {
        guard let store else { return }
        let ar = language == .ar
        let picks = Array(store.artifacts.filter { store.lensReady.contains($0.id) }.shuffled().prefix(6))
        let day = store.artifacts.isEmpty ? nil : store.artifacts[(Int(Date().timeIntervalSince1970 / 86_400) * 7919) % store.artifacts.count]
        var images: [String: UIImage] = [:]
        for artifact in picks + [day].compactMap({ $0 }) {
            if let url = artifact.imageURL, let (data, _) = try? await URLSession.shared.data(from: url), let image = UIImage(data: data) {
                images[artifact.id] = image
            }
        }

        // 1. Welcome, with the time and the next prayer.
        addPanel("welcome", width: 0.5, height: 0.32, view: WelcomePanel(arabic: ar, prayer: nextPrayer(ar)), tiles: [])
        // 2. The collection: six objects to bring into the room.
        var tiles: [(CGRect, String)] = []
        for index in picks.indices {
            let col = index % 3, row = index / 3
            tiles.append((CGRect(x: CGFloat(col) / 3, y: 0.18 + CGFloat(row) * 0.41, width: 1.0 / 3, height: 0.41), picks[index].id))
        }
        addPanel("collection", width: 0.8, height: 0.56,
                 view: CollectionPanel(arabic: ar, items: picks.map { ($0.title.text(language), images[$0.id]) }), tiles: tiles)
        // 3. Object of the day.
        if let day {
            addPanel("day", width: 0.5, height: 0.62,
                     view: DayPanel(arabic: ar, title: day.title.text(language), period: day.period.text(language),
                                    text: String(day.description.text(language).prefix(260)), image: images[day.id]),
                     tiles: [(CGRect(x: 0, y: 0, width: 1, height: 1), day.id)])
        }
        // 4. Your visit.
        addPanel("visit", width: 0.42, height: 0.3,
                 view: VisitPanel(arabic: ar, seen: UserDefaults.standard.stringArray(forKey: "collected")?.count ?? 0, total: store.artifacts.count),
                 tiles: [])
    }

    private func nextPrayer(_ arabic: Bool) -> String? {
        let coordinate = coordinate ?? CLLocationCoordinate2D(latitude: 32.616, longitude: 44.025)
        let times = PrayerTimes(date: .now, coordinate: coordinate, method: .jafari).times
        let names: [PrayerTimes.Prayer: (String, String)] = [.fajr: ("الفجر", "Fajr"), .dhuhr: ("الظهر", "Dhuhr"), .asr: ("العصر", "Asr"),
                                                            .maghrib: ("المغرب", "Maghrib"), .isha: ("العشاء", "Isha")]
        guard let next = times.filter({ names[$0.key] != nil && $0.value > .now }).min(by: { $0.value < $1.value }),
              let name = names[next.key] else { return nil }
        return "\(arabic ? name.0 : name.1) · \(next.value.formatted(date: .omitted, time: .shortened))"
    }

    private func addPanel(_ id: String, width: Float, height: Float, view content: some View, tiles: [(CGRect, String)]) {
        let points = CGSize(width: CGFloat(width) * 1000, height: CGFloat(height) * 1000)
        let renderer = ImageRenderer(content: content.frame(width: points.width, height: points.height))
        renderer.scale = 2
        guard let cg = renderer.cgImage, let texture = try? TextureResource.generate(from: cg, options: .init(semantic: .color)) else { return }
        var material = UnlitMaterial()
        material.color = .init(tint: .white, texture: .init(texture))
        material.blending = .transparent(opacity: 1.0)
        let entity = ModelEntity(mesh: .generatePlane(width: width, height: height, cornerRadius: 0.03), materials: [material])
        entity.generateCollisionShapes(recursive: false)
        entity.name = id
        // A grab bar under the window, as in visionOS.
        let bar = ModelEntity(mesh: .generatePlane(width: 0.12, height: 0.012, cornerRadius: 0.006),
                              materials: [UnlitMaterial(color: UIColor(white: 1, alpha: 0.75))])
        bar.position = [0, -height / 2 - 0.03, 0]
        entity.addChild(bar)
        root.addChild(entity)
        panels.append(Panel(id: id, entity: entity, width: width, height: height, yaw: 0, pitch: 0, distance: 1.3, tiles: tiles))
        if !AccessibilityPrefs.comfort { Self.appear(entity) }
    }

    private static func appear(_ entity: Entity) {
        let end = entity.transform
        var start = end
        start.scale = SIMD3(repeating: 0.01)
        entity.transform = start
        entity.move(to: end, relativeTo: entity.parent, duration: 0.5, timingFunction: .easeOut)
    }

    private func place(_ index: Int) {
        let panel = panels[index]
        let direction = SIMD3<Float>(-sin(panel.yaw) * cos(panel.pitch), sin(panel.pitch), -cos(panel.yaw) * cos(panel.pitch))
        let position = eye + direction * panel.distance
        panel.entity.look(at: eye, from: position, relativeTo: nil)
        panel.entity.orientation = panel.entity.orientation * simd_quatf(angle: .pi, axis: [0, 1, 0]) // the face toward the eye
        panel.entity.position = position
    }

    func apply(_ layout: Layout) {
        guard let view else { return }
        let back = view.cameraTransform.matrix.columns.2
        let facing = atan2(back.x, back.z) // the yaw of where the visitor looks
        for index in panels.indices {
            let count = Float(panels.count)
            switch layout {
            case .arc:
                let spread: Float = .pi * 0.95
                panels[index].yaw = facing + (count > 1 ? -spread / 2 + spread * Float(index) / (count - 1) : 0)
                panels[index].pitch = 0.05
                panels[index].distance = 1.4
            case .theater:
                if index == 1 {
                    panels[index].yaw = facing
                    panels[index].pitch = 0.08
                    panels[index].distance = 1.1
                } else {
                    let side: Float = index < 1 ? -1 : 1
                    panels[index].yaw = facing + side * (0.75 + Float(max(index - 2, 0)) * 0.45)
                    panels[index].pitch = 0
                    panels[index].distance = 1.6
                }
            case .grid:
                let col = Float(index % 2), row = Float(index / 2)
                panels[index].yaw = facing + (col - 0.5) * 0.55
                panels[index].pitch = 0.22 - row * 0.4
                panels[index].distance = 1.5
            }
            if AccessibilityPrefs.comfort {
                place(index)
            } else {
                let from = panels[index].entity.transform
                place(index)
                let to = panels[index].entity.transform
                panels[index].entity.transform = from
                panels[index].entity.move(to: to, relativeTo: nil, duration: 0.6, timingFunction: .easeInOut)
            }
        }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    func recenter() {
        guard let view else { return }
        eye = view.cameraTransform.translation
        apply(.arc)
    }

    // MARK: Carrying, depth, taps

    /// A drag that starts on a panel carries it: it follows the finger and your gaze until you let go.
    func beginCarry(at point: CGPoint) {
        guard let view, let hit = view.entity(at: point), let index = panels.firstIndex(where: { $0.entity === hit || $0.entity === hit.parent }) else {
            carried = nil
            return
        }
        carried = index
        let back = view.cameraTransform.matrix.columns.2
        carryOffset = (panels[index].yaw - atan2(back.x, back.z), panels[index].pitch)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func carry(by delta: CGVector) {
        if carried != nil {
            carryOffset.yaw -= Float(delta.dx) * 1.2
            carryOffset.pitch = min(max(carryOffset.pitch - Float(delta.dy) * 1.2, -0.7), 0.9)
        } else if let id = selectedObject, let object = objects.first(where: { $0.id == id }) {
            // No window in hand: a drag turns the selected piece.
            object.entity.orientation = simd_quatf(angle: Float(delta.dx) * 5, axis: [0, 1, 0]) * object.entity.orientation
        }
    }

    func endCarry() { carried = nil }

    /// Pinch: the carried (or nearest-looked-at) panel goes farther or comes closer.
    func depth(by factor: Float) {
        guard let index = carried ?? lookedAtPanel() else { return }
        panels[index].distance = min(max(panels[index].distance * factor, 0.5), 4.5)
        place(index)
    }

    private func lookedAtPanel() -> Int? {
        guard let view, let hit = view.entity(at: CGPoint(x: view.bounds.midX, y: view.bounds.midY)) else { return nil }
        return panels.firstIndex { $0.entity === hit }
    }

    /// A tap on a panel's tile brings that object into the room; on a piece, selects it. Returns a record to open.
    func tap(at point: CGPoint) -> String? {
        guard let view else { return nil }
        if let hit = view.hitTest(point, query: .nearest, mask: .all).first {
            if let index = panels.firstIndex(where: { $0.entity === hit.entity }) {
                let panel = panels[index]
                let local = panel.entity.convert(position: hit.position, from: nil)
                let uv = CGPoint(x: CGFloat(local.x / panel.width + 0.5), y: CGFloat(0.5 - local.y / panel.height))
                if let tile = panel.tiles.first(where: { $0.0.contains(uv) }) {
                    Task { await place(artifactID: tile.1) }
                }
                return nil
            }
            if let object = objects.first(where: { Self.contains($0.entity, hit.entity) }) {
                selectedObject = selectedObject == object.id ? nil : object.id
                UISelectionFeedbackGenerator().selectionChanged()
                return nil
            }
        }
        selectedObject = nil
        return nil
    }

    private static func contains(_ root: Entity, _ entity: Entity) -> Bool {
        var current: Entity? = entity
        while let node = current {
            if node === root { return true }
            current = node.parent
        }
        return false
    }

    // MARK: 3D pieces on the floor

    func placeRandom() async {
        guard let store, let artifact = store.artifacts.filter({ store.lensReady.contains($0.id) }).randomElement() else { return }
        await place(artifactID: artifact.id)
    }

    private func place(artifactID: String) async {
        guard let view, let store, let artifact = store.artifact(id: artifactID),
              let url = try? await store.localModel(for: artifact), let model = try? await Entity(contentsOf: url) else { return }
        let sizing: RealityToolkit.Sizing = artifact.realSizeMeters.map { .largest(min($0, 1.6)) } ?? .fit(0.4)
        let holder = RealityToolkit.holder(for: model, sizing: sizing)
        holder.generateCollisionShapes(recursive: true)
        RealityToolkit.castShadows(holder)
        RealityToolkit.addContactShadow(to: holder)
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY * 1.3)
        let spot: SIMD3<Float>
        if let hit = view.raycast(from: center, allowing: .estimatedPlane, alignment: .horizontal).first {
            spot = SIMD3(hit.worldTransform.columns.3.x, hit.worldTransform.columns.3.y, hit.worldTransform.columns.3.z)
        } else {
            let camera = view.cameraTransform
            let back = camera.matrix.columns.2
            spot = camera.translation - SIMD3(back.x, 0, back.z) * 1.2 - SIMD3(0, 1.4, 0)
        }
        let holderRoot = Entity()
        holderRoot.position = spot
        holderRoot.addChild(holder)
        root.addChild(holderRoot)
        view.installGestures([.translation, .rotation, .scale], for: holder)
        objects.append((artifactID, holderRoot))
        selectedObject = artifactID
        if !AccessibilityPrefs.comfort { Self.appear(holderRoot) }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func scaleSelected(_ factor: Float) {
        guard let object = objects.first(where: { $0.id == selectedObject }) else { return }
        object.entity.scale = simd_clamp(object.entity.scale * factor, SIMD3(repeating: 0.1), SIMD3(repeating: 8))
    }

    func liftSelected(_ meters: Float) {
        guard let object = objects.first(where: { $0.id == selectedObject }) else { return }
        var target = object.entity.transform
        target.translation.y = max(target.translation.y + meters, eye.y - 1.8)
        object.entity.move(to: target, relativeTo: object.entity.parent, duration: 0.4, timingFunction: .easeInOut)
    }

    func removeSelected() {
        guard let index = objects.firstIndex(where: { $0.id == selectedObject }) else { return }
        objects[index].entity.removeFromParent()
        objects.remove(at: index)
        selectedObject = nil
    }

    func clearObjects() {
        objects.forEach { $0.entity.removeFromParent() }
        objects = []
        selectedObject = nil
    }

    // MARK: Air pen

    func draw(at point: CGPoint) {
        guard let view, let ray = view.ray(through: point) else { return }
        let ink = ray.origin + normalize(ray.direction) * 0.6
        if stroke == nil {
            let new = Entity()
            root.addChild(new)
            stroke = new
            strokes.append(new)
            lastInk = nil
        }
        if let last = lastInk, simd_distance(last, ink) < 0.008 { return }
        let glow = UnlitMaterial(color: UIColor(red: 1, green: 0.82, blue: 0.4, alpha: 1))
        if let last = lastInk {
            let length = simd_distance(last, ink)
            let segment = ModelEntity(mesh: .generateBox(width: 0.008, height: 0.008, depth: length, cornerRadius: 0.004), materials: [glow])
            segment.position = (last + ink) / 2
            segment.look(at: ink, from: segment.position, relativeTo: nil)
            stroke?.addChild(segment, preservingWorldTransform: true)
        }
        lastInk = ink
    }

    func endStroke() {
        stroke = nil
        lastInk = nil
    }

    func undoStroke() {
        strokes.popLast()?.removeFromParent()
    }

    // MARK: Immersion

    private func buildSky() {
        sky?.removeFromParent()
        let colors = environment.colors
        let size = CGSize(width: 16, height: 256)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors.map(\.cgColor) as CFArray, locations: [0, 0.55, 1])!
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            if environment == .desertNight { // a few stars
                UIColor.white.setFill()
                for index in 0..<40 {
                    let x = CGFloat((index * 37) % 16), y = CGFloat((index * 53) % 110)
                    context.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
        guard let cg = image.cgImage, let texture = try? TextureResource.generate(from: cg, options: .init(semantic: .color)) else { return }
        var material = UnlitMaterial()
        material.color = .init(tint: .white, texture: .init(texture))
        material.faceCulling = .front
        material.blending = .transparent(opacity: .init(floatLiteral: Float(immersion)))
        let dome = ModelEntity(mesh: .generateSphere(radius: 25), materials: [material])
        dome.position = eye
        dome.isEnabled = immersion > 0.01
        root.addChild(dome)
        sky = dome
    }

    private func updateSky() {
        guard let sky, var material = sky.model?.materials.first as? UnlitMaterial else { return }
        material.blending = .transparent(opacity: .init(floatLiteral: Float(immersion)))
        sky.model?.materials = [material]
        sky.isEnabled = immersion > 0.01
    }

    // MARK: Photo

    func photo() {
        let camera = CameraPicture.shared.image
        view?.snapshot(saveToHDR: false) { shot in
            guard let shot else { return }
            let size = shot.size
            let composed = UIGraphicsImageRenderer(size: size).image { _ in
                if let camera {
                    let scale = max(size.width / camera.size.width, size.height / camera.size.height)
                    let drawn = CGSize(width: camera.size.width * scale, height: camera.size.height * scale)
                    camera.draw(in: CGRect(x: (size.width - drawn.width) / 2, y: (size.height - drawn.height) / 2, width: drawn.width, height: drawn.height))
                }
                shot.draw(in: CGRect(origin: .zero, size: size))
            }
            UIImageWriteToSavedPhotosAlbum(composed, nil, nil, nil)
        }
        flash = true
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            flash = false
        }
    }

    // MARK: Every frame

    private func tick() {
        guard let view else { return }
        let camera = view.cameraTransform
        let back = camera.matrix.columns.2
        let facing = atan2(back.x, back.z)
        if let index = carried {
            // The carried window rides with your gaze.
            panels[index].yaw = facing + carryOffset.yaw
            panels[index].pitch = carryOffset.pitch
            place(index)
        }
        let now = Date().timeIntervalSinceReferenceDate
        guard now - lastRadar > 0.2 else { return }
        lastRadar = now
        heading = Double(-facing)
        var dots: [RadarDot] = panels.map { panel in
            RadarDot(id: panel.id, bearing: Double(-panel.yaw), radius: min(Double(panel.distance) / 3, 1), isPanel: true)
        }
        for object in objects {
            let p = object.entity.position(relativeTo: nil) - camera.translation
            dots.append(RadarDot(id: "o-" + object.id + "\(dots.count)", bearing: Double(atan2(p.x, -p.z)),
                                 radius: min(Double(simd_length(SIMD2(p.x, p.z))) / 3, 1), isPanel: false))
        }
        radarDots = dots
    }
}

// MARK: Panel faces (drawn once into textures)

private struct GlassFace<Content: View>: View {
    let arabic: Bool
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(36)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 30)
                    .fill(LinearGradient(colors: [Color(white: 0.12).opacity(0.82), Color.black.opacity(0.86)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 30).strokeBorder(.white.opacity(0.28), lineWidth: 2))
            )
            .foregroundStyle(.white)
            .environment(\.layoutDirection, arabic ? .rightToLeft : .leftToRight)
    }
}

private struct WelcomePanel: View {
    let arabic: Bool
    let prayer: String?

    var body: some View {
        GlassFace(arabic: arabic) {
            VStack(alignment: .leading, spacing: 16) {
                Image("AlqamiLogo").resizable().renderingMode(.template).scaledToFit().frame(height: 56).foregroundStyle(Theme.gold)
                Text(arabic ? "أهلاً بك في عالم علقمي" : "Welcome to Alqami World").font(.system(size: 34, weight: .bold))
                Text(Date.now.formatted(date: .complete, time: .omitted)).font(.system(size: 22)).foregroundStyle(.white.opacity(0.7))
                if let prayer {
                    Label((arabic ? "الصلاة القادمة: " : "Next prayer: ") + prayer, systemImage: "moon.stars.fill")
                        .font(.system(size: 22, weight: .semibold)).foregroundStyle(Theme.gold)
                }
            }
        }
    }
}

private struct CollectionPanel: View {
    let arabic: Bool
    let items: [(String, UIImage?)]

    var body: some View {
        GlassFace(arabic: false) { // left to right, so the tiles sit where the tap map expects
            VStack(alignment: .leading, spacing: 18) {
                Text(arabic ? "المجموعة · اضغط قطعة لتضعها في غرفتك" : "The collection · tap a piece to bring it into your room")
                    .font(.system(size: 26, weight: .bold))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18), count: 3), spacing: 18) {
                    ForEach(items.indices, id: \.self) { index in
                        VStack(spacing: 8) {
                            Group {
                                if let image = items[index].1 {
                                    Image(uiImage: image).resizable().scaledToFill()
                                } else {
                                    Color.white.opacity(0.08).overlay(Image(systemName: "cube").font(.system(size: 40)).foregroundStyle(Theme.gold))
                                }
                            }
                            .frame(height: 140)
                            .clipShape(.rect(cornerRadius: 16))
                            Text(items[index].0).font(.system(size: 17, weight: .medium)).lineLimit(2).multilineTextAlignment(.center)
                        }
                    }
                }
            }
        }
    }
}

private struct DayPanel: View {
    let arabic: Bool
    let title: String
    let period: String
    let text: String
    let image: UIImage?

    var body: some View {
        GlassFace(arabic: arabic) {
            VStack(alignment: .leading, spacing: 14) {
                Label(arabic ? "قطعة اليوم" : "Object of the day", systemImage: "sparkles").font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.gold)
                if let image {
                    Image(uiImage: image).resizable().scaledToFill().frame(height: 240).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 18))
                }
                Text(title).font(.system(size: 28, weight: .bold)).lineLimit(2)
                Text(period).font(.system(size: 18)).foregroundStyle(.white.opacity(0.7))
                Text(text).font(.system(size: 18)).lineLimit(4)
            }
        }
    }
}

private struct VisitPanel: View {
    let arabic: Bool
    let seen: Int
    let total: Int

    var body: some View {
        GlassFace(arabic: arabic) {
            VStack(alignment: .leading, spacing: 14) {
                Label(arabic ? "بطاقاتي" : "My cards", systemImage: "rectangle.stack.fill").font(.system(size: 24, weight: .bold))
                Text("\(seen) / \(total)").font(.system(size: 54, weight: .bold).monospacedDigit()).foregroundStyle(Theme.gold)
                ProgressView(value: Double(seen), total: Double(max(total, 1))).tint(Theme.gold)
            }
        }
    }
}

private struct WorldContainer: UIViewRepresentable {
    let model: WorldModel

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
