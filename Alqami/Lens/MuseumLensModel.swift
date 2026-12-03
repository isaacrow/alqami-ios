@preconcurrency import ARKit
import AVFoundation
import Observation
import RealityKit
import UIKit

/// What the Lens found, ready to be shown: an artifact or a monument, by key ("artifact:<id>", "monument:<id>").
enum LensKey {
    static func artifact(_ id: String) -> String { "artifact:\(id)" }
    static func monument(_ id: String) -> String { "monument:\(id)" }

    static func parse(_ key: String) -> (kind: String, id: String)? {
        guard let colon = key.firstIndex(of: ":") else { return nil }
        return (String(key[..<colon]), String(key[key.index(after: colon)...]))
    }
}

/// The Museum Lens: point the camera at an object and Alqami says what it is, with a floating card anchored to it.
///
/// Three recognisers run together:
/// 1. ARKit object detection, for objects a curator taught in the Studio (Documents/ReferenceObjects) or shipped in
///    the app's "AR Objects" resource group. The card is anchored to the object itself and follows it.
/// 2. ARKit image tracking, for manuscript pages and flat works: the card and Alqami 8's page pins sit on the page.
/// 3. Vision feature prints against every catalogue photo, for everything else. A steady match places a card where
///    the camera points.
@Observable
final class MuseumLensModel {
    enum Status: Equatable {
        case starting
        case indexing(done: Int, total: Int)
        case looking
        case unsupported
        case cameraDenied
    }

    private(set) var status: Status = .starting
    /// The Vision guess for what's in the middle of the picture.
    private(set) var guess: FeaturePrintIndex.Match?
    /// Keys with a card in the scene.
    private(set) var shown: [String] = []
    /// What the visitor tapped, for the detail sheet.
    var opened: String?
    /// True once Alqami 8's DINOv2 recogniser is running (else Vision feature prints only).
    private(set) var usesDino = false
    /// The camera didn't start even after the fallbacks: the screen offers "Try again".
    private(set) var cameraStuck = false

    /// Shared across visits so the index is built once per launch (and read from disk after the first).
    static let index = FeaturePrintIndex()

    @ObservationIgnored private let artifacts: ArtifactStore
    @ObservationIgnored private let monuments: MonumentStore
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private let delegate = LensSessionDelegate(index: MuseumLensModel.index)
    @ObservationIgnored private var cards: [String: AnchorEntity] = [:]
    /// Guesses the visitor said were wrong.
    @ObservationIgnored private var rejected: Set<String> = []
    @ObservationIgnored private var lookedUpISBNs: Set<String> = []

    init(artifacts: ArtifactStore, monuments: MonumentStore, language: AppLanguage) {
        self.artifacts = artifacts
        self.monuments = monuments
        self.language = language
    }

    // MARK: Lifecycle

    func start(in view: ARView) {
        self.view = view
        guard ARWorldTrackingConfiguration.isSupported else { status = .unsupported; return }
        if RealityToolkit.cameraBlocked { status = .cameraDenied; return }

        let config = RealityToolkit.worldTracking(for: view)
        config.detectionObjects = Self.referenceObjects()
        config.maximumNumberOfTrackedImages = 2
        self.config = config
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }

        delegate.onMatch = { [weak self] match in self?.handle(match) }
        delegate.onMatches = { [weak self] matches in self?.handleMany(matches) }
        delegate.onAnchors = { [weak self] found in self?.handle(found) }
        delegate.onCode = { [weak self] code in self?.handle(code) }
        delegate.attach(to: view.session)

        Task { await addPageImages() }
        Task {
            await loadDino()
            await buildIndex()
        }
    }

    /// Alqami 8's DINOv2 recogniser, loaded off the main thread (the model takes a moment to prepare).
    private func loadDino() async {
        // Index keys: "alkafeel:<number>" is an artifact's itemCode, "artifact:<id>" its id. Moon's books aren't here.
        var keys: [String: String] = [:]
        for artifact in artifacts.artifacts {
            keys[artifact.itemCode] = LensKey.artifact(artifact.id)
            keys["artifact:\(artifact.id)"] = LensKey.artifact(artifact.id)
        }
        let table = keys
        let dino = await Task.detached(priority: .userInitiated) { DinoRecognizer(keyFor: { table[$0] }) }.value
        delegate.recognizers.setDino(dino)
        usesDino = dino != nil
    }

    /// "Try again" after the camera failed to start.
    func retryCamera() {
        guard let view, let config = self.config else { return }
        cameraStuck = false
        ARCameraWatchdog.restart(view.session, with: config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
    }

    func stop() {
        view?.session.pause()
    }

    /// Taught objects (Studio) and any shipped in the app's "AR Objects" group, named by their artifact key.
    private static func referenceObjects() -> Set<ARReferenceObject> {
        var objects = ARReferenceObject.referenceObjects(inGroupNamed: "AR Objects", bundle: nil) ?? []
        let files = (try? FileManager.default.contentsOfDirectory(at: ScanLibrary.referenceObjects, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "arobject" {
            if let object = try? ARReferenceObject(archiveURL: file) {
                object.name = LensKey.artifact(file.deletingPathExtension().lastPathComponent)
                objects.insert(object)
            }
        }
        return objects
    }

    /// Manuscript pages and flat works become tracked images, at their real width when the record gives it.
    private func addPageImages() async {
        let pages = artifacts.artifacts.filter { $0.flat || !$0.pagePins.isEmpty }
        var images = Set<ARReferenceImage>()
        for artifact in pages {
            guard let url = artifact.pageImageURL,
                  let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: data)?.cgImage else { continue }
            let width = CGFloat(artifact.realSizeMeters ?? 0.25)
            let reference = ARReferenceImage(image, orientation: .up, physicalWidth: width)
            reference.name = LensKey.artifact(artifact.id)
            images.insert(reference)
        }
        guard !images.isEmpty, let view, let config else { return }
        config.detectionImages = images
        view.session.run(config)
    }

    private func buildIndex() async {
        // Objects the DINOv2 index already knows from every side don't need a photo print too.
        let known = delegate.recognizers.dino?.keys ?? []
        var entries: [FeaturePrintIndex.Entry] = artifacts.artifacts.compactMap { artifact in
            let key = LensKey.artifact(artifact.id)
            guard !known.contains(key) else { return nil }
            return artifact.imageURL.map { FeaturePrintIndex.Entry(key: key, url: $0) }
        }
        entries += monuments.monuments.compactMap { monument in
            monument.image.map { FeaturePrintIndex.Entry(key: LensKey.monument(monument.id), url: $0) }
        }
        let total = entries.count
        status = .indexing(done: 0, total: total)
        await Self.index.build(entries) { done in
            Task { @MainActor [weak self] in
                guard let self, case .indexing = self.status else { return }
                self.status = done >= total ? .looking : .indexing(done: done, total: total)
            }
        }
        status = .looking
    }

    // MARK: Results

    /// "No, it isn't": that guess is hidden for the rest of the visit, and counted for staff.
    func reject(_ key: String) {
        rejected.insert(key)
        guess = nil
        if let anchor = cards.removeValue(forKey: key) { anchor.removeFromParent() }
        shown.removeAll { $0 == key }
        DwellLog.count("lens.wrong")
    }

    private func handle(_ match: FeaturePrintIndex.Match?) {
        if let match, rejected.contains(match.key) {
            guess = nil
            return
        }
        guard match != guess else { return }
        guess = match
        guard let match else { return }
        place(match)
    }

    /// Every object the sweep found steadily, wherever it is in the view: each gets its record hovering over it.
    private func handleMany(_ matches: [FeaturePrintIndex.Match]) {
        for match in matches where !rejected.contains(match.key) { place(match) }
    }

    /// Where the object sits in the world, and the point just over its top, from DINOv2's box.
    private func locate(_ box: CGRect?) -> (base: SIMD3<Float>, top: SIMD3<Float>)? {
        guard let view, let frame = view.session.currentFrame else { return nil }
        let size = view.bounds.size
        func screen(_ upright: CGPoint) -> CGPoint {
            // Upright (portrait) picture → the sensor's landscape picture (turned right) → the screen.
            let sensor = CGPoint(x: upright.y, y: 1 - upright.x)
            let normalized = sensor.applying(frame.displayTransform(for: .portrait, viewportSize: size))
            return CGPoint(x: normalized.x * size.width, y: normalized.y * size.height)
        }
        let box = box ?? CGRect(x: 0.3, y: 0.3, width: 0.4, height: 0.4)
        let center = screen(CGPoint(x: box.midX, y: box.midY))
        let topPoint = screen(CGPoint(x: box.midX, y: box.minY))
        let camera = SIMD3(frame.camera.transform.columns.3.x, frame.camera.transform.columns.3.y, frame.camera.transform.columns.3.z)
        // The object's middle: a raycast onto what ARKit knows (LiDAR mesh or planes), else 70 cm ahead.
        var base: SIMD3<Float>
        if let hit = view.raycast(from: center, allowing: .estimatedPlane, alignment: .any).first {
            base = SIMD3(hit.worldTransform.columns.3.x, hit.worldTransform.columns.3.y, hit.worldTransform.columns.3.z)
        } else if let ray = view.ray(through: center) {
            base = ray.origin + normalize(ray.direction) * 0.7
        } else { return nil }
        // Its top: on the ray through the box's top edge, as far away as its middle.
        let distance = simd_distance(camera, base)
        var top = base + [0, 0.12, 0]
        if let ray = view.ray(through: topPoint) {
            top = ray.origin + normalize(ray.direction) * distance
            // Never below the middle (a box at the frame's edge can give a squashed top).
            top.y = max(top.y, base.y + 0.05)
        }
        if simd_distance(camera, base) > 6 { base = camera + normalize(base - camera) * 6 }
        return (base, top)
    }

    /// The record card hovers just over the object, joined to it by a thin line, and turns to face the visitor.
    /// Seen again, the card settles onto the average of where it has been seen, so it stops drifting.
    private func place(_ match: FeaturePrintIndex.Match) {
        guard let spot = locate(match.box) else { return }
        if let anchor = cards[match.key] {
            let now = anchor.position(relativeTo: nil)
            let moved = simd_distance(now, spot.base)
            guard moved < 0.6 else { return }
            let settled = now + (spot.base - now) * 0.3
            anchor.move(to: Transform(scale: .one, rotation: anchor.orientation(relativeTo: nil), translation: settled),
                        relativeTo: nil, duration: 0.35, timingFunction: .easeOut)
            return
        }
        let anchor = AnchorEntity(world: spot.base)
        let lift = max(spot.top.y - spot.base.y, 0.05) + 0.1

        // A small glowing dot on the object, and the line up to the card.
        var glow = UnlitMaterial(color: .white)
        glow.blending = .transparent(opacity: 0.85)
        let dot = ModelEntity(mesh: .generateSphere(radius: 0.006), materials: [glow])
        anchor.addChild(dot)
        let line = ModelEntity(mesh: .generateBox(width: 0.0025, height: lift - 0.02, depth: 0.0025, cornerRadius: 0.001), materials: [glow])
        line.position = [0, (lift - 0.02) / 2, 0]
        anchor.addChild(line)

        let card = makeCard(for: match.key)
        card.position = [0, lift + 0.06, 0]
        anchor.addChild(card)
        // Rising into place.
        var start = card.transform
        start.scale = SIMD3(repeating: 0.01)
        start.translation.y = 0.02
        let end = card.transform
        card.transform = start
        card.move(to: end, relativeTo: anchor, duration: 0.45, timingFunction: .easeOut)

        add(anchor, key: match.key)
        addTwin(to: anchor, key: match.key)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    /// The object's hologram twin (from Alqami 8): its 3D model floats beside the real thing, joined to it by a glowing
    /// line, turning slowly, with its period, material and size marked on its parts. Tap it for the record.
    private func addTwin(to anchor: AnchorEntity, key: String) {
        guard let view, let parsed = LensKey.parse(key), parsed.kind == "artifact",
              let artifact = artifacts.artifact(id: parsed.id) else { return }
        // Beside the object, to the visitor's right, a little up.
        let right = view.cameraTransform.rotation.act([1, 0, 0])
        let side = anchor.convert(direction: SIMD3(right.x, 0, right.z), from: nil)
        let offset = (simd_length(side) > 0.001 ? normalize(side) : [1, 0, 0]) * 0.34 + SIMD3<Float>(0, 0.1, 0)
        Task { [artifacts, language] in
            guard let file = try? await artifacts.localModel(for: artifact), let model = try? await Entity(contentsOf: file) else { return }
            let pivot = Entity()
            pivot.position = offset
            let holder = RealityToolkit.holder(for: model, sizing: .fit(0.2))
            holder.name = "lens:\(key)"
            holder.generateCollisionShapes(recursive: true)
            pivot.addChild(holder)
            anchor.addChild(pivot)

            // The glowing line from the real object to its twin.
            var glow = UnlitMaterial(color: UIColor(red: 1, green: 0.82, blue: 0.45, alpha: 1))
            glow.blending = .transparent(opacity: 0.8)
            let length = simd_length(offset)
            let line = ModelEntity(mesh: .generateBox(width: 0.003, height: 0.003, depth: length, cornerRadius: 0.0015), materials: [glow])
            line.position = offset / 2
            line.look(at: offset, from: line.position, relativeTo: anchor)
            anchor.addChild(line)

            // Its parts marked: period at the top, material at the side, size at the base.
            let bounds = holder.visualBounds(relativeTo: pivot)
            var notes: [(String, SIMD3<Float>)] = [(artifact.period.text(language), [0, bounds.max.y + 0.03, 0])]
            if let material = artifact.material {
                notes.append((material.text(language), [bounds.max.x + 0.02, bounds.center.y, 0]))
            }
            if let dimensions = artifact.dimensions { notes.append((dimensions, [0, bounds.min.y - 0.02, 0])) }
            for (text, position) in notes where !text.isEmpty {
                let marker = RealityToolkit.pin()
                marker.scale = SIMD3(repeating: 0.6)
                marker.position = position
                pivot.addChild(marker)
                let label = RealityToolkit.label(String(text.prefix(40)))
                label.position = position + [0, 0.018, 0]
                pivot.addChild(label)
            }

            // Turning slowly, like a hologram on a stand.
            if !AccessibilityPrefs.comfort {
                let spin = OrbitAnimation(name: "twin", duration: 14, axis: [0, 1, 0], startTransform: holder.transform,
                                          spinClockwise: false, orientToPath: true, rotationCount: 1,
                                          bindTarget: .transform, repeatMode: .repeat)
                if let resource = try? AnimationResource.generate(with: spin) { holder.playAnimation(resource) }
            }
            var start = pivot.transform
            start.scale = SIMD3(repeating: 0.01)
            let end = pivot.transform
            pivot.transform = start
            pivot.move(to: end, relativeTo: anchor, duration: 0.5, timingFunction: .easeOut)
        }
    }

    private func handle(_ found: [DetectedAnchor]) {
        for item in found where cards[item.name] == nil {
            let anchor = AnchorEntity(.anchor(identifier: item.id))
            let card = makeCard(for: item.name)
            if item.isImage {
                // The page lies in the anchor's x-z plane; the card stands just above its top edge.
                card.position = [0, 0.02, -item.size.z / 2 - 0.08]
                if let artifact = LensKey.parse(item.name).flatMap({ artifacts.artifact(id: $0.id) }) {
                    for (index, pin) in artifact.pagePins.enumerated() {
                        let marker = RealityToolkit.pin()
                        marker.name = "lens:\(item.name)#\(index)"
                        marker.position = [Float(pin.x - 0.5) * item.size.x, 0.004, Float(pin.y - 0.5) * item.size.z]
                        anchor.addChild(marker)
                        let label = RealityToolkit.label(pin.title.text(language))
                        label.position = marker.position + [0, 0.025, 0]
                        anchor.addChild(label)
                    }
                }
            } else {
                card.position = item.center + [0, item.size.y / 2 + 0.09, 0]
            }
            anchor.addChild(card)
            add(anchor, key: item.name)
            if !item.isImage { addTwin(to: anchor, key: item.name) }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func add(_ anchor: AnchorEntity, key: String) {
        view?.scene.addAnchor(anchor)
        cards[key] = anchor
        shown.append(key)
        let title = describe(key).0
        AccessibilityPrefs.describe(ar: "تعرّفت العدسة على: \(title)", en: "The Lens recognised: \(title)")
    }

    private func makeCard(for key: String) -> Entity {
        let (title, _) = describe(key)
        let card = RealityToolkit.infoCard(title: title, rows: metadata(key))
        card.name = "lens:\(key)"
        return card
    }

    /// The record's fields shown on the object in AR: period, maker, museum, material, size, number.
    func metadata(_ key: String) -> [String] {
        guard let parsed = LensKey.parse(key) else { return [] }
        let ar = language == .ar
        if parsed.kind == "artifact", let artifact = artifacts.artifact(id: parsed.id) {
            var rows = [
                (ar ? "الحقبة" : "Period") + ": " + artifact.period.text(language),
                (ar ? "الصانع" : "Maker") + ": " + artifact.creator.text(language),
                (ar ? "المؤسسة" : "Held by") + ": " + artifact.institution.text(language),
            ]
            if let material = artifact.material { rows.append((ar ? "المادة" : "Material") + ": " + material.text(language)) }
            if let dimensions = artifact.dimensions { rows.append((ar ? "الأبعاد" : "Size") + ": " + dimensions) }
            rows.append((ar ? "الرقم" : "No.") + ": " + artifact.itemCode)
            return rows.filter { !$0.hasSuffix(": ") }
        }
        if parsed.kind == "monument", let monument = monuments.monuments.first(where: { $0.id == parsed.id }) {
            var rows: [String] = []
            if let summary = monument.summary(language) { rows.append(summary) }
            rows.append((ar ? "الارتفاع" : "Height") + ": \(Int(monument.realHeight)) " + (ar ? "م" : "m"))
            if monument.isWorldHeritage { rows.append(ar ? "موقع تراث عالمي (يونسكو)" : "UNESCO World Heritage Site") }
            return rows
        }
        return []
    }

    // MARK: QR labels

    /// A QR label in view: its object's 3D model stands on the code, with the record floating above it.
    private func handle(_ code: CodeSighting?) {
        // A book's barcode: its Moon record.
        if let code, let isbn = MoonAPI.isbn13(code.text), !lookedUpISBNs.contains(isbn) {
            lookedUpISBNs.insert(isbn)
            Task {
                if let book = try? await MoonAPI.book(isbn: isbn) { opened = "moon:\(book.id)" }
            }
            return
        }
        guard let code, let view, let key = CodeResolver.key(for: code.text, artifacts: artifacts, monuments: monuments),
              cards[key] == nil, let frame = view.session.currentFrame, let parsed = LensKey.parse(key) else { return }
        let artifact = parsed.kind == "artifact" ? artifacts.artifact(id: parsed.id) : nil
        let monument = parsed.kind == "monument" ? monuments.monuments.first { $0.id == parsed.id } : nil
        let size = view.bounds.size
        let normalized = code.center.applying(frame.displayTransform(for: .portrait, viewportSize: size))
        let point = CGPoint(x: normalized.x * size.width, y: normalized.y * size.height)

        let anchor: AnchorEntity
        if let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .any).first {
            anchor = AnchorEntity(world: hit.worldTransform)
        } else {
            // No surface found yet: 40 cm in front of the camera.
            var transform = view.cameraTransform
            transform.translation += view.cameraTransform.rotation.act([0, -0.1, -0.4])
            anchor = AnchorEntity(world: transform.matrix)
        }
        let card = makeCard(for: key)
        card.position = [0, 0.3, 0]
        anchor.addChild(card)
        add(anchor, key: key)
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        Task { [artifacts, monuments] in
            let file: URL?
            if let artifact { file = try? await artifacts.localModel(for: artifact) }
            else if let monument { file = try? await monuments.localModel(monument) }
            else { file = nil }
            guard let file, let model = try? await Entity(contentsOf: file) else { return }
            // Objects at real size (up to 60 cm, so they fit on a table); monuments as a 30 cm model.
            let sizing: RealityToolkit.Sizing = artifact?.realSizeMeters.map { .largest(min($0, 0.6)) } ?? .fit(artifact == nil ? 0.3 : 0.22)
            let holder = RealityToolkit.holder(for: model, sizing: sizing)
            holder.name = "lens:\(key)"
            anchor.addChild(holder)
            let height = holder.visualBounds(relativeTo: anchor).max.y
            card.position = [0, max(0.2, height + 0.14), 0]
            view.installGestures([.rotation, .scale], for: holder)
        }
    }

    func describe(_ key: String) -> (String, String?) {
        guard let parsed = LensKey.parse(key) else { return (key, nil) }
        if parsed.kind == "artifact", let artifact = artifacts.artifact(id: parsed.id) {
            return (artifact.title.text(language), artifact.period.text(language))
        }
        if parsed.kind == "monument", let monument = monuments.monuments.first(where: { $0.id == parsed.id }) {
            return (monument.name(language), monument.summary(language))
        }
        return (parsed.id, nil)
    }

    /// Opens what the visitor tapped: a card, or a pin on a page.
    func tap(at point: CGPoint) {
        guard let view else { return }
        var entity = view.entity(at: point)
        while let current = entity {
            if current.name.hasPrefix("lens:") {
                let key = String(current.name.dropFirst(5)).split(separator: "#").first.map(String.init)
                opened = key
                return
            }
            entity = current.parent
        }
    }

    /// Clears the cards so the visitor can scan again.
    func reset() {
        for anchor in cards.values { anchor.removeFromParent() }
        cards = [:]
        shown = []
        guess = nil
    }
}

/// A detected object or page, with what's needed to place a card on it.
nonisolated struct DetectedAnchor: Sendable {
    let id: UUID
    let name: String
    let isImage: Bool
    /// Image: physical width (x) and height (z). Object: extent.
    let size: SIMD3<Float>
    let center: SIMD3<Float>

    init?(_ anchor: ARAnchor) {
        if let image = anchor as? ARImageAnchor, let name = image.referenceImage.name {
            let size = image.referenceImage.physicalSize
            self.init(id: anchor.identifier, name: name, isImage: true,
                      size: SIMD3(Float(size.width), 0, Float(size.height)), center: .zero)
        } else if let object = anchor as? ARObjectAnchor, let name = object.referenceObject.name {
            self.init(id: anchor.identifier, name: name, isImage: false,
                      size: object.referenceObject.extent, center: object.referenceObject.center)
        } else {
            return nil
        }
    }

    init(id: UUID, name: String, isImage: Bool, size: SIMD3<Float>, center: SIMD3<Float>) {
        self.id = id
        self.name = name
        self.isImage = isImage
        self.size = size
        self.center = center
    }
}

/// Receives camera frames and anchors on a background queue; reports back on the main actor.
final class LensSessionDelegate: NSObject, ARSessionDelegate {
    var onMatch: (FeaturePrintIndex.Match?) -> Void = { _ in }
    /// Every object found steadily in this look, the whole view swept (several at once).
    var onMatches: ([FeaturePrintIndex.Match]) -> Void = { _ in }
    var onAnchors: ([DetectedAnchor]) -> Void = { _ in }
    var onCode: (CodeSighting?) -> Void = { _ in }

    private let queue = DispatchQueue(label: "net.alqami.lens", qos: .userInitiated)
    private nonisolated let index: FeaturePrintIndex
    private nonisolated let gate = FrameGate()
    private nonisolated let codes = CodeReader()
    nonisolated let recognizers = RecognizerBox()

    init(index: FeaturePrintIndex) {
        self.index = index
    }

    func attach(to session: ARSession) {
        session.delegateQueue = queue
        session.delegate = self
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard gate.shouldProcess(frame.timestamp) else { return }
        // Alqami 8's DINOv2 first (it knows the collection from every side); Vision feature prints for the rest,
        // including the monuments. Portrait: the sensor image is turned right.
        var match = recognizers.dino?.match(frame.capturedImage, orientation: .right)
        // The sweep: one of four overlapping corners each look, so objects beside the middle are found too.
        var found: [FeaturePrintIndex.Match] = match.map { [$0] } ?? []
        if let dino = recognizers.dino, let corner = gate.nextCorner(),
           let extra = dino.match(frame.capturedImage, orientation: .right, region: corner), extra.key != match?.key {
            found.append(extra)
        }
        let steadyMany = gate.seen(found)
        if match == nil, index.count > 0 {
            let region = CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
            match = FeaturePrintIndex.featurePrint(of: frame.capturedImage, orientation: .right, region: region)
                .flatMap { index.match($0) }
        }
        let steady = gate.steady(match)
        let code = codes.read(frame.capturedImage)
        Task { @MainActor in
            self.onMatch(steady)
            if !steadyMany.isEmpty { self.onMatches(steadyMany) }
            if let code { self.onCode(code) }
        }
    }

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        let found = anchors.compactMap(DetectedAnchor.init)
        guard !found.isEmpty else { return }
        Task { @MainActor in self.onAnchors(found) }
    }
}

/// The recognisers the camera queue reads, set from the main actor once loaded.
nonisolated final class RecognizerBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _dino: DinoRecognizer?

    var dino: DinoRecognizer? { lock.withLock { _dino } }

    func setDino(_ dino: DinoRecognizer?) { lock.withLock { _dino = dino } }
}

/// About two recognitions a second, and a match only counts after three in a row agree.
nonisolated final class FrameGate: @unchecked Sendable {
    private let lock = NSLock()
    private var last: TimeInterval = 0
    private var streakKey: String?
    private var streak = 0

    func shouldProcess(_ timestamp: TimeInterval) -> Bool {
        lock.withLock {
            guard timestamp - last > 0.45 else { return false }
            last = timestamp
            return true
        }
    }

    private var corner = 0
    private var sightings: [String: [TimeInterval]] = [:]

    /// The next corner of the sweep (overlapping 60% squares).
    func nextCorner() -> CGRect? {
        lock.withLock {
            let corners = [CGRect(x: 0, y: 0, width: 0.6, height: 0.6), CGRect(x: 0.4, y: 0, width: 0.6, height: 0.6),
                           CGRect(x: 0, y: 0.4, width: 0.6, height: 0.6), CGRect(x: 0.4, y: 0.4, width: 0.6, height: 0.6)]
            corner = (corner + 1) % corners.count
            return corners[corner]
        }
    }

    /// Objects seen at least twice in the last three seconds (anywhere in the view): steady enough to label.
    func seen(_ matches: [FeaturePrintIndex.Match]) -> [FeaturePrintIndex.Match] {
        lock.withLock {
            let now = Date().timeIntervalSinceReferenceDate
            var steady: [FeaturePrintIndex.Match] = []
            for match in matches {
                var times = (sightings[match.key] ?? []).filter { now - $0 < 3 }
                times.append(now)
                sightings[match.key] = times
                if times.count >= 2 { steady.append(match) }
            }
            return steady
        }
    }

    func steady(_ match: FeaturePrintIndex.Match?) -> FeaturePrintIndex.Match? {
        lock.withLock {
            if match?.key == streakKey { streak += 1 } else { streakKey = match?.key; streak = 1 }
            return streak >= 3 ? match : nil
        }
    }
}
