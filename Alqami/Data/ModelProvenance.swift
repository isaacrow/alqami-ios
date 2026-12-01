import SwiftUI

/// How a 3D model was made, shown on every model (London Charter practice: say what a model is based on, and how
/// certain it is). The paradata — the sources and methods — is a tap away.
enum ModelProvenance {
    /// Captured from the real object (Object Capture, photogrammetry, a museum scan).
    case scan
    /// Built by hand from the object's or monument's documented measurements.
    case measured
    /// An AI reconstruction from one photograph: the hidden sides are the model's guess.
    case aiFromPhoto
    /// The source of the model isn't recorded.
    case unrecorded

    static func of(_ artifact: Artifact) -> ModelProvenance {
        if artifact.isAIReconstruction || artifact.id.hasPrefix("ANE-") { return .aiFromPhoto }
        return .unrecorded
    }

    static func of(_ monument: Monument) -> ModelProvenance {
        guard let generator = monument.generator else { return .unrecorded }
        if generator.hasPrefix("TripoSR") { return .aiFromPhoto }
        if generator.hasPrefix("Hand-built") { return .measured }
        return .unrecorded
    }

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .scan: language == .ar ? "مسح من القطعة الحقيقية" : "Scanned from the real object"
        case .measured: language == .ar ? "مبني من القياسات الموثقة" : "Built from documented measurements"
        case .aiFromPhoto: language == .ar ? "إعادة بناء بالذكاء الاصطناعي من صورة" : "AI reconstruction from a photo"
        case .unrecorded: language == .ar ? "مصدر النموذج غير مسجّل" : "Model source not recorded"
        }
    }

    var systemImage: String {
        switch self {
        case .scan: "camera.viewfinder"
        case .measured: "ruler"
        case .aiFromPhoto: "sparkles"
        case .unrecorded: "questionmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .scan: .green
        case .measured: Theme.gold
        case .aiFromPhoto: .orange
        case .unrecorded: .gray
        }
    }

    /// What is certain and what was inferred.
    func explanation(_ language: AppLanguage) -> String {
        let ar = language == .ar
        switch self {
        case .scan:
            return ar ? "صُوِّر النموذج من القطعة نفسها من جهات كثيرة، فشكله وألوانه قريبة جداً من الأصل."
                      : "The model was captured from the object itself from many sides, so its shape and colours are close to the original."
        case .measured:
            return ar ? "بُني النموذج يدوياً من أبعاد المعلم ونِسَبه الموثقة. الشكل العام دقيق، أما الزخارف والتفاصيل الصغيرة فتقريبية."
                      : "Built by hand from the monument's documented dimensions and proportions. The overall form is accurate; decoration and small details are approximate."
        case .aiFromPhoto:
            return ar ? "صنع الذكاء الاصطناعي هذا النموذج من صورة واحدة. الجهة الظاهرة في الصورة موثوقة، أما الجوانب والخلف المخفية فهي تخمين من النموذج وقد تختلف عن الأصل."
                      : "An AI made this model from a single photograph. The side seen in the photo is reliable; the hidden sides and back are the AI's guess and may differ from the real object."
        case .unrecorded:
            return ar ? "لم يُسجَّل كيف صُنع هذا النموذج. تعامل معه كتوضيح لا كوثيقة."
                      : "How this model was made isn't recorded. Treat it as an illustration, not a record."
        }
    }
}

/// The badge on a 3D model; tap for how it was made.
struct ProvenanceBadge: View {
    let provenance: ModelProvenance
    /// The photo or record the model came from, and the tool that made it, when known.
    var source: URL?
    var method: String?
    @Environment(AppSettings.self) private var settings
    @State private var showing = false

    var body: some View {
        Button {
            showing = true
        } label: {
            Label(provenance.title(settings.language), systemImage: provenance.systemImage)
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundStyle(.white)
                .background(provenance.color.opacity(0.35), in: .capsule)
                .overlay(Capsule().strokeBorder(provenance.color.opacity(0.7)))
        }
        .buttonStyle(.plain)
        .accessibilityHint(settings.t("كيف صُنع هذا النموذج", "How this model was made"))
        .sheet(isPresented: $showing) {
            NavigationStack {
                List {
                    Section {
                        Label(provenance.title(settings.language), systemImage: provenance.systemImage)
                            .font(.headline)
                            .foregroundStyle(provenance.color)
                        Text(provenance.explanation(settings.language))
                    }
                    if let method {
                        Section(settings.t("الطريقة", "Method")) { Text(method).font(.footnote) }
                    }
                    if let source {
                        Section(settings.t("المصدر", "Source")) {
                            Link(destination: source) {
                                Label(settings.t("الصورة أو السجل الأصلي ورخصته", "The original photo or record, and its licence"),
                                      systemImage: "link")
                            }
                        }
                    }
                }
                .navigationTitle(settings.t("كيف صُنع هذا النموذج", "How this model was made"))
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
    }
}
