@preconcurrency import ARKit
import ModelIO
import Observation
import RealityKit
import SwiftUI
import UIKit

/// Scan 3D & Mesh: the LiDAR scanner builds a live mesh of whatever you point at — a room, a wall of tiles, a
/// statue, a doorway — drawn over the camera as you go. Tap a point to keep only what's around it (a statue
/// rather than the whole room), then save it to the Studio (USDZ) or share it (OBJ).
struct MeshScanView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ScanLibrary.self) private var library
    @State private var model = MeshScanModel()
    @State private var exported: URL?

    var body: some View {
        ZStack {
            MeshContainer(model: model)
                .ignoresSafeArea()
                .onTapGesture(coordinateSpace: .local) { point in model.setFocus(at: point) }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("مسح ثلاثي وشبكة", "Scan 3D & Mesh")).font(.headline)
                    Text(status).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.m) {
                if model.focus != nil {
                    HStack {
                        Image(systemName: "scope")
                        Slider(value: $model.radius, in: 0.2...4)
                        Text(String(format: "%.1f m", model.radius)).font(.caption.monospacedDigit()).frame(width: 48)
                    }
                    .glassPanel()
                }
                HStack(spacing: Theme.Spacing.m) {
                    GlassIconButton(systemImage: model.showMesh ? "square.grid.3x3.fill" : "square.grid.3x3",
                                    label: settings.t("إظهار الشبكة", "Show the mesh")) { model.showMesh.toggle() }
                    GlassIconButton(systemImage: "arrow.counterclockwise", label: settings.t("ابدأ من جديد", "Start over")) { model.reset() }
                    Button {
                        Task {
                            if let scan = await model.save(named: settings.t("مسح شبكي", "Mesh scan"), into: library) {
                                library.save(scan)
                                dismiss()
                            }
                        }
                    } label: {
                        Label(settings.t("حفظ", "Save"), systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(model.triangles == 0 || model.saving)
                    Button {
                        Task { exported = await model.exportOBJ() }
                    } label: {
                        Image(systemName: "square.and.arrow.up").frame(width: 28, height: 28)
                    }
                    .buttonStyle(.glass)
                    .disabled(model.triangles == 0)
                    .accessibilityLabel(settings.t("مشاركة OBJ", "Share OBJ"))
                }
            }
            .padding(Theme.Spacing.l)
        }
        .overlay { if model.cameraStuck { CameraStuckBanner { model.retryCamera() } } }
        .sheet(item: $exported) { url in ShareSheet(items: [url]) }
        .onDisappear { model.stop() }
        .statusBarHidden()
    }

    private var status: String {
        if !model.supported { return settings.t("يحتاج iPhone أو iPad بمستشعر LiDAR.", "Needs an iPhone or iPad with LiDAR.") }
        if model.saving { return settings.t("حفظ النموذج…", "Saving the model…") }
        let count = model.triangles.formatted()
        if model.focus != nil {
            return settings.t("\(count) مثلث · يُحفظ ما حول النقطة فقط", "\(count) triangles · only what's around the point is kept")
        }
        return settings.t("\(count) مثلث · تجوّل ببطء. اضغط على شيء لتحتفظ به وحده.", "\(count) triangles · move slowly. Tap something to keep just it.")
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

/// The system share sheet.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

@Observable
final class MeshScanModel {
    let supported = ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)
    private(set) var triangles = 0
    private(set) var saving = false
    private(set) var cameraStuck = false
    private(set) var focus: SIMD3<Float>?
    var radius: Float = 1.2 { didSet { updateFocusMarker() } }
    var showMesh = true {
        didSet {
            if showMesh { view?.debugOptions.insert(.showSceneUnderstanding) } else { view?.debugOptions.remove(.showSceneUnderstanding) }
        }
    }

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var config: ARWorldTrackingConfiguration?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private let marker = AnchorEntity(world: .zero)

    func start(in view: ARView) {
        self.view = view
        guard supported else { return }
        let config = ARWorldTrackingConfiguration()
        config.sceneReconstruction = .meshWithClassification
        config.planeDetection = [.horizontal, .vertical]
        config.environmentTexturing = .automatic
        self.config = config
        view.environment.sceneUnderstanding.options = [.occlusion]
        view.debugOptions.insert(.showSceneUnderstanding)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
        view.scene.addAnchor(marker)
        timer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(700))
                self?.countTriangles()
            }
        }
    }

    func stop() {
        timer?.cancel()
        view?.session.pause()
    }

    func retryCamera() {
        guard let view, let config else { return }
        cameraStuck = false
        ARCameraWatchdog.restart(view.session, with: config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view) { [weak self] in self?.cameraStuck = true }
    }

    func reset() {
        guard let view, let config else { return }
        focus = nil
        marker.children.removeAll()
        view.session.run(config, options: [.resetTracking, .removeExistingAnchors, .resetSceneReconstruction])
        triangles = 0
    }

    /// Keeps only the mesh around the tapped point (within `radius`).
    func setFocus(at point: CGPoint) {
        guard let view, let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .any).first else { return }
        focus = SIMD3(hit.worldTransform.columns.3.x, hit.worldTransform.columns.3.y, hit.worldTransform.columns.3.z)
        updateFocusMarker()
    }

    private func updateFocusMarker() {
        guard let focus else { return }
        marker.children.removeAll()
        let sphere = ModelEntity(mesh: .generateSphere(radius: radius),
                                 materials: [UnlitMaterial(color: UIColor(red: 0.85, green: 0.69, blue: 0.38, alpha: 0.12))])
        sphere.position = focus
        marker.addChild(sphere)
    }

    private func countTriangles() {
        let meshes = view?.session.currentFrame?.anchors.compactMap { $0 as? ARMeshAnchor } ?? []
        triangles = meshes.reduce(0) { $0 + $1.geometry.faces.count }
    }

    // MARK: Export

    /// Every mesh anchor in world coordinates, cut to the focus sphere, as one list of points and triangles.
    private func collect() -> (positions: [SIMD3<Float>], indices: [UInt32]) {
        let meshes = view?.session.currentFrame?.anchors.compactMap { $0 as? ARMeshAnchor } ?? []
        var positions: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        let center = focus
        let r2 = radius * radius
        for mesh in meshes {
            let geometry = mesh.geometry
            let vertices = geometry.vertices
            let base = UInt32(positions.count)
            let pointer = vertices.buffer.contents()
            for i in 0..<vertices.count {
                let local = pointer.advanced(by: vertices.offset + vertices.stride * i).assumingMemoryBound(to: Float.self)
                let world = mesh.transform * SIMD4(local[0], local[1], local[2], 1)
                positions.append(SIMD3(world.x, world.y, world.z))
            }
            let faces = geometry.faces
            let facePointer = faces.buffer.contents()
            for f in 0..<faces.count {
                var corners: [UInt32] = []
                for c in 0..<faces.indexCountPerPrimitive {
                    let offset = (f * faces.indexCountPerPrimitive + c) * faces.bytesPerIndex
                    let index = faces.bytesPerIndex == 4
                        ? facePointer.load(fromByteOffset: offset, as: UInt32.self)
                        : UInt32(facePointer.load(fromByteOffset: offset, as: UInt16.self))
                    corners.append(index + base)
                }
                if let center, corners.contains(where: { simd_distance_squared(positions[Int($0)], center) > r2 }) { continue }
                indices += corners
            }
        }
        // Centre the result on the floor under it, so it opens in the viewer and in AR standing up.
        let used = Set(indices)
        guard !used.isEmpty else { return ([], []) }
        var low = SIMD3<Float>(repeating: .greatestFiniteMagnitude), high = -low
        for index in used { low = simd_min(low, positions[Int(index)]); high = simd_max(high, positions[Int(index)]) }
        let shift = SIMD3((low.x + high.x) / 2, low.y, (low.z + high.z) / 2)
        return (positions.map { $0 - shift }, indices)
    }

    func save(named name: String, into library: ScanLibrary) async -> ScannedObject? {
        saving = true
        defer { saving = false }
        let (positions, indices) = collect()
        guard !indices.isEmpty else { return nil }
        let scan = library.newScan(named: name)
        let allocator = MDLMeshBufferDataAllocator()
        let vertexData = positions.flatMap { [$0.x, $0.y, $0.z] }.withUnsafeBytes { Data($0) }
        let indexData = indices.withUnsafeBytes { Data($0) }
        let descriptor = MDLVertexDescriptor()
        descriptor.attributes[0] = MDLVertexAttribute(name: MDLVertexAttributePosition, format: .float3, offset: 0, bufferIndex: 0)
        descriptor.layouts[0] = MDLVertexBufferLayout(stride: 12)
        let material = MDLMaterial(name: "scan", scatteringFunction: MDLPhysicallyPlausibleScatteringFunction())
        material.setProperty(MDLMaterialProperty(name: "baseColor", semantic: .baseColor, float3: [0.82, 0.74, 0.6]))
        let submesh = MDLSubmesh(indexBuffer: allocator.newBuffer(with: indexData, type: .index), indexCount: indices.count,
                                 indexType: .uInt32, geometryType: .triangles, material: material)
        let mesh = MDLMesh(vertexBuffer: allocator.newBuffer(with: vertexData, type: .vertex), vertexCount: positions.count,
                           descriptor: descriptor, submeshes: [submesh])
        mesh.addNormals(withAttributeNamed: MDLVertexAttributeNormal, creaseThreshold: 0.5)
        let asset = MDLAsset()
        asset.add(mesh)
        do {
            try asset.export(to: scan.modelURL)
            return scan
        } catch {
            library.delete(scan)
            return nil
        }
    }

    /// An .obj file (opens in Blender, Reality Composer, any 3D tool) in the temporary folder, for sharing.
    func exportOBJ() async -> URL? {
        let (positions, indices) = collect()
        guard !indices.isEmpty else { return nil }
        var text = "# Alqami mesh scan\n"
        text.reserveCapacity(positions.count * 32 + indices.count * 8)
        for p in positions { text += "v \(p.x) \(p.y) \(p.z)\n" }
        var i = 0
        while i + 2 < indices.count {
            text += "f \(indices[i] + 1) \(indices[i + 1] + 1) \(indices[i + 2] + 1)\n"
            i += 3
        }
        let url = FileManager.default.temporaryDirectory.appending(path: "Alqami-mesh-\(Int(Date.now.timeIntervalSince1970)).obj")
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}

private struct MeshContainer: UIViewRepresentable {
    let model: MeshScanModel

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
    }
}
