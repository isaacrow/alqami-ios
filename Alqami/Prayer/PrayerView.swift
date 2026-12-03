import CoreLocation
import Observation
import SwiftUI

/// The compass heading, for the Qibla arrow (from Daldal).
@Observable
final class HeadingProvider: NSObject, CLLocationManagerDelegate {
    private(set) var heading: Double?
    @ObservationIgnored private let manager = CLLocationManager()

    func start() {
        guard CLLocationManager.headingAvailable() else { return }
        manager.delegate = self
        manager.headingFilter = 2
        manager.startUpdatingHeading()
    }

    func stop() { manager.stopUpdatingHeading() }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        Task { @MainActor in self.heading = value }
    }
}

/// Prayer awareness for visitors and pilgrims: today's times (Ja'fari method, calculated offline), and tours and
/// narration pause at the adhan.
enum PrayerClock {
    /// Karbala, used until the visitor's location is known.
    static let karbala = CLLocationCoordinate2D(latitude: 32.6160, longitude: 44.0249)

    /// True for the first few minutes after a prayer's time begins, when narration should give way to the adhan.
    static func isPrayerTime(at coordinate: CLLocationCoordinate2D?, now: Date = .now, minutes: Double = 6) -> Bool {
        let times = PrayerTimes(date: now, coordinate: coordinate ?? karbala, method: .jafari)
        return PrayerTimes.Prayer.allCases.filter { $0 != .sunrise }.contains { prayer in
            guard let time = times.times[prayer] else { return false }
            let since = now.timeIntervalSince(time)
            return since >= 0 && since < minutes * 60
        }
    }

    static func name(_ prayer: PrayerTimes.Prayer, _ language: AppLanguage) -> String {
        let ar = language == .ar
        switch prayer {
        case .fajr: return ar ? "الفجر" : "Fajr"
        case .sunrise: return ar ? "الشروق" : "Sunrise"
        case .dhuhr: return ar ? "الظهر" : "Dhuhr"
        case .asr: return ar ? "العصر" : "Asr"
        case .maghrib: return ar ? "المغرب" : "Maghrib"
        case .isha: return ar ? "العشاء" : "Isha"
        }
    }
}

/// Today's prayer times where the visitor is, the next one, and a Qibla compass.
struct PrayerView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LocationService.self) private var location
    @State private var compass = HeadingProvider()

    private var coordinate: CLLocationCoordinate2D { location.location?.coordinate ?? PrayerClock.karbala }

    var body: some View {
        let times = PrayerTimes(date: .now, coordinate: coordinate, method: .jafari)
        let next = times.next(after: .now)
        List {
            Section {
                if let next {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(settings.t("الصلاة القادمة", "Next prayer")).font(.caption).foregroundStyle(.secondary)
                        Text(PrayerClock.name(next.0, settings.language)).font(.title.weight(.bold))
                        Text(next.1, style: .relative).font(.headline.monospacedDigit()).foregroundStyle(Theme.gold)
                    }
                }
            }
            Section(settings.t("مواقيت اليوم (المنهج الجعفري)", "Today's times (Ja'fari method)")) {
                ForEach(PrayerTimes.Prayer.allCases) { prayer in
                    HStack {
                        Text(PrayerClock.name(prayer, settings.language))
                        Spacer()
                        if let time = times.times[prayer] {
                            Text(time, format: .dateTime.hour().minute()).monospacedDigit()
                        }
                    }
                    .fontWeight(next?.0 == prayer ? .bold : .regular)
                }
            }
            Section(settings.t("القبلة", "Qibla")) {
                qiblaCompass
            }
            Section {
                Text(settings.t("تتوقف الجولات والقراءة الصوتية تلقائياً عند الأذان.", "Tours and narration pause by themselves at the adhan."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("الصلاة", "Prayer"))
        .onAppear {
            location.start()
            compass.start()
        }
        .onDisappear { compass.stop() }
    }

    private var qiblaCompass: some View {
        let qibla = PrayerTimes.qibla(from: coordinate)
        let facing = compass.heading ?? 0
        let aligned = compass.heading.map { abs((qibla - $0 + 540).truncatingRemainder(dividingBy: 360) - 180) < 5 } ?? false
        return VStack(spacing: Theme.Spacing.m) {
            ZStack {
                if ARPresence.shared.open == 0 {
                    // RealityKit: the Kaaba on the horizon ring, in its true direction as you turn.
                    Qibla3D(angle: qibla - facing, aligned: aligned)
                        .frame(height: 220)
                } else {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(aligned ? .green : Theme.gold)
                        .rotationEffect(.degrees(qibla - facing))
                }
            }
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .leftToRight)
            Text(compass.heading == nil
                 ? settings.t("القبلة على \(Int(qibla.rounded()))° من الشمال.", "Qibla is \(Int(qibla.rounded()))° from north.")
                 : (aligned ? settings.t("أنت تواجه القبلة.", "You're facing the Qibla.")
                            : settings.t("استدر حتى يشير السهم إلى الأعلى.", "Turn until the arrow points straight up.")))
                .font(.callout)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(.vertical, Theme.Spacing.m)
    }
}
