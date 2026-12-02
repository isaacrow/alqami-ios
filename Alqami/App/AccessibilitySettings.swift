import AVFoundation
import SwiftUI
import UIKit

/// Comfort mode and audio description, readable from anywhere (AR screens included).
/// Each is "automatic" by default: comfort follows iOS Reduce Motion, audio description follows VoiceOver.
enum AccessibilityPrefs {
    /// 0 automatic, 1 on, 2 off.
    private static func choice(_ key: String) -> Int { UserDefaults.standard.integer(forKey: key) }

    /// Less motion: no spinning models, particle bursts, floating dust or bobbing characters; gentle transitions.
    static var comfort: Bool {
        if ThermalGuard.isHot { return true } // a warm iPhone gets the lighter effects too
        switch choice("a11y.comfort") {
        case 1: return true
        case 2: return false
        default: return UIAccessibility.isReduceMotionEnabled
        }
    }

    /// AR moments spoken aloud: what was placed and how big, what the Lens recognised, where you are.
    static var audioDescription: Bool {
        switch choice("a11y.describe") {
        case 1: true
        case 2: false
        default: UIAccessibility.isVoiceOverRunning
        }
    }

    private static let voice = AVSpeechSynthesizer()

    /// Says a short description: through VoiceOver when it's on, else with the app's voice.
    static func describe(ar: String, en: String) {
        guard audioDescription else { return }
        let language = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "ar") ?? .ar
        let text = language == .ar ? ar : en
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: text)
        } else {
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = VoiceLibrary.best(for: language)
            voice.stopSpeaking(at: .word)
            voice.speak(utterance)
        }
    }
}

struct AccessibilitySettingsView: View {
    @Environment(AppSettings.self) private var settings
    @AppStorage("a11y.comfort") private var comfort = 0
    @AppStorage("a11y.describe") private var describe = 0
    @AppStorage("a11y.easyRead") private var easyRead = false
    @State private var confirmClear = false
    @State private var cleared = false

    var body: some View {
        Form {
            Section {
                Picker(settings.t("وضع الراحة", "Comfort mode"), selection: $comfort) {
                    Text(settings.t("تلقائي", "Automatic")).tag(0)
                    Text(settings.t("مفعّل", "On")).tag(1)
                    Text(settings.t("متوقف", "Off")).tag(2)
                }
            } footer: {
                Text(settings.t("حركة أقل: لا دوران للنماذج ولا جسيمات ولا غبار متطاير ولا تمايل للشخصيات. «تلقائي» يتبع إعداد «تقليل الحركة» في iPhone.",
                                "Less motion: no spinning models, particle bursts, floating dust or bobbing characters. Automatic follows the iPhone's Reduce Motion setting."))
            }
            Section {
                Picker(settings.t("الوصف الصوتي", "Audio description"), selection: $describe) {
                    Text(settings.t("تلقائي", "Automatic")).tag(0)
                    Text(settings.t("مفعّل", "On")).tag(1)
                    Text(settings.t("متوقف", "Off")).tag(2)
                }
            } footer: {
                Text(settings.t("يصف لحظات الواقع المعزز بالصوت: ما وُضع وحجمه، وما تعرّفت عليه العدسة. «تلقائي» يعمل مع VoiceOver.",
                                "Describes AR moments aloud: what was placed and how big, what the Lens recognised. Automatic turns it on with VoiceOver."))
            }
            Section {
                Toggle(settings.t("قراءة سهلة", "Easy read"), isOn: $easyRead)
            } footer: {
                Text(settings.t("نصوص أقصر بخط أكبر في صفحات القطع: أول جملتين فقط، والباقي عند الطلب.",
                                "Shorter text in larger type on object pages: the first two sentences, the rest on request."))
            }
            Section {
                Label(settings.t("حجم النص يتبع إعداد iPhone (الإعدادات › تسهيلات الاستخدام › حجم النص).",
                                 "Text size follows the iPhone's setting (Settings › Accessibility › Larger Text)."), systemImage: "textformat.size")
                Label(settings.t("كل الأزرار تعمل مع VoiceOver والتحكم الصوتي.", "Every button works with VoiceOver and Voice Control."), systemImage: "accessibility")
            }
            Section {
                if cleared {
                    Label(settings.t("مُسحت. أغلق علقمي وافتحه من جديد.", "Cleared. Close Alqami and open it again."), systemImage: "checkmark.circle")
                } else {
                    Button(settings.t("امسح بياناتي من هذا الجهاز", "Clear my data from this iPhone"), systemImage: "trash", role: .destructive) {
                        confirmClear = true
                    }
                }
            } footer: {
                Text(settings.t("المفضلة، وسجل الزيارة، والبطاقات، والتقييمات، والإعدادات. لا يُحفظ شيء منها خارج هذا الجهاز أصلاً. ذكرياتك ومسوحاتك تبقى، وتُحذف من صفحاتها.",
                                "Favourites, visit history, cards, ratings and settings. None of it ever leaves this iPhone. Your memories and scans stay; delete those from their own pages."))
            }
        }
        .navigationTitle(settings.t("تسهيلات الاستخدام", "Accessibility"))
        .confirmationDialog(settings.t("مسح كل بياناتك من هذا الجهاز؟ لا يمكن التراجع.", "Clear all your data from this iPhone? This can't be undone."),
                            isPresented: $confirmClear, titleVisibility: .visible) {
            Button(settings.t("امسح", "Clear"), role: .destructive) {
                if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
                Keychain.delete("gemini.key")
                cleared = true
            }
        }
    }
}
