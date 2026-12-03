import GroupActivities
import SwiftUI

/// SharePlay: look at the same object together over FaceTime. Whoever shares an object opens it on everyone's
/// phone in the call, and sharing another moves everyone on to it.
nonisolated struct ViewTogether: GroupActivity, Codable, Sendable {
    static let activityIdentifier = "net.alqami.app.view-together"

    /// The object's Lens key, e.g. "artifact:<id>".
    let key: String
    let title: String

    var metadata: GroupActivityMetadata {
        var metadata = GroupActivityMetadata()
        metadata.title = title
        metadata.subtitle = "Alqami · علقمي"
        metadata.type = .generic
        return metadata
    }
}

/// The SharePlay button for an object's page.
struct ViewTogetherButton: View {
    let key: String
    let title: String
    @Environment(AppSettings.self) private var settings
    @StateObject private var state = GroupStateObserver()

    var body: some View {
        if state.isEligibleForGroupSession {
            Button {
                Task { _ = try? await ViewTogether(key: key, title: title).activate() }
            } label: {
                Image(systemName: "shareplay")
            }
            .accessibilityLabel(settings.t("شاهدوها معاً عبر SharePlay", "View it together with SharePlay"))
        }
    }
}

/// Joins SharePlay sessions as they come and reports each object shared in them.
enum ViewTogetherSessions {
    static func listen(open: @escaping @MainActor (String) -> Void) async {
        for await session in ViewTogether.sessions() {
            session.join()
            open(session.activity.key)
            Task {
                for await activity in session.$activity.values { open(activity.key) }
            }
        }
    }
}
