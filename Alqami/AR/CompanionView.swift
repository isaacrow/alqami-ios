import ARKit
import Combine
import NearbyInteraction
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Find your companion in the halls: two iPhones with this screen open find each other over the local network
/// (Multipeer Connectivity), swap Nearby Interaction tokens, and the Ultra Wideband chips measure the distance and
/// direction between them to a few centimetres. With ARKit's camera assistance, a marker floats over your companion
/// in the camera view; otherwise an arrow points the way.
struct CompanionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var model = CompanionModel()

    var body: some View {
        ZStack {
            CompanionContainer(model: model)
                .arSurface()
            if let direction = model.direction, !model.inView {
                Image(systemName: "arrow.up")
                    .font(.system(size: 90, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(radius: 6)
                    .rotationEffect(.radians(Double(atan2(direction.x, -direction.z))))
                    .animation(.smooth, value: direction.x)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(settings.t("جد رفيقك", "Find your companion")).font(.headline)
                    Text(statusText).font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            if let distance = model.distance {
                VStack(spacing: 2) {
                    Text(MeasureView.format(distance, arabic: settings.language == .ar))
                        .font(.system(size: 52, weight: .bold).monospacedDigit())
                    if let name = model.peer { Text(name).font(.caption).foregroundStyle(.secondary) }
                }
                .glassPanel()
                .padding(Theme.Spacing.l)
            }
        }
        .onAppear { model.start(name: UIDevice.current.name) }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private var statusText: String {
        if !model.supported {
            return settings.t("يحتاج iPhone 11 أو أحدث (شريحة U1 أو U2) عند الطرفين.", "Needs an iPhone 11 or later (U1 or U2 chip) on both sides.")
        }
        if model.peer == nil {
            return settings.t("افتح هذه الشاشة على هاتف رفيقك أيضاً، قريباً منك.", "Open this screen on your companion's phone too, near you.")
        }
        if model.distance == nil {
            return settings.t("متصل. وجّها الهاتفين أحدهما نحو الآخر…", "Connected. Point the phones towards each other…")
        }
        return model.inView ? settings.t("رفيقك هناك، تحت العلامة.", "Your companion is there, under the marker.")
            : settings.t("اتبع السهم.", "Follow the arrow.")
    }
}

@Observable
final class CompanionModel {
    private(set) var supported = NISession.deviceCapabilities.supportsPreciseDistanceMeasurement
    private(set) var peer: String?
    private(set) var distance: Float?
    /// Direction to the companion in the phone's frame (x right, y up, z out of the screen's back is -z).
    private(set) var direction: SIMD3<Float>?
    private(set) var inView = false

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private let link = PeerLink()
    @ObservationIgnored private let nearby = NearbyLink()
    @ObservationIgnored private var marker: AnchorEntity?

    func attach(_ view: ARView) {
        self.view = view
        let config = RealityToolkit.worldTracking(for: view)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        nearby.arSession = view.session
    }

    func start(name: String) {
        guard supported else { return }
        link.onPeers = { [weak self] names in
            guard let self else { return }
            peer = names.first
            // Each side sends its own token as soon as they're connected.
            if !names.isEmpty, let token = nearby.myToken() { link.send(token) }
        }
        link.onData = { [weak self] data in self?.nearby.run(peerToken: data) }
        nearby.onUpdate = { [weak self] distance, direction, transform in self?.update(distance: distance, direction: direction, transform: transform) }
        nearby.start()
        link.start(name: name)
    }

    func stop() {
        link.stop()
        nearby.stop()
        view?.session.pause()
    }

    private func update(distance: Float?, direction: SIMD3<Float>?, transform: simd_float4x4?) {
        self.distance = distance
        self.direction = direction
        guard let view else { return }
        if let transform {
            // ARKit knows where the companion is in the room: the marker floats over them.
            let position = SIMD3(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
            if marker == nil {
                let anchor = AnchorEntity(world: position)
                var glow = UnlitMaterial(color: .white)
                glow.blending = .transparent(opacity: 0.9)
                let ring = ModelEntity(mesh: .generateSphere(radius: 0.06), materials: [glow])
                ring.position.y = 0.35
                ring.components.set(BillboardComponent())
                anchor.addChild(ring)
                let label = RealityToolkit.label(peer ?? "")
                label.scale = SIMD3(repeating: 2)
                label.position.y = 0.55
                anchor.addChild(label)
                view.scene.addAnchor(anchor)
                marker = anchor
            } else {
                marker?.move(to: Transform(translation: position), relativeTo: nil, duration: 0.15)
            }
            inView = view.project(position).map { view.bounds.contains($0) } ?? false
        } else {
            inView = false
        }
    }
}

/// The Nearby Interaction session, with ARKit camera assistance where the phone supports it.
nonisolated final class NearbyLink: NSObject, NISessionDelegate, @unchecked Sendable {
    var onUpdate: @MainActor (Float?, SIMD3<Float>?, simd_float4x4?) -> Void = { _, _, _ in }
    weak var arSession: ARSession?
    private var session: NISession?

    func start() {
        let session = NISession()
        session.delegate = self
        if NISession.deviceCapabilities.supportsCameraAssistance, let arSession {
            session.setARSession(arSession)
        }
        self.session = session
    }

    func myToken() -> Data? {
        guard let token = session?.discoveryToken else { return nil }
        return try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true)
    }

    func run(peerToken data: Data) {
        guard let session, let token = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NIDiscoveryToken.self, from: data) else { return }
        let config = NINearbyPeerConfiguration(peerToken: token)
        if NISession.deviceCapabilities.supportsCameraAssistance { config.isCameraAssistanceEnabled = true }
        session.run(config)
    }

    func stop() {
        session?.invalidate()
        session = nil
    }

    func session(_ session: NISession, didUpdate nearbyObjects: [NINearbyObject]) {
        guard let object = nearbyObjects.first else { return }
        let distance = object.distance
        let direction = object.direction
        let transform = session.worldTransform(for: object)
        Task { @MainActor in self.onUpdate(distance, direction, transform) }
    }

    func session(_ session: NISession, didRemove nearbyObjects: [NINearbyObject], reason: NINearbyObject.RemovalReason) {
        Task { @MainActor in self.onUpdate(nil, nil, nil) }
    }

    func sessionWasSuspended(_ session: NISession) {}
    func sessionSuspensionEnded(_ session: NISession) {
        if let config = session.configuration { session.run(config) }
    }
    func session(_ session: NISession, didInvalidateWith error: any Error) {}
}

private struct CompanionContainer: UIViewRepresentable {
    let model: CompanionModel

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        model.attach(view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
