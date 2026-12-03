import ARKit
import AVFoundation
import RealityKit
import UIKit

/// RealityKit building blocks shared by every AR room.
enum RealityToolkit {
    /// How big to show a model.
    enum Sizing: Equatable {
        /// Real size: the model's tallest side becomes `height` metres.
        case height(Double)
        /// Real size: the model's largest side becomes `meters`.
        case largest(Double)
        /// Already in metres (Object Capture scans).
        case native
        /// Fit inside a box this many metres across (tabletop and the 3D viewer).
        case fit(Double)
    }

    /// Wraps a loaded model in a holder that stands on the ground at the origin, scaled as asked, with collision
    /// for gestures and taps. The holder's scale stays 1, so gestures start from the real size.
    static func holder(for model: Entity, sizing: Sizing) -> ModelEntity {
        let bounds = model.visualBounds(relativeTo: nil)
        let extents = bounds.extents
        let largest = max(extents.x, extents.y, extents.z)
        let factor: Float
        switch sizing {
        case .height(let meters): factor = extents.y > 0 ? Float(meters) / extents.y : 1
        case .largest(let meters): factor = largest > 0 ? Float(meters) / largest : 1
        case .native: factor = 1
        case .fit(let meters): factor = largest > 0 ? Float(meters) / largest : 1
        }
        model.scale *= SIMD3(repeating: factor)
        // Centre on x/z and stand on y = 0.
        model.position = SIMD3(-bounds.center.x * factor, -bounds.min.y * factor, -bounds.center.z * factor)

        let holder = ModelEntity()
        holder.name = "holder"
        holder.addChild(model)
        let size = extents * factor
        let shape = ShapeResource.generateBox(size: size).offsetBy(translation: SIMD3(0, size.y / 2, 0))
        holder.components.set(CollisionComponent(shapes: [shape]))
        holder.components.set(InputTargetComponent())
        castShadows(holder)
        return holder
    }

    /// A soft dark pool under the object's base, so it sits on the real floor instead of floating. (RealityKit's own
    /// grounding shadows need a surface to fall on, and the AR view is see-through over the app-drawn camera picture.)
    static func addContactShadow(to holder: Entity) {
        let bounds = holder.visualBounds(relativeTo: holder)
        guard bounds.extents.x > 0, let texture = shadowTexture else { return }
        let size = max(bounds.extents.x, bounds.extents.z) * 1.45
        var material = UnlitMaterial()
        material.color = .init(tint: .black, texture: .init(texture))
        material.blending = .transparent(opacity: 0.85)
        let shadow = ModelEntity(mesh: .generatePlane(width: size, depth: size), materials: [material])
        shadow.name = "contact-shadow"
        shadow.position = [bounds.center.x, bounds.min.y + bounds.extents.y * 0.002, bounds.center.z]
        holder.addChild(shadow)
    }

    /// A radial falloff, dark in the middle, clear at the edge.
    private static let shadowTexture: TextureResource? = {
        let size = CGSize(width: 128, height: 128)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let colors = [UIColor(white: 0, alpha: 0.75).cgColor, UIColor(white: 0, alpha: 0.35).cgColor, UIColor(white: 0, alpha: 0).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.45, 1]) else { return }
            context.cgContext.drawRadialGradient(gradient, startCenter: CGPoint(x: 64, y: 64), startRadius: 0,
                                                 endCenter: CGPoint(x: 64, y: 64), endRadius: 64, options: [])
        }
        guard let cg = image.cgImage else { return nil }
        return try? TextureResource.generate(from: cg, options: .init(semantic: .color))
    }()

    /// Soft contact shadows under every mesh, so models sit on the real floor instead of floating.
    static func castShadows(_ entity: Entity) {
        if entity.components.has(ModelComponent.self) {
            entity.components.set(GroundingShadowComponent(castsShadow: true))
        }
        for child in entity.children { castShadows(child) }
    }

    /// The sun: a directional light with real shadows. `hour` 5...19 moves it across the sky from east to west.
    static func makeSun(hour: Double = 15) -> DirectionalLight {
        let sun = DirectionalLight()
        sun.name = "sun"
        sun.light.intensity = 6_000
        sun.light.color = .white
        sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 80, depthBias: 3)
        aim(sun, hour: hour)
        return sun
    }

    /// Points the sun for an hour of the day in Iraq (rough: sunrise 6, noon high in the south, sunset 18).
    static func aim(_ sun: DirectionalLight, hour: Double) {
        let t = min(max((hour - 6) / 12, 0), 1) // 0 at sunrise, 1 at sunset
        // Where the sun is seen from: east (+x) at sunrise, south (+z, since -z is north) at noon, west (-x) at sunset.
        let around = Float(t * .pi)
        let elevation = Float(max(0.08, sin(t * .pi)) * 1.15)
        let direction = SIMD3<Float>(cos(elevation) * cos(around), sin(elevation), cos(elevation) * sin(around))
        sun.look(at: .zero, from: direction * 10, relativeTo: nil)
        // Warm light near sunrise and sunset.
        let warmth = CGFloat(1 - sin(t * .pi))
        sun.light.color = UIColor(red: 1, green: 1 - 0.25 * warmth, blue: 1 - 0.5 * warmth, alpha: 1)
        sun.light.intensity = Float(2_500 + 5_500 * sin(t * .pi))
    }

    // MARK: Floating cards

    /// A label card that always faces the visitor: title, a line of detail, and a gold edge.
    static func card(title: String, detail: String?, width: Float = 0.32) -> Entity {
        let card = Entity()
        card.name = "card"
        card.components.set(BillboardComponent())

        let titleMesh = MeshResource.generateText(title, extrusionDepth: 0.001,
                                                  font: .systemFont(ofSize: 0.026, weight: .bold),
                                                  containerFrame: CGRect(x: 0, y: 0, width: CGFloat(width - 0.04), height: 0.07),
                                                  alignment: .center, lineBreakMode: .byWordWrapping)
        let titleEntity = ModelEntity(mesh: titleMesh, materials: [UnlitMaterial(color: .white)])
        var height: Float = titleMesh.bounds.extents.y + 0.04

        var detailEntity: ModelEntity?
        if let detail, !detail.isEmpty {
            let mesh = MeshResource.generateText(detail, extrusionDepth: 0.001,
                                                 font: .systemFont(ofSize: 0.016, weight: .regular),
                                                 containerFrame: CGRect(x: 0, y: 0, width: CGFloat(width - 0.04), height: 0.09),
                                                 alignment: .center, lineBreakMode: .byTruncatingTail)
            let entity = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: UIColor(white: 0.85, alpha: 1))])
            height += mesh.bounds.extents.y + 0.012
            detailEntity = entity
        }

        let backing = ModelEntity(mesh: .generatePlane(width: width, height: height, cornerRadius: 0.018),
                                  materials: [UnlitMaterial(color: UIColor(white: 0.04, alpha: 0.88))])
        let edge = ModelEntity(mesh: .generatePlane(width: width + 0.006, height: height + 0.006, cornerRadius: 0.02),
                               materials: [UnlitMaterial(color: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))])
        edge.position.z = -0.001
        card.addChild(edge)
        card.addChild(backing)

        // Text meshes grow from their container's origin; place them from the top of the card.
        let top = height / 2 - 0.02
        let titleBounds = titleMesh.bounds
        titleEntity.position = SIMD3(-titleBounds.center.x, top - titleBounds.max.y, 0.002)
        card.addChild(titleEntity)
        if let detailEntity, let bounds = detailEntity.model?.mesh.bounds {
            detailEntity.position = SIMD3(-bounds.center.x, top - titleBounds.extents.y - 0.012 - bounds.max.y, 0.002)
            card.addChild(detailEntity)
        }

        card.components.set(CollisionComponent(shapes: [.generateBox(width: width, height: height, depth: 0.01)]))
        card.components.set(InputTargetComponent())
        return card
    }

    /// A museum label in AR: the title, then the record's fields one per line ("Period: …", "Material: …").
    static func infoCard(title: String, rows: [String], width: Float = 0.36) -> Entity {
        let card = Entity()
        card.name = "card"
        card.components.set(BillboardComponent())
        let inner = CGFloat(width - 0.04)

        let titleMesh = MeshResource.generateText(title, extrusionDepth: 0.001,
                                                  font: .systemFont(ofSize: 0.024, weight: .bold),
                                                  containerFrame: CGRect(x: 0, y: 0, width: inner, height: 0.065),
                                                  alignment: .center, lineBreakMode: .byWordWrapping)
        let bodyText = rows.prefix(7).joined(separator: "\n")
        let bodyMesh = bodyText.isEmpty ? nil : MeshResource.generateText(
            bodyText, extrusionDepth: 0.001, font: .systemFont(ofSize: 0.0145, weight: .regular),
            containerFrame: CGRect(x: 0, y: 0, width: inner, height: 0.16), alignment: .center, lineBreakMode: .byTruncatingTail)
        let titleHeight = titleMesh.bounds.extents.y
        let bodyHeight = bodyMesh?.bounds.extents.y ?? 0
        let height = titleHeight + bodyHeight + (bodyMesh == nil ? 0.04 : 0.055)

        let gold = UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1)
        let edge = ModelEntity(mesh: .generatePlane(width: width + 0.006, height: height + 0.006, cornerRadius: 0.02),
                               materials: [UnlitMaterial(color: gold)])
        edge.position.z = -0.001
        let backing = ModelEntity(mesh: .generatePlane(width: width, height: height, cornerRadius: 0.018),
                                  materials: [UnlitMaterial(color: UIColor(white: 0.04, alpha: 0.92))])
        card.addChild(edge)
        card.addChild(backing)

        let top = height / 2 - 0.02
        let titleEntity = ModelEntity(mesh: titleMesh, materials: [UnlitMaterial(color: gold)])
        titleEntity.position = SIMD3(-titleMesh.bounds.center.x, top - titleMesh.bounds.max.y, 0.002)
        card.addChild(titleEntity)
        if let bodyMesh {
            let line = ModelEntity(mesh: .generatePlane(width: width * 0.6, height: 0.0012), materials: [UnlitMaterial(color: gold)])
            line.position = SIMD3(0, top - titleHeight - 0.008, 0.002)
            card.addChild(line)
            let body = ModelEntity(mesh: bodyMesh, materials: [UnlitMaterial(color: UIColor(white: 0.9, alpha: 1))])
            body.position = SIMD3(-bodyMesh.bounds.center.x, top - titleHeight - 0.018 - bodyMesh.bounds.max.y, 0.002)
            card.addChild(body)
        }
        card.components.set(CollisionComponent(shapes: [.generateBox(width: width, height: height, depth: 0.01)]))
        card.components.set(InputTargetComponent())
        return card
    }

    /// A small floating label, for a pin on a page.
    static func label(_ text: String) -> Entity {
        let mesh = MeshResource.generateText(text, extrusionDepth: 0.0005, font: .systemFont(ofSize: 0.009, weight: .semibold),
                                             containerFrame: CGRect(x: 0, y: 0, width: 0.12, height: 0.03),
                                             alignment: .center, lineBreakMode: .byTruncatingTail)
        let text = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .white)])
        text.position = SIMD3(-mesh.bounds.center.x, -mesh.bounds.center.y, 0.001)
        let size = mesh.bounds.extents
        let backing = ModelEntity(mesh: .generatePlane(width: size.x + 0.012, height: size.y + 0.008, cornerRadius: 0.004),
                                  materials: [UnlitMaterial(color: UIColor(white: 0.04, alpha: 0.85))])
        let label = Entity()
        label.addChild(backing)
        label.addChild(text)
        label.components.set(BillboardComponent())
        return label
    }

    /// A glowing gold pin, for points on manuscript pages.
    static func pin() -> ModelEntity {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 1))
        material.emissiveColor = .init(color: UIColor(red: 0.85, green: 0.6, blue: 0.2, alpha: 1))
        material.emissiveIntensity = 2
        let pin = ModelEntity(mesh: .generateSphere(radius: 0.006), materials: [material])
        pin.components.set(CollisionComponent(shapes: [.generateSphere(radius: 0.015)]))
        pin.components.set(InputTargetComponent())
        return pin
    }

    // MARK: Session

    /// World tracking with everything the iPhone offers: planes, LiDAR mesh and occlusion, people in front of
    /// models, and real reflections.
    static func worldTracking(for view: ARView, heading: Bool = false) -> ARWorldTrackingConfiguration {
        let config = ARWorldTrackingConfiguration()
        config.worldAlignment = heading ? .gravityAndHeading : .gravity
        config.planeDetection = [.horizontal]
        // The room's own light and reflections on the models (environment probes), so metal, glaze and stone look real.
        config.environmentTexturing = .automatic
        // Plain world tracking only. The richer options (LiDAR scene mesh, people segmentation) left the camera
        // picture black on visitors' iPhones while Reality mode's plain session showed it, so they are left off here;
        // Scan 3D & Mesh turns the mesh on for itself.
        view.environment.sceneUnderstanding.options = []
        return config
    }

    /// The plainest world tracking, which every ARKit iPhone runs: the camera's fallback when a richer one fails.
    static func basicTracking(like configuration: ARConfiguration) -> ARWorldTrackingConfiguration {
        let basic = ARWorldTrackingConfiguration()
        basic.worldAlignment = configuration.worldAlignment
        basic.planeDetection = [.horizontal]
        return basic
    }

    /// True when the visitor turned the camera off for Alqami (or it's restricted).
    static var cameraBlocked: Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        return status == .denied || status == .restricted
    }

    static var hasLiDAR: Bool { ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) }
}

/// Makes sure the camera picture really starts (it can stay black when the previous AR screen still holds the
/// camera, or when the iPhone refuses a configuration). Checks that new frames keep arriving; if not, restarts the
/// same configuration, then falls back to plain world tracking, and finally tells the screen so it can say so.
enum ARCameraWatchdog {
    static func watch(_ session: ARSession, configuration: ARConfiguration, view: ARView? = nil,
                      onGiveUp: (@MainActor () -> Void)? = nil) {
        Task { @MainActor in
            if await isLive(session) { return }
            restart(session, with: configuration)
            if await isLive(session) { return }
            view?.environment.sceneUnderstanding.options = []
            restart(session, with: RealityToolkit.basicTracking(like: configuration))
            if await isLive(session) { return }
            onGiveUp?()
        }
    }

    /// Restarts the camera on demand (the "Try again" button).
    static func restart(_ session: ARSession, with configuration: ARConfiguration) {
        session.pause()
        session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    /// Waits up to 2.5 s for frames, then checks they are still coming.
    private static func isLive(_ session: ARSession) async -> Bool {
        for _ in 0..<10 {
            try? await Task.sleep(for: .milliseconds(250))
            if session.currentFrame != nil { break }
        }
        guard let first = session.currentFrame?.timestamp else { return false }
        try? await Task.sleep(for: .milliseconds(400))
        guard let next = session.currentFrame?.timestamp else { return false }
        return next > first
    }
}

/// One AR view for the whole app, reused by every AR screen instead of a new one each time. Apple's open RealityKit
/// bugs (developer forums 786543) leave the camera black when a second AR/RealityKit view comes up after another;
/// keeping a single long-lived view and swapping its content is the recommended way around them.
enum ARViewPool {
    private static var shared: ARView?

    /// The shared view, cleaned for a new screen; a fresh one if the shared view is already on screen (an AR
    /// screen opened from inside another).
    static func take() -> ARView {
        // A fresh view for every AR screen, exactly as Daldal does (whose camera picture is stable on the owner's
        // iPhone); the shared one stays unused.
        let view = makeView()
        CameraPicture.shared.attach(view)
        // Every 3D view elsewhere in the app steps aside while this camera screen is open.
        ARPresence.shared.opened()
        // Tap any model here and it answers.
        RealityTouch.install(on: view)
        // And your hand: seen, and able to hold what it pinches.
        HandEverywhere.install(on: view)
        return view
    }

    /// A brand-new AR view, not the shared one: the fallback when the shared one draws black.
    static func fresh() -> ARView { makeView() }

    private static func makeView() -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.renderOptions.insert(.disableMotionBlur)
        return view
    }

    /// When a screen closes: stop the camera and clear what that screen added.
    static func release(_ view: ARView) {
        ARPresence.shared.closed()
        RealityTouch.uninstall(from: view)
        HandEverywhere.remove(from: view)
        CameraPicture.shared.detach(from: view)
        view.session.pause()
        reset(view)
    }

    private static func reset(_ view: ARView) {
        view.scene.anchors.removeAll()
        for overlay in view.subviews where overlay is ARCoachingOverlayView { overlay.removeFromSuperview() }
        for recognizer in view.gestureRecognizers ?? [] where recognizer is EntityGestureRecognizer {
            view.removeGestureRecognizer(recognizer)
        }
        view.session.delegate = nil
        view.debugOptions = []
        view.environment.sceneUnderstanding.options = []
        view.environment.background = .cameraFeed()
    }
}
