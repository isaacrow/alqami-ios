import SwiftUI
import Translation

/// One object: its 3D model, the museum's record, and the ways to see it in AR or ask about it.
struct ArtifactDetailView: View {
    let artifact: Artifact
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var store
    @State private var showAR = false
    /// The 3D viewer is taken down first, and the AR screen opens only once it's gone: a RealityKit view still
    /// alive under the AR screen leaves its camera black.
    @State private var viewerOff = false
    @State private var openedAt = Date()
    @State private var comparing = false
    @State private var touching = false
    @State private var depthMode = false
    @State private var askGuide = false
    @State private var speech = Narrator()
    /// Apple Intelligence writes a short spoken introduction from the record; else the record is read.
    @State private var narration: TourNarration?
    @State private var preparing = false
    @State private var fullScreen3D = false
    @State private var translating = false
    @State private var photo = false
    @State private var reading = false

    private var isManuscript: Bool {
        artifact.category == "manuscripts" || !artifact.pagePins.isEmpty || artifact.id.contains("MSS") || artifact.id.contains("QUR")
    }
    @Environment(GeminiSettings.self) private var gemini
    @State private var pilgrimText: String?
    @State private var pilgrimBusy = false
    @State private var lookalikes: [Artifact] = []

    private func openAR() {
        viewerOff = true
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            showAR = true
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                ModelViewer(paused: viewerOff || showAR || fullScreen3D || comparing || depthMode) { try await store.localModel(for: artifact) }
                    .frame(height: 360)
                    .clipShape(.rect(cornerRadius: Theme.cornerRadius))
                    .overlay(alignment: .bottomLeading) {
                        ProvenanceBadge(provenance: .of(artifact), source: artifact.canonicalURL,
                                        method: artifact.id.hasPrefix("ANE-")
                                            ? settings.t("ذكاء اصطناعي (TripoSR) من صور المتحف، مع نقش بارز منحوت", "AI (TripoSR) from the museum's photographs, with sculpted relief")
                                            : artifact.isAIReconstruction ? settings.t("ذكاء اصطناعي من صورة المتحف للقطعة", "AI from the museum's photograph of the object") : nil)
                            .padding(10)
                    }
                    .overlay(alignment: .topTrailing) {
                        VStack(spacing: Theme.Spacing.s) {
                            GlassIconButton(systemImage: "arrow.up.left.and.arrow.down.right", label: settings.t("ملء الشاشة", "Full screen")) {
                                fullScreen3D = true
                            }
                            GlassIconButton(systemImage: "text.viewfinder", label: settings.t("الصورة والنص الحي", "Photo and Live Text")) {
                                photo = true
                            }
                        }
                        .padding(10)
                    }

                actions
                header
                factChips
                if isManuscript {
                    Button { reading = true } label: {
                        Label(settings.t("اقرأ المخطوطة عن قرب", "Read the manuscript up close"), systemImage: "book.pages")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                }

                EasyReadText(text: artifact.description.text(settings.language))
                // Apple's on-device translation (Arabic, English, Turkish, Hindi and more; not Persian or Urdu yet —
                // the guide answers those through Gemini).
                Button(settings.t("ترجمة إلى لغة أخرى", "Translate into another language"), systemImage: "translate") { translating = true }
                    .font(.footnote)
                    .translationPresentation(isPresented: $translating, text: artifact.description.text(settings.language))
                // Persian, Urdu and Kurdish (many pilgrims' languages) aren't in Apple's Translation: Gemini translates.
                if gemini.isConfigured {
                    Menu {
                        ForEach([("فارسی", "Persian"), ("اردو", "Urdu"), ("کوردی", "Kurdish (Sorani)")], id: \.1) { language in
                            Button(language.0) { translateForPilgrims(into: language.1) }
                        }
                    } label: {
                        Label(pilgrimBusy ? settings.t("يترجم…", "Translating…") : "فارسی · اردو · کوردی", systemImage: "globe.asia.australia")
                    }
                    .font(.footnote)
                    .disabled(pilgrimBusy)
                }
                if let pilgrimText {
                    Text(pilgrimText)
                        .font(.body)
                        .padding(Theme.Spacing.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card, in: .rect(cornerRadius: 14))
                        .environment(\.layoutDirection, .rightToLeft)
                        .textSelection(.enabled)
                }

                if !artifact.facts.isEmpty || artifact.dimensions != nil {
                    record
                }

                if let url = artifact.canonicalURL {
                    Link(destination: url) {
                        Label(settings.t("السجل الأصلي", "Original record"), systemImage: "link")
                    }
                    .font(.footnote)
                }

                if !lookalikes.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        Text(settings.t("قطع تشبهها", "Objects that look like this")).font(.headline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: Theme.Spacing.m) {
                                ForEach(lookalikes) { other in
                                    NavigationLink(value: other) { ArtifactCard(artifact: other).frame(width: 150) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                related
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(artifact.itemCode)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: artifact.canonicalURL ?? AppConfig.alqamiSite,
                          subject: Text(artifact.title.text(settings.language)),
                          message: Text("\(artifact.title.text(settings.language)) · \(artifact.period.text(settings.language))")) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(settings.t("مشاركة", "Share"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                ViewTogetherButton(key: LensKey.artifact(artifact.id), title: artifact.title.text(settings.language))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    settings.toggleFavorite(artifact.id)
                } label: {
                    Image(systemName: settings.isFavorite(artifact.id) ? "heart.fill" : "heart")
                }
                .accessibilityLabel(settings.t("المفضلة", "Favourite"))
            }
        }
        .onChange(of: showAR) { _, open in if !open { viewerOff = false } }
        .fullScreenCover(isPresented: $showAR) {
            LifeSizeARView(item: placeable)
        }
        .fullScreenCover(isPresented: $reading) { ManuscriptReaderView(artifact: artifact) }
        .fullScreenCover(isPresented: $comparing) { CompareView(artifact: artifact) }
        .fullScreenCover(isPresented: $touching) { TouchExploreView(artifact: artifact) }
        .fullScreenCover(isPresented: $depthMode) { DepthPhotoView(artifact: artifact) }
        .fullScreenCover(isPresented: $photo) {
            LiveTextPhotoView(url: artifact.pageImageURL, title: artifact.title.text(settings.language))
        }
        .task(id: artifact.id) {
            // By appearance, from Alqami 8's DINOv2 views.
            var keys: [String: String] = [:]
            for item in store.artifacts {
                keys[item.itemCode] = item.id
                keys["artifact:\(item.id)"] = item.id
            }
            let table = keys, id = artifact.id
            let ids = await Task.detached(priority: .utility) { SimilarObjects.similar(to: id, keyFor: table) }.value
            lookalikes = ids.compactMap { store.artifact(id: $0) }
        }
        .fullScreenCover(isPresented: $fullScreen3D) {
            FullScreenModel(title: artifact.title.text(settings.language)) { try await store.localModel(for: artifact) }
        }
        .sheet(isPresented: $askGuide) {
            NavigationStack { GuideChatView(persona: .alqami, topic: .artifact(artifact)) }
        }
        .onDisappear { speech.stop() }
        .onAppear {
            settings.markVisited(artifact.id)
            openedAt = Date()
        }
        .onDisappear {
            // Not while an AR or reader screen covers this page: that's still time spent with the object.
            guard !showAR, !reading, !fullScreen3D, !photo, !comparing, !touching, !depthMode else { return }
            DwellLog.record(artifact.id, seconds: Date().timeIntervalSince(openedAt))
        }
    }

    /// Period, material, size and number at a glance.
    private var factChips: some View {
        let chips: [(String, String)] = [
            ("calendar", artifact.period.text(settings.language)),
            ("square.stack.3d.up", artifact.material?.text(settings.language) ?? ""),
            ("ruler", artifact.realSizeMeters.map { settings.t("\(Int(($0 * 100).rounded())) سم", "\(Int(($0 * 100).rounded())) cm") } ?? ""),
            ("number", artifact.itemCode),
            ("viewfinder", store.lensReady.contains(artifact.id) ? settings.t("تتعرف عليها العدسة", "Lens ✓") : ""),
        ].filter { !$0.1.isEmpty }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.s) {
                ForEach(chips, id: \.1) { chip in
                    Label(chip.1, systemImage: chip.0)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Theme.gold.opacity(0.14), in: .capsule)
                        .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.35)))
                }
            }
        }
    }

    /// More from the same part of the collection.
    @ViewBuilder
    private var related: some View {
        let more = store.artifacts.filter { $0.id != artifact.id && $0.categoryLabel == artifact.categoryLabel }.prefix(12)
        let others = more.isEmpty ? store.artifacts.filter { $0.id != artifact.id && $0.category == artifact.category }.prefix(12) : more
        if !others.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text(settings.t("من المجموعة نفسها", "From the same collection")).font(.headline)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: Theme.Spacing.m) {
                        ForEach(Array(others)) { other in
                            NavigationLink(value: other) {
                                ArtifactCard(artifact: other).frame(width: 150)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.top, Theme.Spacing.m)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(artifact.categoryLabel.text(settings.language))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.gold)
            Text(artifact.title.text(settings.language))
                .font(.title.weight(.bold))
            if let subtitle = artifact.subtitle {
                Text(subtitle.text(settings.language)).font(.subheadline).foregroundStyle(.secondary)
            }
            Text("\(artifact.period.text(settings.language)) · \(artifact.institution.text(settings.language))")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var actions: some View {
        VStack(spacing: Theme.Spacing.s) {
            Button { openAR() } label: {
                Label(settings.t("شاهده بحجمه الحقيقي", "See it at real size in AR"), systemImage: "arkit")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent).foregroundStyle(.black)
            .controlSize(.large)
            HStack(spacing: Theme.Spacing.s) {
                Button { askGuide = true } label: {
                    Label(settings.t("اسأل المرشد", "Ask the guide"), systemImage: "sparkles").frame(maxWidth: .infinity)
                }
                Button {
                    if speech.isSpeaking {
                        speech.stop()
                    } else {
                        listen()
                    }
                } label: {
                    Label(preparing ? settings.t("يحضّر…", "Preparing…") : speech.isSpeaking ? settings.t("إيقاف", "Stop") : settings.t("استمع", "Listen"),
                          systemImage: speech.isSpeaking ? "stop.fill" : "speaker.wave.2").frame(maxWidth: .infinity)
                }
                .disabled(preparing)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
            if artifact.imageURL != nil {
                HStack(spacing: Theme.Spacing.s) {
                    Button { comparing = true } label: {
                        Label(settings.t("قارن", "Compare"), systemImage: "rectangle.split.2x1").frame(maxWidth: .infinity)
                    }
                    .accessibilityLabel(settings.t("قارن الصورة بالنموذج", "Compare photo and model"))
                    Button { touching = true } label: {
                        Label(settings.t("المس لتحسّ", "Touch to feel"), systemImage: "hand.point.up.braille").frame(maxWidth: .infinity)
                    }
                    Button { depthMode = true } label: {
                        Label(settings.t("عمق ثلاثي", "3D depth"), systemImage: "square.3.layers.3d").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.glass)
                .controlSize(.large)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func translateForPilgrims(into language: String) {
        pilgrimBusy = true
        let translator = GeminiText(instruction: "You translate museum labels faithfully. Translate the text into \(language). Keep names, dates and numbers exact. Reply with the translation only.",
                                    keeper: gemini.keeperURL, key: Keychain.read("gemini.key"))
        let text = artifact.title.text(.ar) + "\n" + artifact.description.text(.ar)
        Task {
            pilgrimText = await translator.ask(text) ?? settings.t("تعذّرت الترجمة الآن.", "The translation didn't work right now.")
            pilgrimBusy = false
        }
    }

    private func listen() {
        if narration == nil { narration = TourNarration(language: settings.language) }
        preparing = true
        Task {
            let text = await narration?.text(for: .artifact(artifact)) ?? artifact.description.text(settings.language)
            preparing = false
            speech.speak("\(artifact.title.text(settings.language)). \(text)", language: settings.language)
        }
    }

    private var record: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(settings.t("بطاقة المتحف", "Museum record")).font(.headline)
            if let dimensions = artifact.dimensions {
                row(settings.t("الأبعاد", "Dimensions"), dimensions)
            }
            if let material = artifact.material {
                row(settings.t("المادة", "Material"), material.text(settings.language))
            }
            ForEach(Array(artifact.facts.enumerated()), id: \.offset) { _, fact in
                row(fact.label.text(settings.language), fact.value)
            }
        }
        .padding(Theme.Spacing.l)
        .background(Theme.card, in: .rect(cornerRadius: Theme.cornerRadius))
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.footnote).foregroundStyle(.secondary).frame(width: 110, alignment: .leading)
            Text(value).font(.footnote)
        }
    }

    private var placeable: Placeable {
        let sizing: RealityToolkit.Sizing = artifact.realSizeMeters.map { .largest($0) } ?? .fit(0.4)
        let size = artifact.realSizeMeters.map { settings.t("الحجم الحقيقي \(Int(($0 * 100).rounded())) سم", "Real size \(Int(($0 * 100).rounded())) cm") }
        var item = Placeable(
            id: artifact.id,
            title: artifact.title.text(settings.language),
            subtitle: size ?? settings.t("الحجم الحقيقي غير مسجّل، يُعرض بحجم تقريبي", "Real size not recorded: shown at an approximate size"),
            sizing: sizing,
            realHeight: artifact.realSizeMeters,
            site: nil,
            note: artifact.isAIReconstruction ? settings.t("الجوانب المخفية تقدير بالذكاء الاصطناعي", "Hidden sides are an AI estimate") : nil,
            load: { [store, artifact] in try await store.localModel(for: artifact) }
        )
        item.narration = "\(artifact.title.text(settings.language)). \(artifact.description.text(settings.language))"
        return item
    }
}

/// An object's text, or with Easy read on, its first two sentences in larger type and the rest on request.
struct EasyReadText: View {
    let text: String
    @Environment(AppSettings.self) private var settings
    @AppStorage("a11y.easyRead") private var easyRead = false
    @State private var more = false

    private var short: String {
        var sentences: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { sentence, _, _, stop in
            if let sentence { sentences.append(sentence.trimmingCharacters(in: .whitespacesAndNewlines)) }
            if sentences.count == 2 { stop = true }
        }
        return sentences.joined(separator: " ")
    }

    var body: some View {
        if easyRead, !more, short.count < text.count {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text(short).font(.title3).lineSpacing(6)
                Button(settings.t("اقرأ المزيد", "Read more"), systemImage: "text.append") { more = true }
                    .buttonStyle(.glass)
            }
        } else {
            Text(text)
                .font(easyRead ? .title3 : .body)
                .lineSpacing(easyRead ? 6 : 4)
        }
    }
}
