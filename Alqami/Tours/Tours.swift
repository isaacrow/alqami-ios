import AVFoundation
import FoundationModels
import MediaPlayer
import Translation
import Observation
import SwiftUI

/// One stop on a guided tour: an artifact or a monument.
enum TourStop: Identifiable, Hashable {
    case artifact(Artifact)
    case monument(Monument)

    var id: String {
        switch self {
        case .artifact(let artifact): LensKey.artifact(artifact.id)
        case .monument(let monument): LensKey.monument(monument.id)
        }
    }

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .artifact(let artifact): artifact.title.text(language)
        case .monument(let monument): monument.name(language)
        }
    }

    func subtitle(_ language: AppLanguage) -> String {
        switch self {
        case .artifact(let artifact): artifact.period.text(language)
        case .monument(let monument):
            language == .ar ? "الارتفاع \(Int(monument.realHeight)) م" : "\(Int(monument.realHeight)) m tall"
        }
    }

    /// The museum's own words, read when the on-device guide isn't available.
    func recordText(_ language: AppLanguage) -> String {
        switch self {
        case .artifact(let artifact): String(artifact.description.text(language).prefix(700))
        case .monument(let monument): monument.summary(language) ?? monument.name(language)
        }
    }
}

struct Tour: Identifiable, Hashable {
    let id: String
    let title: LocalizedText
    let blurb: LocalizedText
    let systemImage: String
    let stops: [TourStop]
}

/// The ready-made tours, built from the collection and the monuments.
enum TourCatalog {
    static func tours(artifacts: ArtifactStore, monuments: MonumentStore) -> [Tour] {
        func pick(_ prefixes: [String], limit: Int = 8) -> [TourStop] {
            prefixes.flatMap { prefix in artifacts.artifacts.filter { $0.id.hasPrefix(prefix) } }.prefix(limit).map { .artifact($0) }
        }
        var tours: [Tour] = []
        let arms = pick(["KFL-SWD", "KFL-ARM", "KFL-GUN"])
        if !arms.isEmpty {
            tours.append(Tour(id: "arms", title: LocalizedText(ar: "أسلحة متحف الكفيل", en: "Arms of Al-Kafeel"),
                              blurb: LocalizedText(ar: "سيوف وخناجر ودروع وبنادق من مقتنيات العتبة العباسية.", en: "Swords, daggers, armour and rifles from the shrine's collection."),
                              systemImage: "shield.lefthalf.filled", stops: arms))
        }
        let ane = pick(["ANE-"])
        if !ane.isEmpty {
            tours.append(Tour(id: "ane", title: LocalizedText(ar: "روائع الشرق الأدنى القديم", en: "Masterpieces of the Ancient Near East"),
                              blurb: LocalizedText(ar: "من بلاد الرافدين وإيران والأناضول، آلاف السنين قبل الميلاد.", en: "Mesopotamia, Iran and Anatolia, thousands of years BCE."),
                              systemImage: "building.columns", stops: ane))
        }
        let manuscripts = artifacts.artifacts.filter { $0.category == "manuscripts" || $0.id.hasPrefix("KFL-MSS") }.prefix(8).map { TourStop.artifact($0) }
        if !manuscripts.isEmpty {
            tours.append(Tour(id: "manuscripts", title: LocalizedText(ar: "المخطوطات والمصاحف", en: "Manuscripts and Qurans"),
                              blurb: LocalizedText(ar: "صفحات بالخط الكوفي والنسخ، ونهج البلاغة.", en: "Kufic and naskh pages, and Nahj al-Balagha."),
                              systemImage: "book.closed", stops: Array(manuscripts)))
        }
        let shrine = pick(["KFL-SHR", "KFL-FIN", "KFL-ZYR", "KFL-TXT", "KFL-CND"])
        if !shrine.isEmpty {
            tours.append(Tour(id: "shrine", title: LocalizedText(ar: "نفائس العتبة", en: "Treasures of the shrine"),
                              blurb: LocalizedText(ar: "أجزاء من الضريح، ورايات وسجاد وشمعدانات.", en: "Parts of the shrine, banners, carpets and candlesticks."),
                              systemImage: "sparkles", stops: shrine))
        }
        let heritage = monuments.monuments.filter(\.isWorldHeritage).map { TourStop.monument($0) }
        if !heritage.isEmpty {
            tours.append(Tour(id: "unesco", title: LocalizedText(ar: "تراث العراق العالمي", en: "Iraq's World Heritage"),
                              blurb: LocalizedText(ar: "مواقع اليونسكو: بابل وآشور والحضر وسامراء والأهوار.", en: "UNESCO sites: Babylon, Assur, Hatra, Samarra and the Marshes."),
                              systemImage: "star.circle", stops: heritage))
        }
        let tallest = monuments.monuments.sorted { ($0.height ?? 0) > ($1.height ?? 0) }.prefix(8).map { TourStop.monument($0) }
        if !tallest.isEmpty {
            tours.append(Tour(id: "tallest", title: LocalizedText(ar: "أعلى معالم العراق", en: "Iraq's tallest monuments"),
                              blurb: LocalizedText(ar: "قفْ أمامها بحجمها الحقيقي.", en: "Stand in front of them at their real size."),
                              systemImage: "arrow.up.to.line", stops: Array(tallest)))
        }
        return tours
    }
}

/// Writes each stop's spoken introduction with the on-device model, from the record only; falls back to the record.
@Observable
final class TourNarration {
    private(set) var texts: [String: String] = [:]
    @ObservationIgnored private var session: LanguageModelSession?
    @ObservationIgnored private let language: AppLanguage

    init(language: AppLanguage) {
        self.language = language
        if case .available = SystemLanguageModel.default.availability, SystemLanguageModel.default.supportsLocale(language.locale) {
            let rules = language == .ar
                ? "أنت مرشد متحف علقمي. اكتب بالعربية الفصحى تعريفاً منطوقاً من ثلاث جمل قصيرة للقطعة، من السجل المعطى فقط، دون اختراع تواريخ أو مقاسات."
                : "You are Alqami's museum guide. Write a spoken introduction of three short sentences, only from the record given; never invent dates or measurements."
            session = LanguageModelSession { rules }
        }
    }

    func text(for stop: TourStop) async -> String {
        if let cached = texts[stop.id] { return cached }
        var result = stop.recordText(language)
        if let session, !session.isResponding {
            let prompt = "\(stop.title(language)) — \(stop.subtitle(language))\n\(stop.recordText(language))"
            if let reply = try? await session.respond(to: prompt).content, !reply.isEmpty { result = reply }
        }
        texts[stop.id] = result
        return result
    }
}

struct ToursView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments

    var body: some View {
        List {
            Section {
                NavigationLink { VisitPlannerView() } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(settings.t("خطّط لزيارتي", "Plan my visit")).font(.headline)
                            Text(settings.t("جولة على قدر وقتك واهتماماتك", "A tour for your time and interests")).font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "wand.and.stars").foregroundStyle(Theme.gold)
                    }
                }
                MyTourRow()
            }
            ForEach(TourCatalog.tours(artifacts: artifacts, monuments: monuments)) { tour in
            NavigationLink {
                TourPlayerView(tour: tour)
            } label: {
                HStack(spacing: Theme.Spacing.m) {
                    Image(systemName: tour.systemImage)
                        .font(.title2)
                        .foregroundStyle(Theme.ink)
                        .frame(width: 52, height: 52)
                        .background(Theme.gold, in: .rect(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tour.title.text(settings.language)).font(.headline)
                        Text(tour.blurb.text(settings.language)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        Text(settings.t("\(tour.stops.count) محطات", "\(tour.stops.count) stops")).font(.caption2).foregroundStyle(Theme.gold)
                    }
                }
            }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("جولات", "Tours"))
    }
}

struct TourPlayerView: View {
    let tour: Tour
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @State private var index = 0
    /// Shown for a moment when the tour picks up where the visitor left it.
    @State private var resumedAt: Int?
    @State private var speakerOK = false
    @State private var askSpeaker = false
    @State private var narrator = Narrator()
    @State private var narration: TourNarration?
    @State private var spoken = ""
    @State private var playing = false
    @State private var arStop: TourStop?
    @State private var prayerPause = false
    @State private var translating = false
    @Environment(LocationService.self) private var location

    private var stop: TourStop { tour.stops[index] }

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            TabView(selection: $index) {
                ForEach(Array(tour.stops.enumerated()), id: \.offset) { offset, stop in
                    ModelViewer(paused: arStop != nil) { try await model(for: stop) }
                        .clipShape(.rect(cornerRadius: Theme.cornerRadius))
                        .padding(.horizontal, Theme.Spacing.l)
                        .tag(offset)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .frame(height: 340)

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(settings.t("المحطة \(index + 1) من \(tour.stops.count)", "Stop \(index + 1) of \(tour.stops.count)"))
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.gold)
                Text(stop.title(settings.language)).font(.title2.weight(.bold))
                Text(stop.subtitle(settings.language)).font(.subheadline).foregroundStyle(.secondary)
                ScrollView {
                    Text(spoken.isEmpty ? stop.recordText(settings.language) : spoken)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 160)
                if prayerPause {
                    Label(settings.t("وقت الصلاة: توقفت الجولة. اضغط تشغيل للمتابعة لاحقاً.", "Prayer time: the tour has paused. Press play to continue later."),
                          systemImage: "moon.stars")
                        .font(.footnote).foregroundStyle(Theme.gold)
                }
                HStack {
                    Button(settings.t("ترجمة", "Translate"), systemImage: "translate") { translating = true }
                    Spacer()
                    NarrationSpeedMenu()
                }
                .font(.footnote)
                    .translationPresentation(isPresented: $translating, text: spoken.isEmpty ? stop.recordText(settings.language) : spoken)
            }
            .padding(.horizontal, Theme.Spacing.l)

            HStack(spacing: Theme.Spacing.l) {
                GlassIconButton(systemImage: "backward.fill", label: settings.t("السابق", "Previous")) { move(-1) }
                    .disabled(index == 0)
                Button {
                    playing ? pause() : play()
                } label: {
                    Image(systemName: playing ? "pause.fill" : "play.fill").font(.title).frame(width: 64, height: 64)
                }
                .buttonStyle(.glassProminent).foregroundStyle(.black)
                .clipShape(.circle)
                .accessibilityLabel(playing ? settings.t("إيقاف مؤقت", "Pause") : settings.t("تشغيل الجولة", "Play the tour"))
                GlassIconButton(systemImage: "forward.fill", label: settings.t("التالي", "Next")) { move(1) }
                    .disabled(index == tour.stops.count - 1)
                GlassIconButton(systemImage: "arkit", label: settings.t("بحجمه الحقيقي", "Real size in AR")) { arStop = stop }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, Theme.Spacing.m)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(tour.title.text(settings.language))
        .confirmationDialog(settings.t("صِل سماعات لتبقى القاعة هادئة", "Connect headphones to keep the gallery quiet"),
                            isPresented: $askSpeaker, titleVisibility: .visible) {
            Button(settings.t("شغّل بصوت منخفض على السماعة", "Play quietly on the speaker")) {
                speakerOK = true
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
                play()
            }
            Button(settings.t("سأقرأ النص", "I'll read the transcript"), role: .cancel) {}
        } message: {
            Text(settings.t("النص المكتوب ظاهر تحت الصورة.", "The transcript is shown under the picture."))
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if narration == nil { narration = TourNarration(language: settings.language) }
            // Pick up where the visitor left this tour (saved per tour on the device).
            let saved = UserDefaults.standard.integer(forKey: "tour.progress.\(tour.id)")
            if index == 0, saved > 0, saved < tour.stops.count {
                index = saved
                resumedAt = saved
                Task {
                    try? await Task.sleep(for: .seconds(5))
                    resumedAt = nil
                }
            }
            registerLockScreen()
            narrator.onFinish = {
                guard playing else { return }
                if index < tour.stops.count - 1 { index += 1 } else { playing = false }
            }
        }
        .onChange(of: playing) { _, _ in updateNowPlaying() }
        .overlay(alignment: .top) {
            if let resumedAt {
                HStack {
                    Label(settings.t("تابعتَ من المحطة \(resumedAt + 1)", "Picked up at stop \(resumedAt + 1)"), systemImage: "arrow.uturn.forward")
                    Button(settings.t("من البداية", "Start over")) {
                        index = 0
                        self.resumedAt = nil
                    }
                    .buttonStyle(.glass)
                }
                .font(.footnote.weight(.semibold))
                .glassPanel()
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.smooth, value: resumedAt)
        .onChange(of: index) { _, newValue in
            if newValue >= tour.stops.count - 1 {
                UserDefaults.standard.removeObject(forKey: "tour.progress.\(tour.id)")
            } else {
                UserDefaults.standard.set(newValue, forKey: "tour.progress.\(tour.id)")
            }
            updateNowPlaying()
            spoken = ""
            narrator.stop()
            if playing { Task { await speakStop() } }
        }
        .onDisappear {
            narrator.stop()
            TourActivityController.end()
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            let center = MPRemoteCommandCenter.shared()
            [center.playCommand, center.pauseCommand, center.nextTrackCommand, center.previousTrackCommand].forEach { $0.removeTarget(nil) }
        }
        .fullScreenCover(item: $arStop) { stop in LifeSizeARView(item: placeable(stop)) }
    }

    /// The tour on the lock screen and in Control Center: the stop's title, play/pause, next and previous.
    private func registerLockScreen() {
        let center = MPRemoteCommandCenter.shared()
        [center.playCommand, center.pauseCommand, center.nextTrackCommand, center.previousTrackCommand].forEach { $0.removeTarget(nil) }
        center.playCommand.addTarget { _ in play(); return .success }
        center.pauseCommand.addTarget { _ in pause(); return .success }
        center.nextTrackCommand.addTarget { _ in move(1); return .success }
        center.previousTrackCommand.addTarget { _ in move(-1); return .success }
        updateNowPlaying()
    }

    private func updateNowPlaying() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: stop.title(settings.language),
            MPMediaItemPropertyArtist: tour.title.text(settings.language),
            MPMediaItemPropertyAlbumTitle: settings.t("علقمي", "Alqami"),
            MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
        ]
        TourActivityController.show(tour: tour.title.text(settings.language), total: tour.stops.count,
                                    stop: index + 1, title: stop.title(settings.language), playing: playing)
    }

    private func play() {
        // In a quiet gallery, ask before playing on the loudspeaker (once per tour).
        if !Narrator.hasPrivateAudio, !speakerOK {
            askSpeaker = true
            return
        }
        prayerPause = false
        playing = true
        Task { await speakStop() }
    }

    private func pause() {
        playing = false
        narrator.stop()
    }

    private func move(_ step: Int) {
        index = min(max(index + step, 0), tour.stops.count - 1)
    }

    private func speakStop() async {
        // The adhan comes first: the tour waits.
        if PrayerClock.isPrayerTime(at: location.location?.coordinate) {
            playing = false
            prayerPause = true
            return
        }
        let current = stop
        let text = await narration?.text(for: current) ?? current.recordText(settings.language)
        guard playing, current == stop else { return }
        spoken = text
        narrator.speak("\(current.title(settings.language)). \(text)", language: settings.language)
    }

    private func model(for stop: TourStop) async throws -> URL {
        switch stop {
        case .artifact(let artifact): try await artifacts.localModel(for: artifact)
        case .monument(let monument): try await monuments.localModel(monument)
        }
    }

    private func placeable(_ stop: TourStop) -> Placeable {
        switch stop {
        case .artifact(let artifact):
            Placeable(id: artifact.id, title: artifact.title.text(settings.language), subtitle: artifact.period.text(settings.language),
                      sizing: artifact.realSizeMeters.map { .largest($0) } ?? .fit(0.4), realHeight: artifact.realSizeMeters,
                      site: nil, note: nil, load: { [artifacts] in try await artifacts.localModel(for: artifact) })
        case .monument(let monument):
            Placeable(id: monument.id, title: monument.name(settings.language), subtitle: stop.subtitle(settings.language),
                      sizing: .height(monument.realHeight), realHeight: monument.realHeight, site: monument.coordinate,
                      note: nil, load: { [monuments] in try await monuments.localModel(monument) })
        }
    }
}

/// Narration speed, 0.75× to 2×: applies from the next sentence spoken, everywhere in the app.
struct NarrationSpeedMenu: View {
    @Environment(AppSettings.self) private var settings
    @AppStorage("narration.speed") private var speed = 1.0

    var body: some View {
        Menu {
            Picker(settings.t("سرعة الصوت", "Narration speed"), selection: $speed) {
                ForEach([0.75, 1, 1.25, 1.5, 2], id: \.self) { value in
                    Text(value.formatted(.number.precision(.fractionLength(0...2))) + "×").tag(value)
                }
            }
        } label: {
            Label(speed.formatted(.number.precision(.fractionLength(0...2))) + "×", systemImage: "gauge.with.dots.needle.33percent")
        }
        .accessibilityLabel(settings.t("سرعة الصوت", "Narration speed"))
    }
}
