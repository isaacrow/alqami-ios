import ARKit
import RealityKit
import SwiftUI
import UIKit

/// "Then and now" (after the Museum of London's Streetmuseum): at the monument, its photograph floats over the live
/// camera; drag and pinch to line it up with the real place, then fade between the photograph and today with the
/// slider. Says honestly which photograph it is (from its Commons page), not "how it looked" unless the photo is old.
struct ThenNowView: View {
    let monument: Monument
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var photo: UIImage?
    @State private var fade = 0.6
    @State private var offset: CGSize = .zero
    @State private var offsetStart: CGSize = .zero
    @State private var zoom: CGFloat = 1
    @State private var zoomStart: CGFloat = 1

    var body: some View {
        ZStack {
            PlainCameraContainer().arSurface()
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(zoom)
                    .offset(offset)
                    .opacity(fade)
                    .gesture(DragGesture()
                        .onChanged { value in
                            offset = CGSize(width: offsetStart.width + value.translation.width, height: offsetStart.height + value.translation.height)
                        }
                        .onEnded { _ in offsetStart = offset }
                        .simultaneously(with: MagnifyGesture()
                            .onChanged { value in zoom = min(max(zoomStart * value.magnification, 0.4), 4) }
                            .onEnded { _ in zoomStart = zoom }))
            } else {
                ProgressView().tint(Theme.gold)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(monument.name(settings.language)).font(.headline)
                    Text(settings.t("قف حيث التُقطت الصورة، ثم اسحبها وقرّبها لتطابق المكان.", "Stand where the photo was taken, then drag and pinch it to match the place."))
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                HStack {
                    Text(settings.t("اليوم", "Today")).font(.caption.weight(.semibold))
                    Slider(value: $fade, in: 0...1).tint(Theme.gold)
                    Text(settings.t("الصورة", "Photo")).font(.caption.weight(.semibold))
                }
                .environment(\.layoutDirection, .leftToRight)
                .glassPanel()
                if let page = monument.photoURL {
                    Link(destination: page) {
                        Label(settings.t("عن هذه الصورة (المصدر والمؤلف)", "About this photo (source and author)"), systemImage: "info.circle")
                            .font(.footnote)
                    }
                }
            }
            .padding(Theme.Spacing.l)
        }
        .task {
            guard let url = monument.image, let (data, _) = try? await URLSession.shared.data(from: url) else { return }
            photo = UIImage(data: data)
        }
        .statusBarHidden()
    }
}

/// Just the camera, no 3D: plain world tracking so the picture is the same as every other AR screen's.
private struct PlainCameraContainer: UIViewRepresentable {
    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        let config = RealityToolkit.worldTracking(for: view)
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
