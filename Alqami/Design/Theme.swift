import SwiftUI

enum Theme {
    /// Alqami gold, from the asset catalog.
    static let gold = Color.accentColor
    static let ink = Color(red: 0.05, green: 0.045, blue: 0.035)
    static let card = Color(red: 0.11, green: 0.095, blue: 0.07)

    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
    }

    static let cornerRadius: CGFloat = 22
    static let controlSize: CGFloat = 48

    static let background = LinearGradient(
        colors: [Color(red: 0.11, green: 0.085, blue: 0.05), ink],
        startPoint: .top, endPoint: .bottom
    )
}

/// The Alqami calligraphic mark (white artwork from Alqami 8, drawn as a template so it takes any colour).
struct AlqamiLogo: View {
    var height: CGFloat = 28

    var body: some View {
        Image("AlqamiLogo")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .frame(height: height)
            .foregroundStyle(Theme.gold)
            .accessibilityLabel("علقمي Alqami")
    }
}

/// A round glass button for AR screens.
struct GlassIconButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        // Apple's own glass button: a custom glass layer on a plain button can swallow the tap on iOS 26.
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .frame(width: Theme.controlSize - 12, height: Theme.controlSize - 12)
                .contentShape(.circle)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(label)
    }
}

/// The language switch shown in every room's toolbar.
struct LanguageMenu: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Menu {
            Button("العربية") { settings.language = .ar }
            Button("English") { settings.language = .en }
        } label: {
            Image(systemName: "globe")
        }
        .accessibilityLabel(settings.t("اللغة", "Language"))
    }
}

extension View {
    /// An AR camera view: full screen, and always drawn left-to-right (the app's Arabic right-to-left layout must not
    /// mirror the camera's own view; the panels on top stay right-to-left).
    func arSurface() -> some View {
        environment(\.layoutDirection, .leftToRight).ignoresSafeArea()
    }

    /// The panel style used over the camera.
    func glassPanel() -> some View {
        padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .glassEffect(.regular, in: .rect(cornerRadius: Theme.cornerRadius))
    }
}

/// Shown over an AR screen when the camera didn't start, instead of a black screen.
struct CameraStuckBanner: View {
    let retry: () -> Void
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            Image(systemName: "camera.badge.ellipsis").font(.largeTitle).foregroundStyle(Theme.gold)
            Text(settings.t("لم تبدأ الكاميرا", "The camera didn't start")).font(.headline)
            Text(settings.t("أغلق التطبيقات الأخرى التي تستخدم الكاميرا ثم حاول مجدداً.",
                            "Close other apps using the camera, then try again."))
                .font(.subheadline).multilineTextAlignment(.center).foregroundStyle(.secondary)
            HStack {
                Button(settings.t("حاول مجدداً", "Try again"), systemImage: "arrow.clockwise", action: retry)
                    .buttonStyle(.glassProminent)
                Button(settings.t("الإعدادات", "Settings"), systemImage: "gear") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .buttonStyle(.glass)
            }
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: 340)
        .glassEffect(.regular, in: .rect(cornerRadius: Theme.cornerRadius))
        .padding()
    }
}
