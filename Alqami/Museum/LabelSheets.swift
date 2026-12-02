import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// Printable QR labels for staff (from Alqami 8's label sheet): every object's label on A4 sheets, eight a page
/// (95 × 66 mm), to stand beside the object. The QR opens the object's AR page in any phone camera (no app needed:
/// AR Quick Look) and opens the record straight away in Alqami. Each label also carries the title in Arabic and
/// English, the period, the object number, and one line on how to use it. Labels readable from about 3 m matter: QR
/// beside the label is what raises take-up in the research.
struct LabelSheetsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var category: String = ""
    @State private var file: URL?
    @State private var making = false

    private var chosen: [Artifact] {
        store.artifacts.filter { category.isEmpty || $0.category == category }
    }

    var body: some View {
        Form {
            Section {
                Picker(settings.t("القسم", "Section"), selection: $category) {
                    Text(settings.t("كل المجموعة", "The whole collection")).tag("")
                    ForEach(store.categories, id: \.0) { id, name in Text(name.text(settings.language)).tag(id) }
                }
                LabeledContent(settings.t("البطاقات", "Labels"), value: "\(chosen.count)")
                LabeledContent(settings.t("الصفحات (A4)", "Pages (A4)"), value: "\((chosen.count + 7) / 8)")
            } footer: {
                Text(settings.t("ثماني بطاقات في الصفحة، ٩٥ × ٦٦ مم. رمز QR يفتح صفحة القطعة بالواقع المعزز في أي هاتف دون تطبيق، ويفتح سجلها مباشرة في علقمي.",
                                "Eight labels a page, 95 × 66 mm. The QR opens the object's AR page on any phone, no app needed, and its record straight away in Alqami."))
            }
            Section {
                Button(making ? settings.t("يُجهَّز…", "Preparing…") : settings.t("أنشئ ملف PDF", "Make the PDF"), systemImage: "printer") {
                    make()
                }
                .disabled(making || chosen.isEmpty)
                if let file {
                    ShareLink(item: file) {
                        Label(settings.t("اطبع أو شارك", "Print or share"), systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .navigationTitle(settings.t("بطاقات QR للقطع", "QR labels for the objects"))
        .onChange(of: category) { _, _ in file = nil }
    }

    private func make() {
        making = true
        let items = chosen
        Task {
            file = LabelSheetPDF.make(items)
            making = false
        }
    }
}

enum LabelSheetPDF {
    /// The public AR site's page for an object (made by the `ar-site` workflow).
    static func page(for artifact: Artifact) -> URL? {
        let name = ModelNaming.usdzName(for: artifact.id).replacingOccurrences(of: ".usdz", with: "")
        return URL(string: "https://isaacrow.github.io/alqami-ios/ar/\(name)/")
    }

    static func make(_ artifacts: [Artifact]) -> URL? {
        let mm: CGFloat = 72 / 25.4
        let pageSize = CGSize(width: 210 * mm, height: 297 * mm)
        let label = CGSize(width: 95 * mm, height: 66 * mm)
        let margin = CGPoint(x: (pageSize.width - label.width * 2) / 2, y: (pageSize.height - label.height * 4) / 2)
        let url = FileManager.default.temporaryDirectory.appending(path: "alqami-labels.pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        let context = CIContext()
        do {
            try renderer.writePDF(to: url) { pdf in
                for (index, artifact) in artifacts.enumerated() {
                    if index % 8 == 0 { pdf.beginPage() }
                    let slot = index % 8
                    let origin = CGPoint(x: margin.x + CGFloat(slot % 2) * label.width, y: margin.y + CGFloat(slot / 2) * label.height)
                    draw(artifact, in: CGRect(origin: origin, size: label), context: context, mm: mm)
                }
            }
            return url
        } catch {
            return nil
        }
    }

    private static func draw(_ artifact: Artifact, in rect: CGRect, context: CIContext, mm: CGFloat) {
        // A thin cutting line.
        UIColor(white: 0.8, alpha: 1).setStroke()
        let border = UIBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 0.5
        border.stroke()

        let pad = 5 * mm
        let qrSide = rect.height - pad * 2
        if let page = page(for: artifact), let qr = qrImage(page.absoluteString, context: context) {
            qr.draw(in: CGRect(x: rect.minX + pad, y: rect.minY + pad, width: qrSide, height: qrSide))
        }
        let textX = rect.minX + pad * 2 + qrSide
        let textWidth = rect.maxX - pad - textX
        var y = rect.minY + pad

        func line(_ text: String, size: CGFloat, weight: UIFont.Weight, color: UIColor = .black, alignRight: Bool, maxLines: Int) {
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = alignRight ? .right : .left
            paragraph.baseWritingDirection = alignRight ? .rightToLeft : .leftToRight
            paragraph.lineBreakMode = .byTruncatingTail
            let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: weight),
                                                             .foregroundColor: color, .paragraphStyle: paragraph]
            let height = (UIFont.systemFont(ofSize: size, weight: weight).lineHeight) * CGFloat(maxLines)
            (text as NSString).draw(with: CGRect(x: textX, y: y, width: textWidth, height: height),
                                    options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: attributes, context: nil)
            y += height + 2
        }
        line(artifact.title.ar, size: 11, weight: .bold, alignRight: true, maxLines: 2)
        line(artifact.title.en, size: 8.5, weight: .semibold, alignRight: false, maxLines: 2)
        line(artifact.period.ar, size: 7.5, weight: .regular, color: .darkGray, alignRight: true, maxLines: 1)
        line(artifact.period.en, size: 7, weight: .regular, color: .darkGray, alignRight: false, maxLines: 1)
        y = rect.maxY - pad - 22
        line(artifact.itemCode, size: 7, weight: .medium, color: .darkGray, alignRight: false, maxLines: 1)
        line("امسح الرمز بكاميرا هاتفك لترى القطعة بالواقع المعزز · Scan with your phone camera to see it in AR",
             size: 5.5, weight: .regular, color: .gray, alignRight: true, maxLines: 2)
    }

    private static func qrImage(_ text: String, context: CIContext) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
