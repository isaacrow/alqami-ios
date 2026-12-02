import ARKit
import CoreLocation
import RealityKit
import SwiftUI
import UIKit

/// "The Babylonian sky": hold the iPhone up, day or night, and see the stars where they really are right now, joined
/// into the constellations Mesopotamian astronomers named and recorded in the MUL.APIN tablets: the Bull of Heaven,
/// the Lion, the Scorpion, the Great Twins, the True Shepherd of Anu, the Wagon and the Arrow. Positions are computed on
/// the device from the time and your location (Karbala if location is off); AR is aligned to true north.
struct BabylonianSkyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(LocationService.self) private var location

    var body: some View {
        SkyContainer(latitude: location.location?.coordinate.latitude ?? 32.616,
                     longitude: location.location?.coordinate.longitude ?? 44.025,
                     arabic: settings.language == .ar)
            .arSurface()
            .overlay(alignment: .top) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(settings.t("السماء البابلية", "The Babylonian sky")).font(.headline)
                        Text(settings.t("ارفع الهاتف نحو السماء: النجوم في أماكنها الآن، بأسماء أبراجها في ألواح «مول أبين».",
                                        "Hold the phone up to the sky: the stars are where they are right now, with their constellations' names from the MUL.APIN tablets."))
                            .font(.caption).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassPanel()
                    GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
                }
                .padding(.horizontal, Theme.Spacing.l)
            }
            .onAppear { location.start() }
            .statusBarHidden()
    }
}

/// A star by right ascension (hours) and declination (degrees), J2000.
private nonisolated struct Star: Sendable {
    let ra: Double
    let dec: Double
}

private nonisolated struct Constellation: Sendable {
    let ar: String
    let en: String
    let stars: [Star]
    /// Lines between stars, by index.
    let lines: [(Int, Int)]
}

private enum Sky {
    static let constellations: [Constellation] = [
        Constellation(ar: "ثور السماء (الثريا وعين الثور)", en: "The Bull of Heaven (GU4.AN.NA)",
                      stars: [Star(ra: 4.599, dec: 16.51), Star(ra: 3.79, dec: 24.11), Star(ra: 5.438, dec: 28.61), Star(ra: 4.476, dec: 19.18)],
                      lines: [(0, 3), (3, 1), (0, 2)]),
        Constellation(ar: "الأسد", en: "The Lion (UR.GU.LA)",
                      stars: [Star(ra: 10.139, dec: 11.97), Star(ra: 10.333, dec: 19.84), Star(ra: 11.235, dec: 20.52), Star(ra: 11.818, dec: 14.57)],
                      lines: [(0, 1), (1, 2), (2, 3), (3, 0)]),
        Constellation(ar: "العقرب", en: "The Scorpion (GIR.TAB)",
                      stars: [Star(ra: 16.49, dec: -26.43), Star(ra: 16.006, dec: -22.62), Star(ra: 16.836, dec: -34.29), Star(ra: 17.56, dec: -37.10)],
                      lines: [(1, 0), (0, 2), (2, 3)]),
        Constellation(ar: "التوأمان العظيمان", en: "The Great Twins (MASH.TAB.BA.GAL.GAL)",
                      stars: [Star(ra: 7.577, dec: 31.89), Star(ra: 7.755, dec: 28.03)],
                      lines: [(0, 1)]),
        Constellation(ar: "الراعي الحق لآنو (الجبّار)", en: "The True Shepherd of Anu (SIPA.ZI.AN.NA)",
                      stars: [Star(ra: 5.919, dec: 7.41), Star(ra: 5.242, dec: -8.20), Star(ra: 5.419, dec: 6.35),
                              Star(ra: 5.679, dec: -1.94), Star(ra: 5.603, dec: -1.20), Star(ra: 5.533, dec: -0.30)],
                      lines: [(0, 3), (2, 5), (3, 4), (4, 5), (3, 1), (0, 2)]),
        Constellation(ar: "العربة (الدب الأكبر)", en: "The Wagon (MAR.GID.DA)",
                      stars: [Star(ra: 11.062, dec: 61.75), Star(ra: 11.031, dec: 56.38), Star(ra: 11.897, dec: 53.69), Star(ra: 12.257, dec: 57.03),
                              Star(ra: 12.9, dec: 55.96), Star(ra: 13.399, dec: 54.93), Star(ra: 13.792, dec: 49.31)],
                      lines: [(0, 1), (1, 2), (2, 3), (3, 0), (3, 4), (4, 5), (5, 6)]),
        Constellation(ar: "السهم (الشعرى اليمانية)", en: "The Arrow (KAK.SI.SÁ, Sirius)",
                      stars: [Star(ra: 6.752, dec: -16.72)], lines: []),
    ]

    /// Altitude and azimuth (radians; azimuth clockwise from north) of a star, now, from this place.
    static func horizontal(_ star: Star, latitude: Double, longitude: Double, date: Date) -> (alt: Double, az: Double) {
        let days = date.timeIntervalSince1970 / 86_400 - 10_957.5 // since J2000.0
        var gmst = 18.697374558 + 24.06570982441908 * days
        gmst = gmst.truncatingRemainder(dividingBy: 24)
        let lst = (gmst + longitude / 15) * 15 * .pi / 180
        let hourAngle = lst - star.ra * 15 * .pi / 180
        let dec = star.dec * .pi / 180, lat = latitude * .pi / 180
        let alt = asin(sin(dec) * sin(lat) + cos(dec) * cos(lat) * cos(hourAngle))
        let az = atan2(-sin(hourAngle) * cos(dec), sin(dec) * cos(lat) - cos(dec) * sin(lat) * cos(hourAngle))
        return (alt, az < 0 ? az + 2 * .pi : az)
    }
}

private struct SkyContainer: UIViewRepresentable {
    let latitude: Double
    let longitude: Double
    let arabic: Bool

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        let config = RealityToolkit.worldTracking(for: view, heading: true) // -z is true north, +x east, +y up
        config.planeDetection = []
        view.session.run(config)
        ARCameraWatchdog.watch(view.session, configuration: config, view: view)
        Task {
            try? await Task.sleep(for: .seconds(1.5)) // let the compass settle
            view.scene.addAnchor(Self.sky(latitude: latitude, longitude: longitude, arabic: arabic,
                                          eye: view.cameraTransform.translation))
        }
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }

    /// Stars 40 m away in their true directions, lines between them, and each constellation's name.
    private static func sky(latitude: Double, longitude: Double, arabic: Bool, eye: SIMD3<Float>) -> AnchorEntity {
        let anchor = AnchorEntity(world: eye)
        let radius: Float = 40
        let starMaterial = UnlitMaterial(color: UIColor(red: 1, green: 0.95, blue: 0.82, alpha: 1))
        var lineMaterial = UnlitMaterial(color: UIColor(red: 0.95, green: 0.78, blue: 0.4, alpha: 1))
        lineMaterial.blending = .transparent(opacity: 0.6)
        func direction(_ star: Star) -> SIMD3<Float> {
            let (alt, az) = Sky.horizontal(star, latitude: latitude, longitude: longitude, date: .now)
            return SIMD3(Float(cos(alt) * sin(az)), Float(sin(alt)), Float(-cos(alt) * cos(az)))
        }
        for constellation in Sky.constellations {
            let points = constellation.stars.map { direction($0) * radius }
            for point in points {
                let star = ModelEntity(mesh: .generateSphere(radius: 0.22), materials: [starMaterial])
                star.position = point
                anchor.addChild(star)
            }
            for (a, b) in constellation.lines {
                let start = points[a], end = points[b]
                let length = simd_distance(start, end)
                let line = ModelEntity(mesh: .generateBox(width: 0.06, height: 0.06, depth: length), materials: [lineMaterial])
                line.position = (start + end) / 2
                line.look(at: end, from: line.position, relativeTo: anchor)
                anchor.addChild(line)
            }
            // The name, just below the constellation's middle, facing the visitor.
            let middle = points.reduce(SIMD3<Float>.zero, +) / Float(points.count)
            let text = ModelEntity(mesh: .generateText(arabic ? constellation.ar : constellation.en, extrusionDepth: 0.02,
                                                       font: .systemFont(ofSize: 1.1, weight: .semibold)),
                                   materials: [UnlitMaterial(color: UIColor(red: 0.95, green: 0.78, blue: 0.4, alpha: 1))])
            let bounds = text.visualBounds(relativeTo: nil)
            let label = Entity()
            label.addChild(text)
            text.position = [-bounds.extents.x / 2, 0, 0]
            label.position = middle - normalize(middle) * 0.5 + SIMD3(0, -2.2, 0)
            label.look(at: .zero, from: label.position, relativeTo: anchor)
            label.orientation = label.orientation * simd_quatf(angle: .pi, axis: [0, 1, 0]) // text faces the eye
            anchor.addChild(label)
        }
        return anchor
    }
}
