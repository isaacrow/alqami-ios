import SwiftUI
import UIKit

/// "Read this inscription" (after ETH Zurich's exhibition app): photograph an inscription, a manuscript line, a coin
/// or a seal, and Gemini reads it: the script and language, the text as written, and a translation into the visitor's
/// language. Labelled as an AI reading, with its uncertainty, never as the museum's record.
struct InscriptionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(GeminiSettings.self) private var gemini
    @State private var photo: UIImage?
    @State private var camera = false
    @State private var reading: String?
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    if let photo {
                        Image(uiImage: photo).resizable().scaledToFit().clipShape(.rect(cornerRadius: Theme.cornerRadius))
                    } else {
                        ContentUnavailableView(settings.t("صوّر نقشاً أو سطراً مكتوباً", "Photograph an inscription or a written line"),
                                               systemImage: "character.book.closed",
                                               description: Text(settings.t("نقش على حجر، سطر في مخطوطة، كتابة على عملة أو ختم: يقرؤها علقمي ويترجمها.",
                                                                            "Carved stone, a manuscript line, the writing on a coin or seal: Alqami reads and translates it.")))
                    }
                    Button { camera = true } label: {
                        Label(photo == nil ? settings.t("التقط صورة", "Take a photo") : settings.t("صورة أخرى", "Another photo"), systemImage: "camera")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent).foregroundStyle(.black)
                    .controlSize(.large)
                    if busy { ProgressView(settings.t("يقرأ النقش…", "Reading the inscription…")).frame(maxWidth: .infinity) }
                    if let reading {
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                            Label(settings.t("قراءة بالذكاء الاصطناعي، ليست سجل المتحف", "An AI reading, not the museum's record"), systemImage: "sparkles")
                                .font(.caption.weight(.semibold)).foregroundStyle(Theme.gold)
                            Text(reading).font(.body).textSelection(.enabled)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Theme.Spacing.l)
                        .background(Theme.card, in: .rect(cornerRadius: Theme.cornerRadius))
                    }
                    if !gemini.hasKey {
                        Text(settings.t("يحتاج مفتاح Gemini في إعدادات الصوت والذكاء.", "Needs a Gemini key in the voice and AI settings."))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(Theme.Spacing.l)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(settings.t("اقرأ النقش", "Read an inscription"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(settings.t("إغلاق", "Close")) { dismiss() } } }
            .fullScreenCover(isPresented: $camera) {
                CameraCapture { image in
                    photo = image
                    read(image)
                }
                .ignoresSafeArea()
            }
        }
    }

    private func read(_ image: UIImage) {
        guard let jpeg = image.resizedForUpload().jpegData(compressionQuality: 0.8) else { return }
        reading = nil
        busy = true
        let language = settings.language == .ar ? "Arabic" : "English"
        let reader = GeminiText(instruction: """
            You read inscriptions for a heritage museum in Iraq: cuneiform, Aramaic, Arabic (including Kufic and Thuluth \
            calligraphy), Persian, Ottoman Turkish, Hebrew, Syriac, Greek and Latin. Be careful and honest: if a part is \
            unclear or you are unsure, say so plainly instead of guessing. Never invent text that isn't visible.
            """, keeper: gemini.keeperURL, key: Keychain.read("gemini.key"))
        let prompt = """
            Read the writing in this photo. Answer in \(language), in this order, with short headings:
            1. Script and language. 2. The text as written (transcribe it). 3. Translation. 4. What it likely is \
            (for example a dedication, a Quranic verse, a name, a date), and how sure you are.
            """
        Task {
            reading = await reader.ask(prompt, jpeg: jpeg)
                ?? settings.t("تعذّرت القراءة الآن. تأكد من مفتاح Gemini والاتصال.", "Couldn't read it right now. Check the Gemini key and the connection.")
            busy = false
        }
    }
}

extension UIImage {
    /// At most 1600 px on the long side, so uploads stay small.
    func resizedForUpload(maxSide: CGFloat = 1600) -> UIImage {
        let scale = min(1, maxSide / max(size.width, size.height))
        guard scale < 1 else { return self }
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        return UIGraphicsImageRenderer(size: target).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}

/// The system camera, for a single photo.
struct CameraCapture: UIViewControllerRepresentable {
    let onPhoto: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraCapture
        init(_ parent: CameraCapture) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onPhoto(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
