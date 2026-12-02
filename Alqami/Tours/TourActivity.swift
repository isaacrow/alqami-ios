import ActivityKit
import Foundation

/// A running tour on the Lock Screen and in the Dynamic Island: which stop, how many, playing or paused.
/// Shared by the app (which starts and updates it) and the widget extension (which draws it).
nonisolated struct TourActivityAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable, Sendable {
        var stop: Int
        var stopTitle: String
        var playing: Bool
    }

    var tourTitle: String
    var total: Int
}

#if !WIDGET_EXTENSION
/// Starts, updates and ends the tour's Live Activity from the tour player.
enum TourActivityController {
    private static var current: Activity<TourActivityAttributes>?

    static func show(tour: String, total: Int, stop: Int, title: String, playing: Bool) {
        let state = TourActivityAttributes.ContentState(stop: stop, stopTitle: title, playing: playing)
        if let current {
            Task { await current.update(ActivityContent(state: state, staleDate: nil)) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled, playing else { return }
        current = try? Activity.request(attributes: TourActivityAttributes(tourTitle: tour, total: total),
                                        content: ActivityContent(state: state, staleDate: nil))
    }

    static func end() {
        guard let current else { return }
        self.current = nil
        Task { await current.end(nil, dismissalPolicy: .immediate) }
    }
}
#endif
