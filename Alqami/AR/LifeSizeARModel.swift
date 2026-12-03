import ARKit
import ReplayKit
import AVFoundation
import Combine
import CoreLocation
import Observation
import RealityKit
import UIKit

/// Something that can stand in the room at its real size: a monument, a statue, an artifact or a scan.
struct Placeable: Identifiable {
    let id: String
    let title: String
    let subtitle: String?
    /// Its real size.
    let sizing: RealityToolkit.Sizing
    /// Real height in metres when known, for the "step back" hint.
    let realHeight: Double?
    /// Where it really stands, for on-site AR.
    let site: CLLocationCoordinate2D?
    /// Shown under the title, e.g. that the hidden sides are an AI reconstruction.
    let note: String?
    let load: () async throws -> URL
    /// Read aloud from the object itself, with spatial audio ("Hear it from the object").
    var narration: String? = nil
}

@Observable
final class LifeSizeARModel {
    enum Status: Equatable {
        case starting
        case loading
        case aim
        case placed
        case onSite
        case failed(String)
        case unsupported
        case cameraDenied
    }

    enum Scale: Equatable { case real, tabletop, giant }

    let item: Placeable
    private(set) var status: Status = .starting
    private(set) var scale: Scale = .real
    private(set) var isGeo = false
    /// Hour of the day for the sun (5...19).
    var sunHour: Double = 15 { didSet { if let sun { RealityToolkit.aim(sun, hour: sunHour) } } }
    /// Compass error fix in degrees for on-site AR (drag sideways).
    var headingCorrection: Double = 0 { didSet { applyGeo() } }
    private(set) var distanceToSite: CLLocationDistance?
    private(set) var flash = false
    /// The visitor's hand: pinch and move sideways to turn the model, up and down to resize it.
    let hands = HandGestures()
    /// The camera's own report, shown when the visitor holds a finger on the title (to find a black camera's cause).
    private(set) var diagnostics = ""
    @ObservationIgnored private let handDelegate = HandSessionDelegate()
    /// The camera didn't start even after the fallbacks: the screen offers "Try again".
    private(set) var cameraStuck = false
    /// The camera runs but the screen still shows black (RealityKit's drawing failed): the screen rebuilds itself
    /// with a brand-new AR view, and after that offers Apple's own AR viewer.
    private(set) var pictureBlack = false
    /// The camera picture drawn by the app itself, behind a see-through AR view, once RealityKit's showed black.
    private(set) var backdrop: UIImage?

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private var source: Entity?
    @ObservationIgnored private var holder: ModelEntity?
    @ObservationIgnored private var anchor: AnchorEntity?
    @ObservationIgnored private var geoAnchor: AnchorEntity?
    @ObservationIgnored private var sun: DirectionalLight?
    @ObservationIgnored private let reticle = LifeSizeARModel.makeReticle()
    @ObservationIgnored private var reticleAnchor = AnchorEntity(world: .zero)
    @ObservationIgnored private var frameUpdates: (any Cancellable)?
    @ObservationIgnored private var lastLocation: CLLocation?

    init(item: Placeable) {
        self.item = item
    }

    // MARK: Lifecycle

    func start(in view: ARView) {
        self.view = view
        guard ARWorldTrackingConfiguration.isSupported else { status = .unsupported; return }
        if RealityToolkit.cameraBlocked { status = .cameraDenied; return }

        let config = RealityToolkit.worldTracking(for: view)
        self.config = config
        // Started at once, exactly like Reality mode (whose camera shows): no delay, no coaching overlay on top.
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
        Task { [weak self] in await self?.checkPicture() }

        let sunAnchor = AnchorEntity(world: .zero)
        let sun = RealityToolkit.makeSun(hour: sunHour)
        sunAnchor.addChild(sun)
        view.scene.addAnchor(sunAnchor)
        self.sun = sun

        reticleAnchor.addChild(reticle)
        reticle.isEnabled = false
        view.scene.addAnchor(reticleAnchor)

        frameUpdates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in
            self?.moveReticle()
        }
        handDelegate.onHand = { [weak self] reading in self?.hands.handle(reading) }
        handDelegate.onStatus = { [weak self] line in self?.diagnostics = line }
        handDelegate.onCamera = { [weak self] picture in self?.backdrop = UIImage(cgImage: picture) }
        HandEverywhere.showOnly(in: view) // this screen's own pinch controls move things
        handDelegate.attach(to: view.session)
        // Always, from the start: RealityKit's own camera background has stayed black on visitors' iPhones while the
        // camera itself works (Reality mode, which draws the camera itself, shows it), so this screen draws it too.
        hands.onDrag = { [weak self] delta in self?.handDrag(delta) }

        status = .loading
        Task { await loadModel() }
    }

    /// "Try again" after the camera failed to start.
    func retryCamera() {
        guard let view, let config = self.config else { return }
        cameraStuck = false
        ARCameraWatchdog.restart(view.session, with: config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
    }

    /// Two and a half seconds in: if the camera sees light but the screen is black, the drawing failed.
    private func checkPicture() async {
        try? await Task.sleep(for: .milliseconds(2500))
        guard let view, let frame = view.session.currentFrame else { return }
        let camera = FrameMeter.brightness(frame.capturedImage)
        guard camera > 0.08 else { return } // a dark room, or the lens covered
        let shown = await withCheckedContinuation { (done: CheckedContinuation<Double, Never>) in
            view.snapshot(saveToHDR: false) { image in done.resume(returning: image.map(Self.brightness) ?? -1) }
        }
        diagnostics += String(format: " · screen %.2f", shown)
        if shown >= 0, shown < 0.025 {
            pictureBlack = true
            drawCameraOurselves()
        }
    }

    /// Like Reality mode: the app draws the camera picture itself, and the AR view on top becomes see-through, so
    /// the model still stands in the room even when RealityKit's own camera background stays black.
    func drawCameraOurselves() {
        guard let view else { return }
        view.environment.background = .color(.clear)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.layer.isOpaque = false
        // (The camera picture itself is drawn by CameraPicture, which the AR view pool attached.)
    }

    /// Mean brightness of an image, drawn down to 8 × 8.
    private static func brightness(_ image: UIImage) -> Double {
        guard let cg = image.cgImage else { return -1 }
        var pixels = [UInt8](repeating: 0, count: 64 * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 32,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: 8, height: 8))
            return true
        }
        guard drawn else { return -1 }
        var sum = 0
        for i in 0..<64 { sum += Int(pixels[i * 4]) + Int(pixels[i * 4 + 1]) + Int(pixels[i * 4 + 2]) }
        return Double(sum) / (64 * 3 * 255)
    }

    // MARK: More AR: recording, people occlusion, a person for scale, the object's own voice

    private(set) var recording = false
    private(set) var occlusion = false
    private(set) var scaleFigure = false
    private(set) var speaking = false
    private(set) var toast: String?
    @ObservationIgnored private var figure: Entity?

    /// People walking in front of the model hide it, as they would a real statue (A12 and later).
    var canOcclude: Bool { ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) }

    func toggleOcclusion() {
        guard let view, let config, canOcclude else { return }
        occlusion.toggle()
        if occlusion {
            config.frameSemantics.insert(.personSegmentationWithDepth)
        } else {
            config.frameSemantics.remove(.personSegmentationWithDepth)
        }
        view.session.run(config)
    }

    /// A 1.75 m figure beside the object, so its size reads at a glance (real size only).
    func toggleFigure() {
        guard let anchor, let holder, scale == .real else { return }
        let show = !scaleFigure
        toggleFigureOff()
        guard show else { return }
        let person = Self.makeFigure()
        let bounds = holder.visualBounds(relativeTo: anchor)
        person.position = [bounds.max.x + 0.5, 0, bounds.center.z]
        anchor.addChild(person)
        figure = person
        scaleFigure = true
    }

    private func toggleFigureOff() {
        scaleFigure = false
        figure?.removeFromParent()
        figure = nil
    }

    private static func makeFigure() -> Entity {
        let person = Entity()
        var material = UnlitMaterial(color: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))
        material.blending = .transparent(opacity: 0.55)
        let parts: [(MeshResource, SIMD3<Float>)] = [
            (.generateBox(width: 0.34, height: 0.86, depth: 0.2, cornerRadius: 0.08), [0, 0.43, 0]),
            (.generateBox(width: 0.44, height: 0.62, depth: 0.24, cornerRadius: 0.1), [0, 1.17, 0]),
            (.generateSphere(radius: 0.115), [0, 1.635, 0]),
        ]
        for (mesh, position) in parts {
            let piece = ModelEntity(mesh: mesh, materials: [material])
            piece.position = position
            person.addChild(piece)
        }
        let label = ModelEntity(mesh: .generateText("1.75 m", extrusionDepth: 0.002, font: .systemFont(ofSize: 0.08, weight: .semibold)),
                                materials: [UnlitMaterial(color: .white)])
        label.position = [-0.13, 1.82, 0]
        person.addChild(label)
        return person
    }

    /// Records the screen (camera, model and all) and saves the clip to Photos.
    func toggleRecording(savedMessage: String) {
        let recorder = RPScreenRecorder.shared()
        if recording {
            let url = FileManager.default.temporaryDirectory.appending(path: "alqami-\(UUID().uuidString).mp4")
            recorder.stopRecording(withOutput: url) { [weak self] error in
                Task { @MainActor in
                    self?.recording = false
                    guard error == nil else { return }
                    UISaveVideoAtPathToSavedPhotosAlbum(url.path(), nil, nil, nil)
                    self?.show(savedMessage)
                }
            }
        } else {
            guard recorder.isAvailable else { return }
            recorder.isMicrophoneEnabled = false
            recorder.startRecording { [weak self] error in
                Task { @MainActor in self?.recording = error == nil }
            }
        }
    }

    /// The object tells its own story, its voice coming from where it stands (RealityKit spatial audio): walk
    /// around it and the voice stays with it.
    func toggleVoice() {
        guard let holder else { return }
        if speaking {
            holder.stopAllAudio()
            speaking = false
            return
        }
        guard let text = item.narration ?? item.subtitle.map({ "\(item.title). \($0)" }) else { return }
        speaking = true
        Task { [weak self] in
            guard let url = await SpatialVoice.render(String(text.prefix(700))),
                  let resource = try? AudioFileResource.load(contentsOf: url, inputMode: .spatial) else {
                self?.speaking = false
                return
            }
            holder.components.set(SpatialAudioComponent())
            let playback = holder.playAudio(resource)
            playback.completionHandler = { [weak self] in Task { @MainActor in self?.speaking = false } }
        }
    }

    private func show(_ message: String) {
        toast = message
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            if toast == message { toast = nil }
        }
    }

    func stop() {
        if recording { RPScreenRecorder.shared().stopRecording { _, _ in } }
        holder?.stopAllAudio()
        handDelegate.backdrop.isOn = false
        frameUpdates?.cancel()
        frameUpdates = nil
        view?.session.pause()
    }

    private func loadModel() async {
        do {
            let url = try await item.load()
            source = try await Entity(contentsOf: url)
            if status == .loading { status = .aim }
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    // MARK: Placing

    /// Places (or moves) the model where the visitor tapped, on the floor or a table.
    func place(at point: CGPoint) {
        guard let view, source != nil, !isGeo else { return }
        guard let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        if let anchor {
            anchor.setTransformMatrix(hit.worldTransform, relativeTo: nil)
        } else {
            let anchor = AnchorEntity(world: hit.worldTransform)
            view.scene.addAnchor(anchor)
            self.anchor = anchor
            rebuild()
        }
        reticle.isEnabled = false
        status = .placed
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        let height = item.realHeight.map { $0 >= 1 ? "\(Int($0.rounded())) m" : "\(Int(($0 * 100).rounded())) cm" } ?? ""
        AccessibilityPrefs.describe(ar: "وُضع \(item.title) بحجمه الحقيقي \(height) أمامك. تجوّل حوله.",
                                    en: "\(item.title) is placed in front of you at its real size, \(height). Walk around it.")
    }

    func placeInCenter() {
        guard let view else { return }
        place(at: CGPoint(x: view.bounds.midX, y: view.bounds.midY))
    }

    private func handDrag(_ delta: CGVector) {
        guard let holder else { return }
        holder.orientation = simd_quatf(angle: Float(delta.dx) * 5, axis: [0, 1, 0]) * holder.orientation
        let factor = Float(max(0.5, min(1.5, 1 - delta.dy * 2)))
        holder.scale = simd_clamp(holder.scale * factor, SIMD3(repeating: 0.02), SIMD3(repeating: 3))
    }

    /// Ten times its real size: walk beneath a statue's feet, stand inside a minaret's shadow.
    func toggleGiant() {
        scale = scale == .giant ? .real : .giant
        toggleFigureOff()
        rebuild()
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    }

    func toggleScale() {
        scale = scale == .real ? .tabletop : .real
        if scale == .tabletop { toggleFigureOff() }
        rebuild()
    }

    /// Back to exactly real size and facing the visitor.
    func resetSize() {
        scale = .real
        rebuild()
    }

    private func rebuild() {
        guard let view, let source, let anchor else { return }
        holder?.removeFromParent()
        let sizing: RealityToolkit.Sizing = scale == .tabletop ? .fit(0.6) : item.sizing
        let holder = RealityToolkit.holder(for: source.clone(recursive: true), sizing: sizing)
        if scale == .giant { holder.scale *= 10 } // walk beneath it
        RealityToolkit.addContactShadow(to: holder)
        // Face the camera.
        let camera = view.cameraTransform.translation
        let here = anchor.position(relativeTo: nil)
        holder.orientation = simd_quatf(angle: atan2(camera.x - here.x, camera.z - here.z), axis: [0, 1, 0])
        anchor.addChild(holder)
        view.installGestures([.rotation, .translation, .scale], for: holder)
        self.holder = holder
        if !AccessibilityPrefs.comfort { playAppear(holder) }
    }

    /// Rises out of the floor over half a second.
    private func playAppear(_ entity: Entity) {
        let end = entity.transform
        var start = end
        start.scale = end.scale * 0.01
        entity.transform = start
        entity.move(to: end, relativeTo: entity.parent, duration: 0.6, timingFunction: .easeOut)
    }

    private func moveReticle() {
        guard let view, anchor == nil, !isGeo, source != nil else { return }
        let center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        if let hit = view.raycast(from: center, allowing: .estimatedPlane, alignment: .horizontal).first {
            reticleAnchor.setTransformMatrix(hit.worldTransform, relativeTo: nil)
            reticle.isEnabled = true
        } else {
            reticle.isEnabled = false
        }
    }

    private static func makeReticle() -> Entity {
        let ring = Entity()
        let gold = UnlitMaterial(color: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 0.9))
        for index in 0..<24 {
            let angle = Float(index) / 24 * 2 * .pi
            let dash = ModelEntity(mesh: .generateBox(width: 0.05, height: 0.002, depth: 0.012), materials: [gold])
            dash.position = SIMD3(cos(angle) * 0.25, 0, sin(angle) * 0.25)
            dash.orientation = simd_quatf(angle: -angle + .pi / 2, axis: [0, 1, 0])
            ring.addChild(dash)
        }
        return ring
    }

    // MARK: On site (GPS + compass)

    /// True when the visitor is close enough to the real place for on-site AR.
    func canGoOnSite(from location: CLLocation?) -> Bool {
        guard let location, let site = item.site else { return false }
        return location.distance(from: CLLocation(latitude: site.latitude, longitude: site.longitude)) < MonumentStore.onSiteRadius
    }

    func update(location: CLLocation) {
        lastLocation = location
        if let site = item.site {
            distanceToSite = location.distance(from: CLLocation(latitude: site.latitude, longitude: site.longitude))
        }
        if isGeo { applyGeo() }
    }

    /// Switches to true-north tracking and stands the model where it really is.
    func goOnSite() {
        guard let view else { return }
        anchor?.removeFromParent()
        anchor = nil
        holder = nil
        reticle.isEnabled = false
        let config = RealityToolkit.worldTracking(for: view, heading: true)
        self.config = config
        view.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        isGeo = true
        status = .onSite
        Task {
            try? await Task.sleep(for: .seconds(1.5)) // let the compass settle
            applyGeo()
        }
    }

    private func applyGeo() {
        guard isGeo, let view, let source, let site = item.site, let here = lastLocation,
              here.horizontalAccuracy >= 0, here.horizontalAccuracy < 60 else { return }
        let offset = GeoMath.eastNorth(from: here.coordinate, to: site)
        let placement = GeoMath.displayPlacement(offset: offset)

        var ground = view.cameraTransform.translation
        ground.y -= 1.5
        if geoAnchor == nil {
            let anchor = AnchorEntity(world: ground)
            view.scene.addAnchor(anchor)
            geoAnchor = anchor
            let holder = RealityToolkit.holder(for: source.clone(recursive: true), sizing: item.sizing)
            anchor.addChild(holder)
            self.holder = holder
        } else {
            geoAnchor?.position = ground
        }
        geoAnchor?.orientation = simd_quatf(angle: Float(-headingCorrection * .pi / 180), axis: [0, 1, 0])
        holder?.position = placement.position
        holder?.scale = SIMD3(repeating: placement.scale)
    }

    // MARK: Photo

    func takePhoto() {
        let backdrop = CameraPicture.shared.image
        view?.snapshot(saveToHDR: false) { image in
            guard let image else { return }
            UIImageWriteToSavedPhotosAlbum(Self.compose(image, over: backdrop), nil, nil, nil)
        }
        flash = true
        Task {
            try? await Task.sleep(for: .milliseconds(180))
            flash = false
        }
    }

    /// The AR snapshot over the camera picture the app draws itself (scaled to fill, like the screen).
    private static func compose(_ shot: UIImage, over camera: UIImage?) -> UIImage {
        guard let camera else { return shot }
        let size = shot.size
        return UIGraphicsImageRenderer(size: size).image { _ in
            let scale = max(size.width / camera.size.width, size.height / camera.size.height)
            let drawn = CGSize(width: camera.size.width * scale, height: camera.size.height * scale)
            camera.draw(in: CGRect(x: (size.width - drawn.width) / 2, y: (size.height - drawn.height) / 2,
                                   width: drawn.width, height: drawn.height))
            shot.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// How far to step back to see the whole thing at real size (about 30° up the screen).
    var stepBackMeters: Int? {
        guard scale == .real, let height = item.realHeight, height > 2.5 else { return nil }
        return Int((height * 1.3).rounded())
    }
}

/// Speech rendered to a sound file, for RealityKit's spatial audio.
nonisolated enum SpatialVoice {
    private final class Writer: @unchecked Sendable {
        var file: AVAudioFile?
        var finished = false
        let synthesizer = AVSpeechSynthesizer()
    }

    static func render(_ text: String) async -> URL? {
        let arabic = text.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
        let prefix = arabic ? "ar" : "en"
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(prefix) }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voices.first { $0.quality == .premium } ?? voices.first { $0.quality == .enhanced }
            ?? AVSpeechSynthesisVoice(language: arabic ? "ar-SA" : "en-US")
        let url = FileManager.default.temporaryDirectory.appending(path: "voice-\(UUID().uuidString).caf")
        let writer = Writer()
        return await withCheckedContinuation { (done: CheckedContinuation<URL?, Never>) in
            writer.synthesizer.write(utterance) { buffer in
                guard !writer.finished, let pcm = buffer as? AVAudioPCMBuffer else { return }
                if pcm.frameLength == 0 {
                    writer.finished = true
                    writer.file = nil // closes the file
                    done.resume(returning: url)
                    return
                }
                if writer.file == nil {
                    writer.file = try? AVAudioFile(forWriting: url, settings: pcm.format.settings,
                                                   commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
                }
                try? writer.file?.write(from: pcm)
            }
        }
    }
}
