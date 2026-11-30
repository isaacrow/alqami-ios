import CoreLocation
import Observation
import simd

/// The visitor's location while a screen that needs it is open (from Daldal).
@Observable
final class LocationService {
    private(set) var location: CLLocation?
    private(set) var isDenied = false

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var session: CLServiceSession?

    func start() {
        guard task == nil else { return }
        session = CLServiceSession(authorization: .whenInUse)
        task = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.otherNavigation) {
                    guard let self else { return }
                    isDenied = update.authorizationDenied || update.authorizationDeniedGlobally
                    if let location = update.location { self.location = location }
                }
            } catch {
                // The stream only ends on cancellation or a CoreLocation failure; keep the last fix.
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        session?.invalidate()
        session = nil
    }
}

/// Converts between GPS coordinates and the metric frame ARKit uses with `.gravityAndHeading`:
/// +x is east, +y is up, -z is true north (from Daldal).
nonisolated enum GeoMath {
    static let earthRadius = 6_371_000.0

    /// East/north offset in metres from `origin` to `target` (equirectangular; under 0.1% error below 10 km).
    static func eastNorth(from origin: CLLocationCoordinate2D, to target: CLLocationCoordinate2D) -> SIMD2<Double> {
        let lat0 = origin.latitude * .pi / 180
        let dLat = (target.latitude - origin.latitude) * .pi / 180
        let dLon = (target.longitude - origin.longitude) * .pi / 180
        return SIMD2(dLon * cos(lat0) * earthRadius, dLat * earthRadius)
    }

    /// Beyond `maxDistance` the object is pulled closer and shrunk by the same factor, so it keeps the same
    /// apparent size and direction but isn't clipped by the renderer or lost in tracking drift.
    static func displayPlacement(offset: SIMD2<Double>, maxDistance: Double = 150) -> (position: SIMD3<Float>, scale: Float) {
        let distance = simd_length(offset)
        let k = distance > maxDistance ? maxDistance / distance : 1
        return (SIMD3(Float(offset.x * k), 0, Float(-offset.y * k)), Float(k))
    }

    static func bearing(from origin: CLLocationCoordinate2D, to target: CLLocationCoordinate2D) -> Double {
        let offset = eastNorth(from: origin, to: target)
        let degrees = atan2(offset.x, offset.y) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }
}
