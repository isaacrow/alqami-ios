import ActivityKit
import SwiftUI
import WidgetKit

private let gold = Color(red: 0.85, green: 0.69, blue: 0.38)
private let ink = Color(red: 0.08, green: 0.065, blue: 0.045)

@main
struct AlqamiWidgets: WidgetBundle {
    var body: some Widget {
        ObjectOfTheDayWidget()
        TourActivityWidget()
    }
}

// MARK: The tour on the Lock Screen and in the Dynamic Island

struct TourActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TourActivityAttributes.self) { context in
            HStack(spacing: 14) {
                Image(systemName: context.state.playing ? "waveform" : "pause.fill")
                    .font(.title2)
                    .foregroundStyle(gold)
                    .frame(width: 44, height: 44)
                    .background(gold.opacity(0.15), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.tourTitle).font(.caption).foregroundStyle(.secondary)
                    Text(context.state.stopTitle).font(.headline).lineLimit(2)
                }
                Spacer(minLength: 0)
                Text("\(context.state.stop)/\(context.attributes.total)")
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(gold)
            }
            .padding(16)
            .activityBackgroundTint(ink)
            .activitySystemActionForegroundColor(gold)
            .widgetURL(URL(string: "alqami://tour"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.state.playing ? "waveform" : "pause.fill").foregroundStyle(gold)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.stop)/\(context.attributes.total)").monospacedDigit().foregroundStyle(gold)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 2) {
                        Text(context.state.stopTitle).font(.headline).lineLimit(2)
                        Text(context.attributes.tourTitle).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: "building.columns.fill").foregroundStyle(gold)
            } compactTrailing: {
                Text("\(context.state.stop)/\(context.attributes.total)").monospacedDigit().foregroundStyle(gold)
            } minimal: {
                Image(systemName: "building.columns.fill").foregroundStyle(gold)
            }
        }
    }
}

// MARK: Object of the day

nonisolated struct DayEntry: TimelineEntry, Sendable {
    let date: Date
    let id: String
    let titleAr: String
    let titleEn: String
    let periodAr: String
    let periodEn: String
}

nonisolated struct DayProvider: TimelineProvider {
    private struct Text2: Decodable { let ar: String; let en: String }
    private struct Item: Decodable { let id: String; let title: Text2; let period: Text2 }

    func placeholder(in context: Context) -> DayEntry { Self.sample }

    private static let sample = DayEntry(date: .now, id: "", titleAr: "قطعة اليوم", titleEn: "Object of the day",
                                         periodAr: "علقمي", periodEn: "Alqami")

    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
        completion(entry(for: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        let tomorrow = Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400))
        completion(Timeline(entries: [entry(for: .now)], policy: .after(tomorrow)))
    }

    /// The same object all day, a different one each day.
    private func entry(for date: Date) -> DayEntry {
        guard let url = Bundle.main.url(forResource: "artifacts", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([Item].self, from: data), !items.isEmpty else { return Self.sample }
        let day = Int(Calendar.current.startOfDay(for: date).timeIntervalSince1970 / 86_400)
        let item = items[(day * 7919) % items.count]
        return DayEntry(date: date, id: item.id, titleAr: item.title.ar, titleEn: item.title.en, periodAr: item.period.ar, periodEn: item.period.en)
    }
}

struct ObjectOfTheDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "object-of-the-day", provider: DayProvider()) { entry in
            ObjectOfTheDayView(entry: entry)
        }
        .configurationDisplayName("قطعة اليوم · Object of the day")
        .description("Every day, a different object from Alqami's collection.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct ObjectOfTheDayView: View {
    let entry: DayEntry
    @Environment(\.widgetFamily) private var family

    private var arabic: Bool { Locale.current.language.languageCode?.identifier == "ar" }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if family != .accessoryRectangular {
                Label(arabic ? "قطعة اليوم" : "Object of the day", systemImage: "building.columns.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(gold)
                Spacer(minLength: 0)
            }
            Text(arabic ? entry.titleAr : entry.titleEn)
                .font(family == .systemSmall ? .subheadline.weight(.semibold) : .headline)
                .lineLimit(3)
            Text(arabic ? entry.periodAr : entry.periodEn)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { ink }
        .widgetURL(entry.id.isEmpty ? nil : URL(string: "alqami://artifact/\(entry.id)"))
    }
}
