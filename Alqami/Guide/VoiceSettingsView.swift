import AVFoundation
import SwiftUI

/// The voices Alqami reads with: the visitor's choice, else the best installed (Premium, then Enhanced — Apple's
/// downloadable voices, the closest third-party apps can get to Siri's), or the visitor's own Personal Voice.
nonisolated enum VoiceLibrary {
    static func chosenIdentifier(_ language: AppLanguage) -> String? {
        UserDefaults.standard.string(forKey: "voice.\(language.rawValue)")
    }

    static func choose(_ identifier: String?, for language: AppLanguage) {
        UserDefaults.standard.set(identifier, forKey: "voice.\(language.rawValue)")
    }

    static func voices(for language: AppLanguage) -> [AVSpeechSynthesisVoice] {
        let prefix = language == .ar ? "ar" : "en"
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(prefix) }
            .sorted { rank($0) > rank($1) }
    }

    static func best(for language: AppLanguage, male: Bool? = nil) -> AVSpeechSynthesisVoice? {
        if let id = chosenIdentifier(language), let voice = AVSpeechSynthesisVoice(identifier: id) { return voice }
        let all = voices(for: language)
        if let male, let gendered = all.first(where: { $0.gender == (male ? .male : .female) && $0.quality != .default }) {
            return gendered
        }
        return all.first ?? AVSpeechSynthesisVoice(language: language.speechCode)
    }

    static func hasHighQuality(_ language: AppLanguage) -> Bool {
        voices(for: language).contains { $0.quality == .premium || $0.quality == .enhanced }
    }

    private static func rank(_ voice: AVSpeechSynthesisVoice) -> Int {
        var score = 0
        switch voice.quality {
        case .premium: score += 30
        case .enhanced: score += 20
        default: score += 0
        }
        if voice.voiceTraits.contains(.isPersonalVoice) { score += 40 }
        if voice.voiceTraits.contains(.isNoveltyVoice) { score -= 50 }
        return score
    }
}

struct VoiceSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(GeminiSettings.self) private var gemini
    @State private var narrator = Narrator()
    @State private var key = ""
    @State private var personal = AVSpeechSynthesizer.personalVoiceAuthorizationStatus

    var body: some View {
        @Bindable var gemini = gemini
        Form {
            Section {
                TextField(settings.t("رابط حارس المفاتيح (Cloudflare)", "Key keeper URL (Cloudflare)"), text: $gemini.keeperURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                SecureField(gemini.hasKey ? settings.t("مفتاح محفوظ (اكتب لتغييره)", "Key saved (type to change)") : settings.t("أو مفتاح Gemini API", "or a Gemini API key"),
                            text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { gemini.setKey(key); key = "" }
                if gemini.hasKey {
                    Button(settings.t("حذف المفتاح", "Remove the key"), role: .destructive) { gemini.setKey("") }
                }
                Label(gemini.isConfigured ? settings.t("الشخصيات تتكلم بـ Gemini Live", "The characters talk with Gemini Live")
                                          : settings.t("الشخصيات تتكلم على الجهاز", "The characters talk on device"),
                      systemImage: gemini.isConfigured ? "checkmark.circle.fill" : "iphone")
                    .foregroundStyle(gemini.isConfigured ? Theme.gold : .secondary)
            } header: {
                Text("Gemini Live")
            } footer: {
                Text(settings.t("حارس المفاتيح هو عامل Cloudflare في علقمي 8 (worker/token-worker.js) ويعطي رمزاً مؤقتاً فلا يُخزَّن المفتاح على الهاتف. المفتاح يُحفظ في سلسلة مفاتيح iPhone فقط.",
                                "The key keeper is Alqami 8's Cloudflare worker (worker/token-worker.js): it hands out a short-lived token, so no key lives on the phone. A key you type is kept only in the iPhone's Keychain."))
            }

            voiceSection(.ar, title: settings.t("صوت القراءة بالعربية", "Arabic reading voice"),
                         sample: "أهلاً بك في متحف علقمي للتراث العراقي.")
            voiceSection(.en, title: settings.t("صوت القراءة بالإنجليزية", "English reading voice"),
                         sample: "Welcome to the Alqami museum of Iraqi heritage.")

            Section {
                Button(settings.t("استخدم صوتي الشخصي", "Use my Personal Voice"), systemImage: "person.wave.2") {
                    Task {
                        personal = await AVSpeechSynthesizer.requestPersonalVoiceAuthorization()
                    }
                }
                .disabled(personal == .authorized || personal == .unsupported)
            } footer: {
                Text(settings.t("إن أنشأت «صوتاً شخصياً» في إعدادات iPhone (تسهيلات الاستخدام › الصوت الشخصي) يمكن لعلقمي القراءة به.",
                                "If you made a Personal Voice in iPhone Settings (Accessibility › Personal Voice), Alqami can read with it."))
            }
        }
        .navigationTitle(settings.t("الأصوات", "Voices"))
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(settings.t("تم", "Done")) {
                    if !key.isEmpty { gemini.setKey(key) }
                    dismiss()
                } } }
        .onDisappear { narrator.stop() }
    }

    @ViewBuilder
    private func voiceSection(_ language: AppLanguage, title: String, sample: String) -> some View {
        let voices = VoiceLibrary.voices(for: language)
        Section {
            Picker(title, selection: Binding(
                get: { VoiceLibrary.chosenIdentifier(language) ?? "" },
                set: { VoiceLibrary.choose($0.isEmpty ? nil : $0, for: language) })) {
                Text(settings.t("الأفضل تلقائياً", "Best available")).tag("")
                ForEach(voices, id: \.identifier) { voice in
                    Text("\(voice.name) · \(quality(voice))").tag(voice.identifier)
                }
            }
            Button(settings.t("استمع إلى عيّنة", "Play a sample"), systemImage: "play.circle") {
                narrator.speak(sample, language: language)
            }
        } header: {
            Text(title)
        } footer: {
            if !VoiceLibrary.hasHighQuality(language) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(settings.t("للحصول على صوت أوضح وأقرب إلى Siri، نزّل صوتاً «محسّناً» أو «متميزاً»: الإعدادات › تسهيلات الاستخدام › المحتوى المنطوق › الأصوات.",
                                    "For a clearer, Siri-like voice, download an Enhanced or Premium voice: Settings › Accessibility › Spoken Content › Voices."))
                    Button(settings.t("افتح الإعدادات", "Open Settings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            }
        }
    }

    private func quality(_ voice: AVSpeechSynthesisVoice) -> String {
        if voice.voiceTraits.contains(.isPersonalVoice) { return settings.t("صوتي", "Personal") }
        switch voice.quality {
        case .premium: return settings.t("متميز", "Premium")
        case .enhanced: return settings.t("محسّن", "Enhanced")
        default: return settings.t("عادي", "Standard")
        }
    }
}
