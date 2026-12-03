import ARKit
import Combine
import AVFoundation
import CoreLocation
import CoreMotion
import Observation
import RealityKit
import SpriteKit
import SwiftUI
import UIKit

/// Iraq around you: every monument where it really is. Near ones stand at their real size on their real spot; far
/// ones are beacons on the horizon in their true direction, with the distance. Where Apple's geo tracking covers the
/// street (ARKit matches the camera against Apple Maps' Look Around imagery), the near ones are pinned with
/// ARGeoAnchor to within a metre or two; elsewhere (most of Iraq today) GPS and the compass place them.
/// Point the phone at one, or walk up to it, and its record comes up.
struct GeoARView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(MonumentStore.self) private var monuments
    @State private var model = GeoARModel()
    @State private var opened: Monument?

    var body: some View {
        ZStack {
            GeoARContainer(model: model, monuments: monuments, language: settings.language)
                .arSurface()
                .onTapGesture { if let id = model.focus?.id { opened = monuments.monuments.first { $0.id == id } } }
            Circle()
                .strokeBorder(.white.opacity(model.focus == nil ? 0.5 : 1), lineWidth: model.focus == nil ? 1.5 : 3)
                .frame(width: model.focus == nil ? 34 : 46, height: model.focus == nil ? 34 : 46)
                .shadow(radius: 3)
                .animation(.snappy, value: model.focus)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(settings.t("العراق من حولك", "Iraq around you")).font(.headline)
                    Label(trackingText, systemImage: model.mode == .apple ? "location.viewfinder" : "location.north.line")
                        .font(.caption)
                    if let altitude = model.altitude {
                        Label(settings.t("الارتفاع عن سطح البحر \(Int(altitude)) م", "\(Int(altitude)) m above sea level"), systemImage: "barometer")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    if model.mode == .compass, model.appleUnavailableHere {
                        Text(settings.t("تتبّع Apple الجغرافي الدقيق غير متاح هنا بعد، فالموقع من GPS والبوصلة.",
                                        "Apple's precise geo tracking doesn't cover this place yet, so GPS and the compass place things."))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .trailing) {
            // The radar (SpriteKit): every place around you, turning with the phone.
            if model.ready {
                SpriteView(scene: model.radar, options: [.allowsTransparency])
                    .frame(width: 130, height: 130)
                    .clipShape(Circle())
                    .glassEffect(.regular, in: Circle())
                    .padding(.trailing, Theme.Spacing.l)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                if let focus = model.focus {
                    Button { opened = monuments.monuments.first { $0.id == focus.id } } label: {
                        HStack(spacing: Theme.Spacing.m) {
                            Image(systemName: "location.north.fill")
                                .rotationEffect(.degrees(focus.bearing - model.heading))
                                .font(.title2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(focus.title).font(.headline).lineLimit(1)
                                Text(distanceText(focus.distance) + " · " + compassText(focus.bearing))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .glassPanel()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if model.ready {
                    Text(settings.t("وجّه الدائرة إلى منارة أو معلم لترى ما هو وكم يبعد.", "Aim the circle at a beacon or a monument to see what it is and how far."))
                        .font(.caption).glassPanel()
                }
            }
            .padding(Theme.Spacing.l)
            .animation(.snappy, value: model.focus)
        }
        .sheet(item: $opened) { monument in
            NavigationStack { MonumentDetailView(monument: monument) }
        }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private var trackingText: String {
        switch model.mode {
        case .apple:
            switch model.geoState {
            case .localized: return settings.t("تتبّع Apple الجغرافي: محدّد بدقة", "Apple geo tracking: located precisely")
            case .localizing: return settings.t("تتبّع Apple الجغرافي: وجّه الكاميرا إلى المباني…", "Apple geo tracking: point at the buildings…")
            default: return settings.t("تتبّع Apple الجغرافي: يبدأ…", "Apple geo tracking: starting…")
            }
        case .compass:
            if let accuracy = model.accuracy {
                return settings.t("GPS والبوصلة · ±\(Int(accuracy)) م", "GPS and compass · ±\(Int(accuracy)) m")
            }
            return settings.t("ينتظر موقعك…", "Waiting for your location…")
        }
    }

    private func distanceText(_ meters: Double) -> String {
        let ar = settings.language == .ar
        if meters < 1_000 { return ar ? "\(Int(meters)) م" : "\(Int(meters)) m" }
        let km = meters / 1_000
        return km < 10 ? String(format: ar ? "%.1f كم" : "%.1f km", km) : (ar ? "\(Int(km)) كم" : "\(Int(km)) km")
    }

    private func compassText(_ bearing: Double) -> String {
        let ar = ["الشمال", "الشمال الشرقي", "الشرق", "الجنوب الشرقي", "الجنوب", "الجنوب الغربي", "الغرب", "الشمال الغربي"]
        let en = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
        let index = Int((bearing + 22.5).truncatingRemainder(dividingBy: 360) / 45) % 8
        return settings.language == .ar ? "نحو " + ar[index] : "to the " + en[index]
    }
}

@Observable
final class GeoARModel {
    enum Mode { case apple, compass }

    struct Focus: Equatable {
        let id: String
        let title: String
        let distance: Double
        let bearing: Double
    }

    private(set) var mode: Mode = .compass
    private(set) var geoState: ARGeoTrackingStatus.State = .notAvailable
    private(set) var appleUnavailableHere = false
    private(set) var accuracy: Double?
    private(set) var ready = false
    private(set) var focus: Focus?
    /// Which way the phone faces, degrees from true north.
    private(set) var heading: Double = 0
    /// Metres above sea level, from the barometer and GPS (Core Motion).
    private(set) var altitude: Double?
    @ObservationIgnored let radar = GeoRadarScene()
    @ObservationIgnored private let ping = GeoPing()
    @ObservationIgnored private let altimeter = CMAltimeter()

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private let location = LocationService()
    @ObservationIgnored private var monuments: [Monument] = []
    @ObservationIgnored private var language: AppLanguage = .ar
    @ObservationIgnored private var updates: Cancellable?
    @ObservationIgnored private var coaching: ARCoachingOverlayView?
    @ObservationIgnored private var checkedApple = false
    /// Where the world frame meets the Earth: a point in ARKit's frame and its coordinate.
    @ObservationIgnored private var origin: (position: SIMD3<Float>, coordinate: CLLocationCoordinate2D, accuracy: Double)?
    @ObservationIgnored private var lastGeoQuery = Date.distantPast
    @ObservationIgnored private var root = AnchorEntity(world: .zero)
    @ObservationIgnored private var beacons: [String: (entity: Entity, label: Entity, scale: Float, distance: Double, bearing: Double)] = [:]
    @ObservationIgnored private var sites: [String: AnchorEntity] = [:]
    @ObservationIgnored private var loadingSites: Set<String> = []
    @ObservationIgnored private var card: Entity?
    @ObservationIgnored private var modelURL: ((Monument) async throws -> URL)?

    /// Closer than this, a monument stands at its real size on its spot; farther, it's a beacon.
    static let siteRadius: Double = 600

    func start(in view: ARView, monuments store: MonumentStore, language: AppLanguage) {
        self.view = view
        self.monuments = store.monuments
        self.language = language
        modelURL = { monument in try await store.localModel(monument) }
        location.start()
        radar.provider = { [weak self] in
            guard let self else { return ([], 0, nil) }
            return (beacons.map { ($0.key, $0.value.bearing, $0.value.distance) }, heading, focus?.id)
        }
        if CMAltimeter.isAbsoluteAltitudeAvailable() {
            altimeter.startAbsoluteAltitudeUpdates(to: .main) { @Sendable [weak self] data, _ in
                guard let meters = data?.altitude else { return }
                Task { @MainActor in self?.altitude = meters }
            }
        }
        // Compass tracking straight away; Apple's geo tracking takes over if it covers this place.
        runCompass()
        view.scene.addAnchor(root)
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.tick() }
    }

    func stop() {
        updates?.cancel()
        altimeter.stopAbsoluteAltitudeUpdates()
        ping.stop()
        location.stop()
        coaching?.removeFromSuperview()
        view?.session.pause()
    }

    private func runCompass() {
        guard let view else { return }
        let config = RealityToolkit.worldTracking(for: view, heading: true)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        mode = .compass
    }

    /// ARGeoTrackingConfiguration: needs a GPS device (A12 or later) and Apple's street imagery for this place.
    private func tryApple(at coordinate: CLLocationCoordinate2D) {
        guard !checkedApple else { return }
        checkedApple = true
        guard ARGeoTrackingConfiguration.isSupported else { appleUnavailableHere = true; return }
        Task {
            let available = await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
                ARGeoTrackingConfiguration.checkAvailability(at: coordinate) { @Sendable available, _ in done.resume(returning: available) }
            }
            guard available, let view else { appleUnavailableHere = true; return }
            let config = ARGeoTrackingConfiguration()
            config.planeDetection = [.horizontal]
            config.environmentTexturing = .automatic
            view.session.run(config, options: [.resetTracking, .removeExistingAnchors])
            mode = .apple
            clearAll()
            // Apple's own guidance to point at buildings until it has matched them.
            let overlay = ARCoachingOverlayView()
            overlay.session = view.session
            overlay.goal = .geoTracking
            overlay.activatesAutomatically = true
            overlay.frame = view.bounds
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(overlay)
            coaching = overlay
        }
    }

    private func clearAll() {
        root.removeFromParent()
        root = AnchorEntity(world: .zero)
        view?.scene.addAnchor(root)
        beacons = [:]
        for anchor in sites.values { anchor.removeFromParent() }
        sites = [:]
        loadingSites = []
        card = nil
        origin = nil
        focus = nil
        ready = false
    }

    // MARK: Every frame

    private func tick() {
        guard let view, let frame = view.session.currentFrame else { return }
        let camera = view.cameraTransform
        let forward = camera.rotation.act([0, 0, -1])
        heading = (atan2(Double(forward.x), Double(-forward.z)) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)

        if let here = location.location, here.horizontalAccuracy >= 0 {
            accuracy = here.horizontalAccuracy
            tryApple(at: here.coordinate)
        }

        switch mode {
        case .apple:
            geoState = frame.geoTrackingStatus?.state ?? .notAvailable
            // Once matched to Apple's imagery, ask where the camera is on Earth every few seconds.
            if geoState == .localized, Date().timeIntervalSince(lastGeoQuery) > 3 {
                lastGeoQuery = Date()
                let point = camera.translation
                view.session.getGeoLocation(forPoint: point) { @Sendable [weak self] coordinate, _, error in
                    guard error == nil else { return }
                    Task { @MainActor in self?.setOrigin(point - [0, 1.5, 0], coordinate, accuracy: 3) }
                }
            }
        case .compass:
            if let here = location.location, here.horizontalAccuracy >= 0, here.horizontalAccuracy < 65 {
                var ground = camera.translation
                ground.y -= 1.5
                setOrigin(ground, here.coordinate, accuracy: here.horizontalAccuracy)
            }
        }
        track(camera: camera.translation, forward: forward)
    }

    /// A new fix: lay everything out again if it moved the Earth under us by more than a few metres.
    private func setOrigin(_ position: SIMD3<Float>, _ coordinate: CLLocationCoordinate2D, accuracy: Double) {
        if let origin {
            // Where the old origin thinks this point is, against where the new fix says.
            let drift = GeoMath.eastNorth(from: origin.coordinate, to: coordinate)
            let walked = position - origin.position
            let error = simd_length(SIMD2(drift.x - Double(walked.x), drift.y + Double(walked.z)))
            guard error > max(8, accuracy * 0.5) || accuracy < origin.accuracy * 0.5 else { return }
        }
        origin = (position, coordinate, accuracy)
        layout()
    }

    private func layout() {
        guard let origin else { return }
        ready = true
        // The nearest twenty: beacons, or the real thing when near.
        let placed = monuments.map { monument -> (Monument, SIMD2<Double>) in
            (monument, GeoMath.eastNorth(from: origin.coordinate, to: CLLocationCoordinate2D(latitude: monument.latitude, longitude: monument.longitude)))
        }
        .sorted { simd_length($0.1) < simd_length($1.1) }
        .prefix(20)

        for (monument, offset) in placed {
            let distance = simd_length(offset)
            let bearing = (atan2(offset.x, offset.y) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
            if distance < Self.siteRadius { placeSite(monument, offset: offset) }
            placeBeacon(monument, offset: offset, distance: distance, bearing: bearing, near: distance < Self.siteRadius)
        }
    }

    /// A far monument: a light column on the horizon in its true direction, closer than it really is so it stays
    /// in view, with its name and distance on top.
    private func placeBeacon(_ monument: Monument, offset: SIMD2<Double>, distance: Double, bearing: Double, near: Bool) {
        guard let origin else { return }
        // Shown between 25 m and 120 m away, farther for farther places.
        let shown = near ? min(distance, 60) : min(120, 25 + 30 * log10(distance / 1_000 + 1))
        let direction = distance > 0.5 ? offset / distance : SIMD2(0, 1)
        let ground = origin.position + SIMD3(Float(direction.x * shown), 0, Float(-direction.y * shown))
        let scale = Float(shown) * 0.55
        let columnHeight = Float(shown) * (near ? 0.3 : 0.12)

        if let beacon = beacons[monument.id] {
            beacon.entity.move(to: Transform(translation: ground), relativeTo: root, duration: 0.6)
            beacons[monument.id] = (beacon.entity, beacon.label, scale, distance, bearing)
            return
        }
        let entity = Entity()
        entity.position = ground
        var glow = UnlitMaterial(color: UIColor(white: 1, alpha: 1))
        glow.blending = .transparent(opacity: 0.55)
        let width = max(0.05, Float(shown) * 0.004)
        let column = ModelEntity(mesh: .generateBox(width: width, height: columnHeight, depth: width), materials: [glow])
        column.position.y = columnHeight / 2
        entity.addChild(column)
        let label = RealityToolkit.label(monument.name(language))
        label.scale = SIMD3(repeating: scale)
        label.position.y = columnHeight + 0.02 * scale
        entity.addChild(label)
        root.addChild(entity)
        beacons[monument.id] = (entity, label, scale, distance, bearing)
    }

    /// A near monument at its real size on its real spot: pinned with ARGeoAnchor under Apple's geo tracking,
    /// else placed by GPS and the compass.
    private func placeSite(_ monument: Monument, offset: SIMD2<Double>) {
        guard let view, let origin, sites[monument.id] == nil, !loadingSites.contains(monument.id), let modelURL else { return }
        loadingSites.insert(monument.id)
        let coordinate = CLLocationCoordinate2D(latitude: monument.latitude, longitude: monument.longitude)
        let anchor: AnchorEntity
        if mode == .apple {
            let geo = ARGeoAnchor(coordinate: coordinate)
            view.session.add(anchor: geo)
            anchor = AnchorEntity(anchor: geo)
        } else {
            anchor = AnchorEntity(world: origin.position + SIMD3(Float(offset.x), 0, Float(-offset.y)))
        }
        view.scene.addAnchor(anchor)
        sites[monument.id] = anchor
        Task {
            guard let url = try? await modelURL(monument), let model = try? await Entity(contentsOf: url) else { return }
            let holder = RealityToolkit.holder(for: model, sizing: .height(monument.realHeight))
            holder.components.set(OpacityComponent(opacity: 0.85))
            anchor.addChild(holder)
            var start = holder.transform
            start.scale = SIMD3(start.scale.x, 0.01, start.scale.z)
            let end = holder.transform
            holder.transform = start
            holder.move(to: end, relativeTo: anchor, duration: 1.4, timingFunction: .easeOut)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    // MARK: Pointing and reaching

    private func track(camera: SIMD3<Float>, forward: SIMD3<Float>) {
        guard let view, ready else { return }
        let middle = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        var best: (id: String, score: CGFloat)?
        for (id, beacon) in beacons {
            // Walked right up to it (within 15 m of its real spot): it wins.
            if beacon.distance < 15 {
                best = (id, -1_000)
                break
            }
            let point = beacon.label.position(relativeTo: nil)
            let toward = point - camera
            guard simd_dot(toward, forward) > 0, let screen = view.project(point) else { continue }
            let offset = hypot(screen.x - middle.x, screen.y - middle.y)
            guard offset < 70 else { continue }
            if best == nil || offset < best!.score { best = (id, offset) }
        }

        guard let best, let beacon = beacons[best.id], let monument = monuments.first(where: { $0.id == best.id }) else {
            if focus != nil { focus = nil; card?.removeFromParent(); card = nil }
            return
        }
        let next = Focus(id: best.id, title: monument.name(language), distance: beacon.distance, bearing: beacon.bearing)
        guard next.id != focus?.id else {
            if next != focus { focus = next }
            return
        }
        focus = next
        // A soft ping from where it is (HRTF through AVAudioEnvironmentNode).
        ping.play(towards: (beacon.bearing - heading) * .pi / 180)
        card?.removeFromParent()
        var rows: [String] = []
        if let summary = monument.summary(language) { rows.append(String(summary.prefix(120))) }
        rows.append((language == .ar ? "الارتفاع" : "Height") + ": \(Int(monument.realHeight)) " + (language == .ar ? "م" : "m"))
        if monument.isWorldHeritage { rows.append(language == .ar ? "موقع تراث عالمي (يونسكو)" : "UNESCO World Heritage Site") }
        let card = RealityToolkit.infoCard(title: monument.name(language), rows: rows)
        card.scale = SIMD3(repeating: beacon.scale * 0.35)
        card.position = beacon.label.position + [0, 0.1 * beacon.scale, 0]
        beacon.entity.addChild(card)
        self.card = card
        UISelectionFeedbackGenerator().selectionChanged()
        AccessibilityPrefs.describe(ar: monument.name(.ar), en: monument.name(.en))
    }
}

private struct GeoARContainer: UIViewRepresentable {
    let model: GeoARModel
    let monuments: MonumentStore
    let language: AppLanguage

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        model.start(in: view, monuments: monuments, language: language)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
