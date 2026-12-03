import Observation
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Museum kiosk mode, for iPads on stands in the galleries: visitor features only (no Studio, no settings), and
/// after a while untouched everything closes and a welcome screen invites the next visitor. Staff leave it by holding
/// the logo on the welcome screen and typing the PIN. (For a fully locked iPad, also turn on Guided Access:
/// Settings › Accessibility › Guided Access.)
@Observable
final class KioskController {
    private(set) var enabled: Bool { didSet { UserDefaults.standard.set(enabled, forKey: "kiosk.enabled") } }
    /// The welcome screen is showing.
    var attract = false
    /// Changes when the app resets, so every screen and sheet closes.
    private(set) var session = UUID()
    var idleSeconds: Double { didSet { UserDefaults.standard.set(idleSeconds, forKey: "kiosk.idle") } }

    @ObservationIgnored private var pin: String { didSet { UserDefaults.standard.set(pin, forKey: "kiosk.pin") } }
    @ObservationIgnored private var lastTouch = Date.now
    @ObservationIgnored private var timer: Task<Void, Never>?

    init() {
        enabled = UserDefaults.standard.bool(forKey: "kiosk.enabled")
        idleSeconds = UserDefaults.standard.object(forKey: "kiosk.idle") as? Double ?? 120
        pin = UserDefaults.standard.string(forKey: "kiosk.pin") ?? ""
        if enabled { start() }
    }

    func turnOn(pin: String) {
        guard pin.count >= 4 else { return }
        self.pin = pin
        enabled = true
        attract = true
        start()
    }

    /// Staff only: the PIN that was set when kiosk mode was turned on.
    func turnOff(pin: String) -> Bool {
        guard pin == self.pin else { return false }
        enabled = false
        attract = false
        timer?.cancel()
        timer = nil
        return true
    }

    /// Any touch keeps the session alive.
    func touched() { lastTouch = .now }

    func begin() {
        attract = false
        lastTouch = .now
    }

    private func start() {
        TouchObserver.install { [weak self] in self?.touched() }
        timer?.cancel()
        timer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard let self, self.enabled, !self.attract else { continue }
                if Date.now.timeIntervalSince(self.lastTouch) > self.idleSeconds {
                    self.session = UUID() // closes every open screen
                    self.attract = true
                }
            }
        }
    }
}

/// The welcome screen between visitors.
struct KioskAttractView: View {
    @Environment(KioskController.self) private var kiosk
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @State private var index = 0
    @State private var askingPin = false
    @State private var pin = ""
    @State private var wrong = false

    private var highlights: [Artifact] { Array(artifacts.artifacts.filter { $0.imageURL != nil }.prefix(24)) }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if !highlights.isEmpty {
                RemoteImage(url: highlights[index % highlights.count].imageURL)
                    .ignoresSafeArea()
                    .opacity(0.35)
                    .id(index)
                    .transition(.opacity)
            }
            VStack(spacing: Theme.Spacing.xl) {
                Spacer()
                AlqamiLogo(height: 90)
                    .onLongPressGesture(minimumDuration: 3) { askingPin = true }
                Text(settings.t("متحف علقمي للتراث", "Alqami Heritage Museum"))
                    .font(.largeTitle.weight(.bold))
                if !highlights.isEmpty {
                    Text(highlights[index % highlights.count].title.text(settings.language))
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                Spacer()
                Button {
                    kiosk.begin()
                } label: {
                    Label(settings.t("اضغط للبدء", "Tap to begin"), systemImage: "hand.tap")
                        .font(.title2.weight(.semibold))
                        .padding(.horizontal, 40)
                        .padding(.vertical, 18)
                }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
                HStack {
                    Button("العربية") { settings.language = .ar }
                    Text("·")
                    Button("English") { settings.language = .en }
                }
                .font(.headline)
                .padding(.bottom, Theme.Spacing.xl)
            }
            .padding()
        }
        .contentShape(.rect)
        .onTapGesture { kiosk.begin() }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(6))
                withAnimation(.easeInOut(duration: 1.2)) { index += 1 }
            }
        }
        .alert(settings.t("رمز الموظفين", "Staff PIN"), isPresented: $askingPin) {
            SecureField("PIN", text: $pin).keyboardType(.numberPad)
            Button(settings.t("إيقاف وضع الكشك", "Turn off kiosk mode")) {
                wrong = !kiosk.turnOff(pin: pin)
                pin = ""
            }
            Button(settings.t("إلغاء", "Cancel"), role: .cancel) { pin = "" }
        }
        .alert(settings.t("رمز غير صحيح", "Wrong PIN"), isPresented: $wrong) { Button("OK") {} }
    }
}

/// Turning kiosk mode on (from the language menu).
struct KioskSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(KioskController.self) private var kiosk
    @Environment(AppSettings.self) private var settings
    @State private var pin = ""

    var body: some View {
        @Bindable var kiosk = kiosk
        Form {
            Section {
                Text(settings.t("لأجهزة iPad في قاعات المتحف: تظهر ميزات الزوار فقط، وبعد مدة دون لمس يعود الجهاز إلى شاشة الترحيب للزائر التالي.",
                                "For iPads in the galleries: visitor features only, and after a while untouched it returns to a welcome screen for the next visitor."))
                    .font(.callout)
            }
            Section(settings.t("رمز الموظفين (٤ أرقام أو أكثر)", "Staff PIN (4+ digits)")) {
                SecureField("PIN", text: $pin).keyboardType(.numberPad)
            }
            Section(settings.t("العودة إلى شاشة الترحيب بعد", "Return to the welcome screen after")) {
                Picker("", selection: $kiosk.idleSeconds) {
                    Text(settings.t("دقيقة", "1 minute")).tag(60.0)
                    Text(settings.t("دقيقتين", "2 minutes")).tag(120.0)
                    Text(settings.t("٥ دقائق", "5 minutes")).tag(300.0)
                }
                .pickerStyle(.segmented)
            }
            Section {
                Button(settings.t("تشغيل وضع الكشك", "Turn on kiosk mode")) {
                    kiosk.turnOn(pin: pin)
                    dismiss()
                }
                .disabled(pin.count < 4)
            } footer: {
                Text(settings.t("للخروج: اضغط مطولاً على الشعار في شاشة الترحيب ٣ ثوانٍ واكتب الرمز. لقفل الجهاز كلياً فعّل «الوصول الموجّه» من إعدادات iPad › تسهيلات الاستخدام.",
                                "To leave: hold the logo on the welcome screen for 3 seconds and type the PIN. To lock the iPad completely, also turn on Guided Access in iPad Settings › Accessibility."))
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                NavigationLink { GalleryInsightsView() } label: {
                    Label(settings.t("رؤى القاعات: ما الذي يجذب الزوار", "Gallery insights: what holds visitors"), systemImage: "chart.bar.xaxis")
                        .frame(maxWidth: .infinity)
                }
                NavigationLink { LabelSheetsView() } label: {
                    Label(settings.t("اطبع بطاقات QR للقطع", "Print QR labels for the objects"), systemImage: "qrcode")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.glass)
            .padding()
        }
        .navigationTitle(settings.t("وضع الكشك للمتحف", "Museum kiosk mode"))
    }
}

/// Sees every touch in the app's window — full-screen AR screens included — without taking any of them, so kiosk
/// mode knows a visitor is still there.
final class TouchObserver: UIGestureRecognizer {
    var onTouch: () -> Void = {}

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onTouch()
        state = .failed // never claims the touch
    }

    static func install(_ onTouch: @escaping () -> Void) {
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows where !(window.gestureRecognizers ?? []).contains(where: { $0 is TouchObserver }) {
                let observer = TouchObserver(target: nil, action: nil)
                observer.cancelsTouchesInView = false
                observer.delaysTouchesBegan = false
                observer.onTouch = onTouch
                window.addGestureRecognizer(observer)
            }
        }
    }
}

/// The language switch shown in every room's toolbar.
struct LanguageMenu: View {
    @Environment(AppSettings.self) private var settings
    @Environment(KioskController.self) private var kiosk
    @State private var kioskSetup = false

    var body: some View {
        Menu {
            Button("العربية") { settings.language = .ar }
            Button("English") { settings.language = .en }
            if !kiosk.enabled {
                Divider()
                Button(settings.t("وضع الكشك للمتحف…", "Museum kiosk mode…"), systemImage: "ipad.landscape") { kioskSetup = true }
            }
        } label: {
            Image(systemName: "globe")
        }
        .accessibilityLabel(settings.t("اللغة", "Language"))
        .sheet(isPresented: $kioskSetup) { NavigationStack { KioskSetupView() } }
    }
}

