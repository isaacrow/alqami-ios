@preconcurrency import ARKit
import MultipeerConnectivity
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Shared AR: visitors standing together see the same objects in the same place. ARKit's collaborative session
/// merges their maps over MultipeerConnectivity (no server, no internet); a placed object travels as a named
/// ARAnchor ("alqami|artifact:<id>"), and each phone draws it from its own copy of the model.
struct SharedARView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @State private var model: SharedARModel?
    @State private var choosing = false

    var body: some View {
        ZStack {
            if let model {
                SharedContainer(model: model)
                    .ignoresSafeArea()
                    .onTapGesture(coordinateSpace: .local) { point in model.place(at: point) }
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("واقع معزز مشترك", "Shared AR")).font(.headline)
                    Text(statusText).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            if let model {
                VStack(spacing: Theme.Spacing.m) {
                    if let chosen = model.chosen {
                        Text(settings.t("اضغط على الأرض لوضع: \(model.title(chosen))", "Tap the floor to place: \(model.title(chosen))"))
                            .font(.subheadline).multilineTextAlignment(.center).frame(maxWidth: .infinity).glassPanel()
                    }
                    HStack {
                        Label("\(model.peers.count)", systemImage: "person.2.fill")
                            .font(.headline)
                            .padding(.horizontal, 14).frame(height: Theme.controlSize)
                            .glassEffect(.regular, in: .capsule)
                            .accessibilityLabel(settings.t("الزوار المتصلون", "Visitors connected"))
                        Button { choosing = true } label: {
                            Label(settings.t("اختر قطعة", "Choose an object"), systemImage: "plus").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                    }
                }
                .padding(Theme.Spacing.l)
            }
        }
        .overlay { if model?.cameraStuck == true { CameraStuckBanner { model?.retryCamera() } } }
        .sheet(isPresented: $choosing) {
            NavigationStack {
                SharedPicker { key in
                    model?.chosen = key
                    choosing = false
                }
            }
        }
        .onAppear {
            if model == nil { model = SharedARModel(artifacts: artifacts, monuments: monuments, language: settings.language) }
        }
        .onDisappear { model?.stop() }
        .statusBarHidden()
    }

    private var statusText: String {
        guard let model else { return "" }
        if model.peers.isEmpty {
            return settings.t("يبحث عن زوار قريبين يفتحون هذه الشاشة…", "Looking for visitors nearby with this screen open…")
        }
        return model.mapsMerged
            ? settings.t("متصل: ما تضعه يراه الجميع في المكان نفسه.", "Connected: what you place, everyone sees in the same spot.")
            : settings.t("متصل. حرّكوا هواتفكم حول المكان نفسه لتتطابق الخرائط.", "Connected. Look around the same area together so your maps line up.")
    }
}

/// Pick an artifact or monument to share.
private struct SharedPicker: View {
    let onPick: (String) -> Void
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @State private var query = ""

    var body: some View {
        List {
            Section(settings.t("معالم", "Monuments")) {
                ForEach(monuments.monuments.filter { matches($0.name(.ar) + $0.name(.en)) }) { monument in
                    Button(monument.name(settings.language)) { onPick(LensKey.monument(monument.id)) }
                }
            }
            Section(settings.t("مقتنيات", "Collection")) {
                ForEach(artifacts.search(query, category: nil, favorites: nil)) { artifact in
                    Button(artifact.title.text(settings.language)) { onPick(LensKey.artifact(artifact.id)) }
                }
            }
        }
        .searchable(text: $query)
        .navigationTitle(settings.t("ماذا نعرض؟", "What shall we show?"))
    }

    private func matches(_ text: String) -> Bool {
        query.isEmpty || ArtifactStore.fold(text).contains(ArtifactStore.fold(query))
    }
}

@Observable
final class SharedARModel {
    private(set) var peers: [String] = []
    private(set) var mapsMerged = false
    private(set) var cameraStuck = false
    var chosen: String?

    @ObservationIgnored private let artifacts: ArtifactStore
    @ObservationIgnored private let monuments: MonumentStore
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let link = PeerLink()
    @ObservationIgnored private let delegate = SharedSessionDelegate()
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private var placed: Set<UUID> = []

    nonisolated static let prefix = "alqami|"

    init(artifacts: ArtifactStore, monuments: MonumentStore, language: AppLanguage) {
        self.artifacts = artifacts
        self.monuments = monuments
        self.language = language
    }

    func title(_ key: String) -> String {
        guard let parsed = LensKey.parse(key) else { return key }
        if parsed.kind == "artifact" { return artifacts.artifact(id: parsed.id)?.title.text(language) ?? parsed.id }
        return monuments.monuments.first { $0.id == parsed.id }?.name(language) ?? parsed.id
    }

    func start(in view: ARView) {
        self.view = view
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        config.isCollaborationEnabled = true
        self.config = config
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }

        let sun = AnchorEntity(world: .zero)
        sun.addChild(RealityToolkit.makeSun(hour: 13))
        view.scene.addAnchor(sun)

        delegate.onCollaboration = { [weak self] data in self?.link.send(data) }
        delegate.onAnchors = { [weak self] anchors in self?.show(anchors) }
        delegate.onParticipant = { [weak self] in self?.mapsMerged = true }
        delegate.attach(to: view.session)

        link.onPeers = { [weak self] names in self?.peers = names }
        link.onData = { [weak self] data in
            guard let self, let view = self.view,
                  let collaboration = try? NSKeyedUnarchiver.unarchivedObject(ofClass: ARSession.CollaborationData.self, from: data) else { return }
            view.session.update(with: collaboration)
        }
        link.start(name: UIDevice.current.name)
    }

    func stop() {
        link.stop()
        view?.session.pause()
    }

    func retryCamera() {
        guard let view, let config else { return }
        cameraStuck = false
        ARCameraWatchdog.restart(view.session, with: config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
    }

    /// Adds a named anchor; ARKit shares it with every connected phone, and each one draws it.
    func place(at point: CGPoint) {
        guard let view, let chosen,
              let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        view.session.add(anchor: ARAnchor(name: Self.prefix + chosen, transform: hit.worldTransform))
        self.chosen = nil
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    private func show(_ anchors: [SharedAnchor]) {
        guard let view else { return }
        for item in anchors where !placed.contains(item.id) {
            placed.insert(item.id)
            guard let parsed = LensKey.parse(item.key) else { continue }
            let anchor = AnchorEntity(.anchor(identifier: item.id))
            view.scene.addAnchor(anchor)
            let label = RealityToolkit.label(title(item.key))
            anchor.addChild(label)
            Task { [artifacts, monuments] in
                let url: URL?
                let sizing: RealityToolkit.Sizing
                if parsed.kind == "artifact", let artifact = artifacts.artifact(id: parsed.id) {
                    url = try? await artifacts.localModel(for: artifact)
                    sizing = artifact.realSizeMeters.map { .largest($0) } ?? .fit(0.4)
                } else if let monument = monuments.monuments.first(where: { $0.id == parsed.id }) {
                    url = try? await monuments.localModel(monument)
                    // Monuments as a 1.5 m model, so a group can stand around it.
                    sizing = .height(min(monument.realHeight, 1.5))
                } else {
                    return
                }
                guard let url, let entity = try? await Entity(contentsOf: url) else { return }
                let holder = RealityToolkit.holder(for: entity, sizing: sizing)
                anchor.addChild(holder)
                label.position.y = holder.visualBounds(relativeTo: anchor).max.y + 0.08
            }
        }
    }
}

nonisolated struct SharedAnchor: Sendable {
    let id: UUID
    let key: String
}

/// Collaboration data out, named anchors in (from this phone or another).
final class SharedSessionDelegate: NSObject, ARSessionDelegate {
    var onCollaboration: (Data) -> Void = { _ in }
    var onAnchors: ([SharedAnchor]) -> Void = { _ in }
    var onParticipant: () -> Void = {}
    private let queue = DispatchQueue(label: "net.alqami.shared", qos: .userInitiated)

    func attach(to session: ARSession) {
        session.delegateQueue = queue
        session.delegate = self
    }

    nonisolated func session(_ session: ARSession, didOutputCollaborationData data: ARSession.CollaborationData) {
        guard let encoded = try? NSKeyedArchiver.archivedData(withRootObject: data, requiringSecureCoding: true) else { return }
        Task { @MainActor in self.onCollaboration(encoded) }
    }

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        let shared = anchors.compactMap { anchor -> SharedAnchor? in
            guard let name = anchor.name, name.hasPrefix(SharedARModel.prefix) else { return nil }
            return SharedAnchor(id: anchor.identifier, key: String(name.dropFirst(SharedARModel.prefix.count)))
        }
        let joined = anchors.contains { $0 is ARParticipantAnchor }
        Task { @MainActor in
            if !shared.isEmpty { self.onAnchors(shared) }
            if joined { self.onParticipant() }
        }
    }
}

/// Finds nearby phones with the Shared AR screen open and keeps them connected (MultipeerConnectivity).
nonisolated final class PeerLink: NSObject, @unchecked Sendable, MCSessionDelegate, MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate {
    static let service = "alqami-ar"

    var onPeers: @MainActor ([String]) -> Void = { _ in }
    var onData: @MainActor (Data) -> Void = { _ in }

    private var peer: MCPeerID?
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?

    func start(name: String) {
        let peer = MCPeerID(displayName: String(name.prefix(60)))
        let session = MCSession(peer: peer, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        let advertiser = MCNearbyServiceAdvertiser(peer: peer, discoveryInfo: nil, serviceType: Self.service)
        advertiser.delegate = self
        let browser = MCNearbyServiceBrowser(peer: peer, serviceType: Self.service)
        browser.delegate = self
        self.peer = peer
        self.session = session
        self.advertiser = advertiser
        self.browser = browser
        advertiser.startAdvertisingPeer()
        browser.startBrowsingForPeers()
    }

    func stop() {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        session?.disconnect()
    }

    func send(_ data: Data) {
        guard let session, !session.connectedPeers.isEmpty else { return }
        try? session.send(data, toPeers: session.connectedPeers, with: .reliable)
    }

    private func report() {
        let names = session?.connectedPeers.map(\.displayName) ?? []
        Task { @MainActor in self.onPeers(names) }
    }

    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) { report() }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        Task { @MainActor in self.onData(data) }
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: (any Error)?) {}

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?,
                    invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        invitationHandler(true, session)
    }

    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        guard let session, let me = peer else { return }
        // Only one side invites, so two phones don't invite each other at the same moment.
        if me.displayName < peerID.displayName || (me.displayName == peerID.displayName && me.hash < peerID.hash) {
            browser.invitePeer(peerID, to: session, withContext: nil, timeout: 15)
        }
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) { report() }
}

private struct SharedContainer: UIViewRepresentable {
    let model: SharedARModel

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.renderOptions.insert(.disableMotionBlur)
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
    }
}
