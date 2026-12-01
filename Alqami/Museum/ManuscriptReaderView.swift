import SwiftUI
import UIKit

/// A manuscript page to read up close: the page photo zoomed and moved with the fingers, Alqami 8's pins on the
/// parts of the page (tap one to read about it), and the museum's record beside it. Restoration notes appear when the
/// record has them; nothing is written for the page that the museum didn't write.
struct ManuscriptReaderView: View {
    let artifact: Artifact
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var image: UIImage?
    @State private var zoom: CGFloat = 1
    @State private var zoomStart: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var offsetStart: CGSize = .zero
    @State private var pin: PagePin?
    @State private var showRecord = false

    var body: some View {
        ZStack {
            Color(red: 0.06, green: 0.05, blue: 0.04).ignoresSafeArea()
            if let image {
                page(image)
            } else {
                ProgressView().tint(Theme.gold)
            }
        }
        .overlay(alignment: .top) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(artifact.title.text(settings.language)).font(.headline).lineLimit(2)
                    Text(artifact.period.text(settings.language)).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
            }
            .padding(.horizontal, Theme.Spacing.l)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Theme.Spacing.s) {
                if let pin {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(pin.title.text(settings.language)).font(.headline).foregroundStyle(Theme.gold)
                        if let text = pin.text { Text(text.text(settings.language)).font(.callout) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassPanel()
                    .onTapGesture { self.pin = nil }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                HStack(spacing: Theme.Spacing.m) {
                    Text(artifact.pagePins.isEmpty
                         ? settings.t("قرّب بإصبعين لتقرأ. اضغط مرتين للتكبير.", "Pinch to read up close. Double-tap to zoom.")
                         : settings.t("اضغط على النقاط الذهبية لتعرف ما فيها.", "Tap the gold dots to learn about each part."))
                        .font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    GlassIconButton(systemImage: "doc.text", label: settings.t("بطاقة المتحف", "Museum record")) { showRecord = true }
                }
                .glassPanel()
            }
            .padding(Theme.Spacing.l)
            .animation(.smooth, value: pin)
        }
        .sheet(isPresented: $showRecord) { NavigationStack { record } .presentationDetents([.medium, .large]) }
        .task {
            guard let url = artifact.pageImageURL, let (data, _) = try? await URLSession.shared.data(from: url) else { return }
            image = UIImage(data: data)
        }
        .statusBarHidden()
    }

    private func page(_ image: UIImage) -> some View {
        GeometryReader { geometry in
            let fitted = fittedSize(image.size, in: geometry.size)
            ZStack(alignment: .topLeading) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: fitted.width, height: fitted.height)
                ForEach(Array(artifact.pagePins.enumerated()), id: \.offset) { _, item in
                    Button {
                        pin = item
                        UISelectionFeedbackGenerator().selectionChanged()
                    } label: {
                        Circle()
                            .fill(Theme.gold)
                            .frame(width: 22 / zoom, height: 22 / zoom)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2 / zoom))
                            .shadow(radius: 3)
                    }
                    .buttonStyle(.plain)
                    .position(x: item.x * fitted.width, y: item.y * fitted.height)
                    .accessibilityLabel(item.title.text(settings.language))
                }
            }
            .frame(width: fitted.width, height: fitted.height)
            .environment(\.layoutDirection, .leftToRight) // the page is a photo: pins stay where they are drawn
            .scaleEffect(zoom)
            .offset(offset)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
            .gesture(
                MagnifyGesture()
                    .onChanged { value in zoom = min(max(zoomStart * value.magnification, 1), 6) }
                    .onEnded { _ in zoomStart = zoom; if zoom <= 1.01 { withAnimation { offset = .zero; offsetStart = .zero } } }
                    .simultaneously(with: DragGesture()
                        .onChanged { value in
                            guard zoom > 1 else { return }
                            offset = CGSize(width: offsetStart.width + value.translation.width, height: offsetStart.height + value.translation.height)
                        }
                        .onEnded { _ in offsetStart = offset })
            )
            .onTapGesture(count: 2) {
                withAnimation(.smooth) {
                    if zoom > 1.5 { zoom = 1; offset = .zero } else { zoom = 3 }
                    zoomStart = zoom
                    offsetStart = offset
                }
            }
        }
        .ignoresSafeArea()
    }

    private func fittedSize(_ size: CGSize, in box: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else { return box }
        let scale = min(box.width / size.width, box.height / size.height)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    private var record: some View {
        List {
            Section { Text(artifact.description.text(settings.language)) }
            Section(settings.t("بطاقة المتحف", "Museum record")) {
                if let dimensions = artifact.dimensions { LabeledContent(settings.t("الأبعاد", "Dimensions"), value: dimensions) }
                if let material = artifact.material { LabeledContent(settings.t("المادة", "Material"), value: material.text(settings.language)) }
                ForEach(Array(artifact.facts.enumerated()), id: \.offset) { _, fact in
                    LabeledContent(fact.label.text(settings.language), value: fact.value)
                }
            }
            let restoration = artifact.facts.filter { fact in
                ["ترميم", "الحالة", "restor", "condition"].contains { fact.label.ar.contains($0) || fact.label.en.lowercased().contains($0) }
            }
            if !restoration.isEmpty {
                Section(settings.t("الحالة والترميم", "Condition and restoration")) {
                    ForEach(Array(restoration.enumerated()), id: \.offset) { _, fact in Text(fact.value) }
                }
            }
        }
        .navigationTitle(artifact.itemCode)
        .navigationBarTitleDisplayMode(.inline)
    }
}
