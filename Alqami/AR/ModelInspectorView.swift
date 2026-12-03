import RealityKit
import SwiftUI
import UIKit

/// The 3D inspector (the tools of Sketchfab and Polycam, for a museum): turn the object and look at it four ways:
/// its real surface; white clay that shows the shape alone (tool marks, carving, wear); an X-ray that lets you see
/// through it; and an exploded view that pulls it apart. Move the light around it to bring out relief and inscriptions.
struct ModelInspectorView: View {
    let title: String
    let load: () async throws -> URL
    var dimensions: String? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var inspector = ModelInspector()
    @State private var look: ModelInspector.Look = .real
    @State private var explode: Double = 0
    @State private var light: Double = 0.3

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.1), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            if let stage = inspector.stage {
                OrbitViewer(stage: stage).ignoresSafeArea()
            } else if inspector.failed {
                ContentUnavailableView(settings.t("لا يتوفر النموذج", "Model unavailable"), systemImage: "cube.transparent")
            } else {
                ProgressView(settings.t("جارٍ تحميل النموذج…", "Loading the model…")).tint(.white)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).lineLimit(2)
                    if let dimensions { Text(dimensions).font(.caption).foregroundStyle(.secondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                Picker("", selection: $look) {
                    Text(settings.t("حقيقي", "Real")).tag(ModelInspector.Look.real)
                    Text(settings.t("طين", "Clay")).tag(ModelInspector.Look.clay)
                    Text(settings.t("أشعة", "X-ray")).tag(ModelInspector.Look.xray)
                }
                .pickerStyle(.segmented)
                row("square.stack.3d.down.forward", settings.t("فكّ القطعة", "Take it apart"), value: $explode)
                row("light.max", settings.t("الضوء", "Light"), value: $light)
            }
            .environment(\.layoutDirection, .leftToRight)
            .glassPanel()
            .padding(Theme.Spacing.l)
        }
        .onChange(of: look) { _, value in inspector.apply(value) }
        .onChange(of: explode) { _, value in inspector.explode(Float(value)) }
        .onChange(of: light) { _, value in inspector.moveLight(Float(value)) }
        .task { await inspector.load(load) }
        .statusBarHidden()
    }

    private func row(_ symbol: String, _ label: String, value: Binding<Double>) -> some View {
        HStack {
            Image(systemName: symbol).frame(width: 24)
            Slider(value: value, in: 0...1).tint(.white)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
    }
}

@Observable
final class ModelInspector {
    enum Look { case real, clay, xray }

    private(set) var stage: Entity?
    private(set) var failed = false

    @ObservationIgnored private var model: Entity?
    @ObservationIgnored private var originals: [ObjectIdentifier: [any RealityKit.Material]] = [:]
    @ObservationIgnored private var shards: [(entity: ModelEntity, direction: SIMD3<Float>)] = []
    @ObservationIgnored private var look: Look = .real
    @ObservationIgnored private let key = DirectionalLight()

    func load(_ load: () async throws -> URL) async {
        do {
            let url = try await load()
            let model = try await Entity(contentsOf: url)
            let stage = await ModelStage.make(for: model)
            // The inspector's own movable light.
            key.light.intensity = 2_500
            key.shadow = DirectionalLightComponent.Shadow()
            stage.addChild(key)
            moveLight(0.3)
            Self.remember(model, into: &originals)
            self.model = model
            self.stage = stage
            // Hold still: inspecting, not a turntable.
            Self.stopSpinning(stage)
        } catch {
            failed = true
        }
    }

    private static func remember(_ entity: Entity, into map: inout [ObjectIdentifier: [any RealityKit.Material]]) {
        if let component = entity.components[ModelComponent.self] { map[ObjectIdentifier(entity)] = component.materials }
        for child in entity.children { remember(child, into: &map) }
    }

    private static func stopSpinning(_ entity: Entity) {
        entity.components.remove(SpinComponent.self)
        for child in entity.children { stopSpinning(child) }
    }

    func apply(_ look: Look) {
        self.look = look
        guard let model else { return }
        paint(model, look)
        for shard in shards { paint(shard.entity, look) }
    }

    private func paint(_ entity: Entity, _ look: Look) {
        if var component = entity.components[ModelComponent.self] {
            switch look {
            case .real:
                if let original = originals[ObjectIdentifier(entity)] { component.materials = original }
            case .clay:
                var clay = PhysicallyBasedMaterial()
                clay.baseColor = .init(tint: UIColor(white: 0.92, alpha: 1))
                clay.roughness = 0.75
                component.materials = component.materials.map { _ in clay }
            case .xray:
                var glass = UnlitMaterial(color: UIColor(white: 1, alpha: 1))
                glass.blending = .transparent(opacity: 0.22)
                glass.faceCulling = .none
                component.materials = component.materials.map { _ in glass }
            }
            entity.components.set(component)
        }
        for child in entity.children { paint(child, look) }
    }

    /// 0 together … 1 pulled apart: the object's own shards move out from its middle.
    func explode(_ amount: Float) {
        guard let model, let parent = model.parent else { return }
        if shards.isEmpty, amount > 0.01 {
            let center = model.visualBounds(relativeTo: model).center
            for shard in ModelShatter.shards(of: model, sectors: 6, bands: 3) {
                let entity = shard.entity
                entity.transform = model.transform
                originals[ObjectIdentifier(entity)] = entity.model?.materials ?? []
                parent.addChild(entity)
                let out = shard.center - center
                shards.append((entity, simd_length(out) > 0.0001 ? normalize(out) : [0, 1, 0]))
            }
            for shard in shards { paint(shard.entity, look) }
        }
        model.isEnabled = amount <= 0.01 || shards.isEmpty
        let reach = max(model.visualBounds(relativeTo: model).extents.max(), 0.001) * 0.6
        for shard in shards {
            shard.entity.isEnabled = amount > 0.01
            var transform = model.transform
            transform.translation += model.transform.rotation.act(shard.direction * reach * amount) * model.scale.x
            shard.entity.transform = transform
        }
    }

    /// The light circles the object: 0 from the front-left round to 1.
    func moveLight(_ amount: Float) {
        let angle = amount * 2 * .pi
        key.look(at: .zero, from: [cos(angle) * 3, 2.2, sin(angle) * 3], relativeTo: key.parent)
    }
}
