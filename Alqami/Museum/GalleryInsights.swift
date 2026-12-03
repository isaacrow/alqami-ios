import CoreLocation
import Observation
import SwiftUI
import UIKit

// MARK: Beacon zones

/// Bluetooth beacons (iBeacon) beside exhibits: when the visitor stands at one, a gentle tap and a card offer that
/// object, like the zone triggers in the museum-AR playbook. The museum lists its beacons in `beacons.json`
/// (`[{"uuid": "...", "major": 1, "minor": 7, "artifact": "<id>"}]`); with none listed, nothing runs.
@Observable
final class GalleryBeacons: NSObject, CLLocationManagerDelegate {
    nonisolated struct Beacon: Codable, Sendable {
        let uuid: String
        let major: Int
        let minor: Int
        let artifact: String
    }

    /// The Lens key of the object the visitor is standing at, until they open or dismiss it.
    var nearby: String?

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var beacons: [Beacon] = []
    @ObservationIgnored private var shown: [String: Date] = [:]
    @ObservationIgnored private var started = false

    func start() {
        guard !started else { return }
        started = true
        guard let url = ContentFiles.url("beacons", "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Beacon].self, from: data), !list.isEmpty,
              CLLocationManager.isRangingAvailable() else { return }
        beacons = list
        manager.delegate = self
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        for uuid in Set(list.compactMap { UUID(uuidString: $0.uuid) }) {
            manager.startRangingBeacons(satisfying: CLBeaconIdentityConstraint(uuid: uuid))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didRange beacons: [CLBeacon],
                                     satisfying constraint: CLBeaconIdentityConstraint) {
        let close = beacons.filter { $0.proximity == .immediate || $0.proximity == .near }
            .min { $0.accuracy < $1.accuracy }
            .map { (uuid: $0.uuid.uuidString, major: $0.major.intValue, minor: $0.minor.intValue) }
        Task { @MainActor in self.arrived(at: close) }
    }

    private func arrived(at beacon: (uuid: String, major: Int, minor: Int)?) {
        guard let beacon, nearby == nil,
              let match = beacons.first(where: { $0.uuid.caseInsensitiveCompare(beacon.uuid) == .orderedSame
                  && $0.major == beacon.major && $0.minor == beacon.minor }) else { return }
        // Once every ten minutes per object, so standing still isn't a stream of taps.
        if let last = shown[match.artifact], Date().timeIntervalSince(last) < 600 { return }
        shown[match.artifact] = Date()
        nearby = LensKey.artifact(match.artifact)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

/// The card that slides up when the visitor stands at a beacon.
struct NearbyBanner: View {
    let key: String
    let open: () -> Void
    let dismiss: () -> Void
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts

    var body: some View {
        let id = key.replacingOccurrences(of: "artifact:", with: "")
        if let artifact = artifacts.artifacts.first(where: { $0.id == id }) {
            HStack(spacing: Theme.Spacing.m) {
                Image(systemName: "dot.radiowaves.left.and.right").foregroundStyle(Theme.gold)
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("أنت عند", "You're at")).font(.caption).foregroundStyle(.secondary)
                    Text(artifact.title.text(settings.language)).font(.subheadline.weight(.semibold)).lineLimit(1)
                }
                Spacer()
                Button(settings.t("افتح", "Open"), action: open).buttonStyle(.glassProminent).foregroundStyle(.black)
                Button(action: dismiss) { Image(systemName: "xmark") }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel(settings.t("إغلاق", "Close"))
            }
            .glassPanel()
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.bottom, 64)
        }
    }
}

// MARK: Dwell insights

/// Which objects hold visitors' attention: views and seconds spent per object, counted on this device only, with no
/// identity of any kind. For the museum's own iPads (kiosk mode), shown to staff and exportable as CSV.
enum DwellLog {
    private static let key = "dwell.log"

    struct Entry: Codable {
        var views = 0
        var seconds: Double = 0
    }

    static var entries: [String: Entry] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let entries = try? JSONDecoder().decode([String: Entry].self, from: data) else { return [:] }
        return entries
    }

    static func record(_ id: String, seconds: Double) {
        guard seconds > 1 else { return }
        var all = entries
        all[id, default: Entry()].views += 1
        all[id, default: Entry()].seconds += min(seconds, 1800)
        if let data = try? JSONEncoder().encode(all) { UserDefaults.standard.set(data, forKey: key) }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
        UserDefaults.standard.removeObject(forKey: countsKey)
    }

    // Simple counts: Lens searches that found nothing, visit ratings.
    private static let countsKey = "insights.counts"

    static var counts: [String: Int] { UserDefaults.standard.dictionary(forKey: countsKey) as? [String: Int] ?? [:] }

    static func count(_ name: String) {
        var all = counts
        all[name, default: 0] += 1
        UserDefaults.standard.set(all, forKey: countsKey)
    }
}

struct GalleryInsightsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @State private var rows: [(id: String, title: String, entry: DwellLog.Entry)] = []

    var body: some View {
        List {
            Section {
                Text(settings.t("تُحسب على هذا الجهاز فقط ودون أي معرّف للزائر: كم مرة فُتحت كل قطعة وكم بقي الزوار معها.",
                                "Counted on this device only, with no visitor identity: how often each object was opened and how long visitors stayed with it."))
                    .font(.footnote)
            }
            Section(settings.t("العدسة والتقييم", "Lens and ratings")) {
                let counts = DwellLog.counts
                LabeledContent(settings.t("بحث لم تتعرف فيه العدسة على شيء", "Lens searches with no match"), value: "\(counts["lens.miss"] ?? 0)")
                LabeledContent(settings.t("فتح شاشات الواقع المعزز", "AR screens opened"), value: "\(counts["ar.open"] ?? 0)")
                LabeledContent(settings.t("تعرّف صحيح / خاطئ (حسب الزوار)", "Recognitions confirmed / rejected by visitors"),
                               value: "\(counts["lens.right"] ?? 0) / \(counts["lens.wrong"] ?? 0)")
                LabeledContent(settings.t("جلسات بالعربية / بالإنجليزية", "Sessions in Arabic / English"),
                               value: "\(counts["lang.ar"] ?? 0) / \(counts["lang.en"] ?? 0)")
                let ratings = (1...5).map { counts["rating.\($0)"] ?? 0 }
                let total = ratings.reduce(0, +)
                LabeledContent(settings.t("تقييمات الزيارة", "Visit ratings"),
                               value: total == 0 ? "—" : String(format: "%.1f / 5 · %d", Double(zip(1...5, ratings).map { $0 * $1 }.reduce(0, +)) / Double(total), total))
            }
            Section(settings.t("الأكثر جذباً", "Holding attention most")) {
                if rows.isEmpty {
                    Text(settings.t("لا بيانات بعد.", "No data yet.")).foregroundStyle(.secondary)
                }
                ForEach(rows, id: \.id) { row in
                    HStack {
                        Text(row.title).lineLimit(2)
                        Spacer()
                        VStack(alignment: .trailing) {
                            Text(Duration.seconds(row.entry.seconds / Double(max(row.entry.views, 1)))
                                .formatted(.units(allowed: [.minutes, .seconds], width: .narrow)))
                                .monospacedDigit()
                            Text(settings.t("\(row.entry.views) مشاهدة", "\(row.entry.views) views"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section {
                ShareLink(item: csv, preview: SharePreview("alqami-insights.csv")) {
                    Label(settings.t("تصدير CSV", "Export CSV"), systemImage: "square.and.arrow.up")
                }
                Button(settings.t("مسح البيانات", "Clear the data"), systemImage: "trash", role: .destructive) {
                    DwellLog.clear()
                    load()
                }
            }
        }
        .navigationTitle(settings.t("رؤى القاعات", "Gallery insights"))
        .onAppear(perform: load)
    }

    private func load() {
        rows = DwellLog.entries.map { id, entry in
            (id, artifacts.artifacts.first { $0.id == id }?.title.text(settings.language) ?? id, entry)
        }
        .sorted { $0.entry.seconds > $1.entry.seconds }
    }

    private var csv: String {
        "id,views,total_seconds,average_seconds\n" + rows.map { row in
            "\(row.id),\(row.entry.views),\(Int(row.entry.seconds)),\(Int(row.entry.seconds / Double(max(row.entry.views, 1))))"
        }.joined(separator: "\n")
    }
}
