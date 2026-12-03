import RealityKit
import SwiftUI
import UIKit

/// The Lens room: recognise what's in front of you, or see the world through Reality mode.
struct LensHubView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ScanLibrary.self) private var scans
    @State private var showLens = false
    @State private var showReality = false
    @State private var showMemories = false
    @State private var showShared = false
    @State private var showMuseum = false
    @State private var showInscription = false
    @State private var showCompose = false
    @State private var showSky = false
    @State private var showWorld = false
    @State private var showDepth = false
    @State private var showPhysics = false
    @State private var showMorph = false
    @State private var showMeasure = false
    @State private var showNotes = false
    @State private var showSeeing = false
    @State private var showMap = false
    @State private var showGeo = false
    @State private var showPortal = false
    @State private var showCompanion = false
    @State private var showTryOn = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.l) {
                    room(title: settings.t("المرشد يرى ما تراه", "The guide sees what you see"),
                         text: settings.t("تحدّث مع المرشد وهو يرى عبر كاميرتك: وجّهها إلى قطعة أو نقش واسأل بصوتك «ما هذا؟» فيجيبك عمّا تراه فعلاً.",
                                          "Talk with the guide while it sees through your camera: point at an object or an inscription and ask aloud “what is this?”, and it answers about what is really in view."),
                         systemImage: "eye.circle", prominent: true) { showSeeing = true }

                    room(title: settings.t("الخريطة على الطاولة", "The map on the table"),
                         text: settings.t("خريطة حقيقية على طاولتك أو أرضك: العراق من صور الأقمار الصناعية بمعالمه مجسّمةً في أماكنها، أو مخطط المتحف بقطعه في قاعاتها. وجّه الهاتف إلى أي نموذج أو اقترب منه فيظهر سجله فوقه.",
                                          "A real map on your table or floor: Iraq from satellite imagery with its monuments as models where they really stand, or the museum's plan with its pieces in their galleries. Point at any model, or lean in close, and its record rises over it."),
                         systemImage: "map", prominent: true) { showMap = true }

                    room(title: settings.t("العراق من حولك", "Iraq around you"),
                         text: settings.t("كل معلم في مكانه الحقيقي حولك: القريب يقف بحجمه الحقيقي في موضعه، والبعيد منارة في اتجاهه الصحيح مع المسافة. يستخدم تتبّع Apple الجغرافي (ARKit) حيث يتوفر، وإلا فالـGPS والبوصلة.",
                                          "Every monument where it really is around you: near ones stand at real size on their spot, far ones are beacons in their true direction with the distance. Uses Apple's geo tracking (ARKit) where it's available, else GPS and the compass."),
                         systemImage: "location.viewfinder", prominent: false) { showGeo = true }

                    room(title: settings.t("باب إلى الماضي", "A door into the past"),
                         text: settings.t("باب يقف في غرفتك، وخلفه عالم كامل: صحراء عند الغروب وفيها معلم قديم بحجمه الحقيقي. تسمع ريحها تأتي من الباب، ويهتز الهاتف كلما اقتربت.",
                                          "A doorway stands in your room, and behind it a whole other world: a desert at dusk with an ancient monument at real size. Its wind comes to you from the door, and the phone hums as you near it."),
                         systemImage: "door.left.hand.open", prominent: true) { showPortal = true }

                    room(title: settings.t("جد رفيقك", "Find your companion"),
                         text: settings.t("افتحها على هاتفين: تقيس شريحة النطاق الفائق المسافة والاتجاه بينكما بالسنتيمتر، وتطفو علامة فوق رفيقك في الكاميرا.",
                                          "Open it on two phones: the Ultra Wideband chip measures the distance and direction between you to the centimetre, and a marker floats over your companion in the camera."),
                         systemImage: "person.line.dotted.person", prominent: false) { showCompanion = true }

                    room(title: settings.t("جرّبها عليك", "Try it on"),
                         text: settings.t("الكاميرا الأمامية تجد وجهك، وتستقر قطعة من المجموعة على رأسك أو عند ذقنك أو بجانبك وأنت تلتفت. التقط صورة.",
                                          "The front camera finds your face, and a piece of the collection rests on your head, at your chin or beside you as you turn. Take a photo."),
                         systemImage: "face.smiling", prominent: false) { showTryOn = true }

                    room(title: settings.t("عالم علقمي", "Alqami World"),
                         text: settings.t("نوافذ علقمي تطفو حولك في غرفتك كما في Vision Pro: احملها بنظرك، قرّبها وأبعدها، رتّبها قوساً أو مسرحاً، اغمر نفسك في سماء، وارسم بالضوء في الهواء.",
                                          "Alqami's windows float around you in your room, as on Vision Pro: carry them with your gaze, push and pull them, arrange them as an arc or a theater, blend in a sky, and draw with light in the air."),
                         systemImage: "visionpro", prominent: true) { showWorld = true }

                    room(title: settings.t("العمق الحي ثلاثي الأبعاد", "Live 3D depth"),
                         text: settings.t("يرى الهاتف عمق العالم أمامك مباشرة: القريب ذهبي والبعيد أزرق. التقط فيتجمّد المشهد مجسماً حقيقياً تتجوّل حوله.",
                                          "See the real world's depth live: near things gold, far ones blue. Capture, and the scene freezes into a real 3D model you can walk around."),
                         systemImage: "square.3.layers.3d", prominent: false) { showDepth = true }

                    room(title: settings.t("امسك، ارمِ، اكسر", "Hold, throw, break"),
                         text: settings.t("قطع من المجموعة بجاذبية حقيقية في غرفتك: امسكها بإصبعك أو يدك، ارمِها، واكسرها إن رميتها بقوة. نسخ افتراضية فقط.",
                                          "Pieces of the collection with real gravity in your room: hold them with a finger or your hand, throw them, and break them if you throw hard. Virtual copies only."),
                         systemImage: "hand.raised.fingers.spread", prominent: false) { showPhysics = true }

                    room(title: settings.t("تحوّل الجسيمات", "Particle morph"),
                         text: settings.t("قطع المجموعة من آلاف النقاط المضيئة في غرفتك، تتحوّل من شكل قطعة إلى أخرى. المسها أو مرّر يدك فتتبعثر ثم تعود.",
                                          "Pieces of the collection made of thousands of glowing points in your room, flowing from one shape into the next. Touch them or sweep your hand: they scatter and come back."),
                         systemImage: "circle.dotted.and.circle", prominent: false) { showMorph = true }

                    room(title: settings.t("قِس", "Measure"),
                         text: settings.t("قِس أي شيء حقيقي بالسنتيمتر: خزانة، مخطوطة، جرة خلف الزجاج. اضغط على طرف ثم على الآخر.",
                                          "Measure anything real in centimetres: a case, a manuscript, a jar behind glass. Tap one end, then the other."),
                         systemImage: "ruler", prominent: false) { showMeasure = true }

                    room(title: settings.t("ملاحظات في المكان", "Notes in the room"),
                         text: settings.t("ثبّت ملاحظة في مكانها: تُحفظ مع خريطة المكان، وتعود في الموضع نفسه حين تفتحها هنا مرة أخرى.",
                                          "Pin a note to a spot: it's saved with a map of the room, and comes back in the same place when you open it here again."),
                         systemImage: "note.text", prominent: false) { showNotes = true }

                    room(title: settings.t("عدسة المتحف", "Museum Lens"),
                         text: settings.t("وجّه الكاميرا نحو قطعة أو مخطوطة أو معلم أو ملصق QR: يعرض علقمي بطاقتها الكاملة عليها، ونموذجها ثلاثي الأبعاد فوق رمز QR.",
                                          "Point at an object, a manuscript page, a monument or a QR label: Alqami shows its full record on it, and its 3D model on the QR code."),
                         systemImage: "viewfinder.circle", prominent: true) { showLens = true }

                    room(title: settings.t("وضع الواقع", "Reality mode"),
                         text: settings.t("يعيد رسم ما تراه الكاميرا بنموذج ذكاء اصطناعي على الجهاز، مستوحى من «Reality View» في سيارات تسلا: الأطلال كما كانت.",
                                          "An on-device AI model redraws what the camera sees, inspired by Tesla's Reality View: ruins as they once were."),
                         systemImage: "wand.and.rays", prominent: false) { showReality = true }

                    room(title: settings.t("ذكريات: ادخل إلى صورة", "Memories: step into a photo"),
                         text: settings.t("تخرج الصورة من هاتفك مشهداً ثلاثي الأبعاد عميقاً. امشِ إليه فيكبر حولك بحجمه الحقيقي.",
                                          "A photo pours out of your phone as a deep 3D scene. Walk into it and it grows to life size around you."),
                         systemImage: "door.left.hand.open", prominent: false) { showMemories = true }

                    room(title: settings.t("المتحف الافتراضي", "Virtual museum"),
                         text: settings.t("قاعة كاملة من المقتنيات تُنصب في غرفتك بحجمها الحقيقي. تجوّل بينها، وأشر بيدك إلى أي قطعة واقرص لترفعها وتديرها وتسمع قصتها.",
                                          "A whole gallery of the collection set out in your room at real size. Walk among the pieces; point at any one with your hand and pinch to lift it, turn it and hear its story."),
                         systemImage: "building.columns.circle", prominent: true) { showMuseum = true }

                    room(title: settings.t("اقرأ النقش", "Read an inscription"),
                         text: settings.t("صوّر نقشاً أو سطراً من مخطوطة أو كتابة عملة: يقرؤها علقمي ويترجمها، ويقول ما لا يتضح.",
                                          "Photograph an inscription, a manuscript line or a coin's writing: Alqami reads and translates it, and says what isn't clear."),
                         systemImage: "character.book.closed", prominent: false) { showInscription = true }

                    room(title: settings.t("ركّب مشهدك", "Compose your scene"),
                         text: settings.t("اختر قطعاً من المجموعة ورتّبها في غرفتك كما تحب، ثم التقط صورة لمشهدك.",
                                          "Choose pieces from the collection, arrange them in your room your way, then take a photo of your scene."),
                         systemImage: "square.3.layers.3d", prominent: false) { showCompose = true }

                    room(title: settings.t("السماء البابلية", "The Babylonian sky"),
                         text: settings.t("ارفع هاتفك نحو السماء، ليلاً أو نهاراً: نجوم الآن في أماكنها الحقيقية، بأسماء أبراجها البابلية كثور السماء والأسد والعقرب.",
                                          "Hold your phone up to the sky, day or night: tonight's stars where they really are, named as Babylon named them: the Bull of Heaven, the Lion, the Scorpion."),
                         systemImage: "moon.stars", prominent: false) { showSky = true }

                    room(title: settings.t("واقع معزز مشترك", "Shared AR"),
                         text: settings.t("مع من حولك: ضعوا قطعة أو معلماً، ويراه الجميع في المكان نفسه من هواتفهم، بلا إنترنت.",
                                          "With the people around you: place an object or a monument and everyone sees it in the same spot on their own phone, no internet needed."),
                         systemImage: "person.2.wave.2", prominent: false) { showShared = true }

                    if !scans.taughtObjects.isEmpty {
                        Label(settings.t("العدسة تعرف \(scans.taughtObjects.count) قطعة علّمتها لها في الاستوديو",
                                         "The Lens knows \(scans.taughtObjects.count) objects you taught it in the Studio"),
                              systemImage: "checkmark.seal")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(Theme.Spacing.l)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(settings.t("العدسة", "Lens"))
            .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
            .fullScreenCover(isPresented: $showLens) { MuseumLensView() }
            .fullScreenCover(isPresented: $showReality) { RealityModeView(focus: nil) }
            .navigationDestination(isPresented: $showMemories) { MemoriesView() }
            .fullScreenCover(isPresented: $showShared) { SharedARView() }
            .fullScreenCover(isPresented: $showMuseum) { VirtualMuseumView() }
            .sheet(isPresented: $showInscription) { InscriptionView() }
            .fullScreenCover(isPresented: $showCompose) { ComposeSceneView() }
            .fullScreenCover(isPresented: $showSky) { BabylonianSkyView() }
            .fullScreenCover(isPresented: $showWorld) { WorldModeView() }
            .fullScreenCover(isPresented: $showDepth) { LiveDepthView() }
            .fullScreenCover(isPresented: $showPhysics) { PhysicsPlayView() }
            .fullScreenCover(isPresented: $showMorph) { ParticleMorphView() }
            .fullScreenCover(isPresented: $showMeasure) { MeasureView() }
            .fullScreenCover(isPresented: $showNotes) { RoomNotesView() }
            .fullScreenCover(isPresented: $showSeeing) { SeeingGuideView() }
            .fullScreenCover(isPresented: $showMap) { MapTableView() }
            .fullScreenCover(isPresented: $showGeo) { GeoARView() }
            .fullScreenCover(isPresented: $showPortal) { PortalView() }
            .fullScreenCover(isPresented: $showCompanion) { CompanionView() }
            .fullScreenCover(isPresented: $showTryOn) { FaceTryOnView() }
        }
    }

    private func room(title: String, text: String, systemImage: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Spacing.l) {
                Image(systemName: systemImage)
                    .font(.system(size: 34))
                    .foregroundStyle(prominent ? Theme.ink : Theme.gold)
                    .frame(width: 64, height: 64)
                    .background(prominent ? AnyShapeStyle(Theme.gold) : AnyShapeStyle(.white.opacity(0.08)), in: .rect(cornerRadius: 18))
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(title).font(.title3.weight(.semibold))
                    Text(text).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(Theme.Spacing.l)
            .background(Theme.card, in: .rect(cornerRadius: Theme.cornerRadius))
        }
        .buttonStyle(.plain)
    }
}

struct MuseumLensView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments
    @State private var model: MuseumLensModel?
    /// Seconds looking with nothing recognised; after a while the number keypad is offered.
    @State private var searching = 0
    @State private var numberPad = false

    var body: some View {
        ZStack {
            if let model {
                LensContainer(model: model)
                    .arSurface()
                    .onTapGesture(coordinateSpace: .local) { point in model.tap(at: point) }
                Reticle()
            }
        }
        .overlay(alignment: .top) { header }
        .overlay(alignment: .bottom) { footer }
        .overlay { if model?.cameraStuck == true { CameraStuckBanner { model?.retryCamera() } } }
        .onAppear {
            if model == nil {
                model = MuseumLensModel(artifacts: artifacts, monuments: monuments, language: settings.language)
            }
        }
        .onDisappear { model?.stop() }
        // Objects the Lens finds count for the family quests.
        .onChange(of: model?.shown ?? []) { _, shown in
            for key in shown { if let parsed = LensKey.parse(key), parsed.kind == "artifact" { settings.collect(parsed.id) } }
        }
        .sheet(isPresented: Binding(get: { model?.opened != nil }, set: { if !$0 { model?.opened = nil } })) {
            if let key = model?.opened { LensResultSheet(key: key) }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if model?.guess == nil, model?.status == .looking { searching += 1 } else { searching = 0 }
                if searching == 8 { DwellLog.count("lens.miss") } // for staff: which visits the Lens failed
            }
        }
        .sheet(isPresented: $numberPad) {
            NavigationStack { NumberLookupView { artifact in model?.opened = LensKey.artifact(artifact.id) } }
        }
        .statusBarHidden()
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(settings.t("عدسة المتحف", "Museum Lens")).font(.headline)
                    // Honest about what it is: recognition can be wrong (as Louvre Abu Dhabi labels its Art Scan).
                    Text(settings.t("تجريبي", "Beta"))
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Theme.gold.opacity(0.25), in: .capsule)
                }
                Text(statusText).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel()
            GlassIconButton(systemImage: "xmark", label: settings.t("إغلاق", "Close")) { dismiss() }
        }
        .padding(.horizontal, Theme.Spacing.l)
    }

    @ViewBuilder
    private var footer: some View {
        if let model {
            VStack(spacing: Theme.Spacing.s) {
                if let guess = model.guess {
                    let info = model.describe(guess.key)
                    Button {
                        model.opened = guess.key
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(settings.t("يبدو أنه", "Looks like")).font(.caption).foregroundStyle(.secondary)
                                Text(info.0).font(.headline)
                                if let detail = info.1 { Text(detail).font(.caption).lineLimit(1) }
                            }
                            Spacer()
                            Gauge(value: guess.confidence) { EmptyView() }
                                .gaugeStyle(.accessoryCircularCapacity)
                                .tint(Theme.gold)
                                .scaleEffect(0.7)
                                .accessibilityLabel(settings.t("الثقة", "Confidence"))
                        }
                        .glassPanel()
                    }
                    .buttonStyle(.plain)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    // "Is this it?": the visitor confirms before trusting it (wrong-object scans are a top complaint).
                    HStack(spacing: Theme.Spacing.s) {
                        Text(settings.t("هل هذه هي؟", "Is this it?")).font(.footnote.weight(.semibold))
                        Spacer()
                        Button(settings.t("نعم، افتحها", "Yes, open it")) {
                            DwellLog.count("lens.right")
                            model.opened = guess.key
                        }
                        .buttonStyle(.glassProminent).foregroundStyle(.black)
                        Button(settings.t("لا", "No")) { model.reject(guess.key) }
                            .buttonStyle(.glass)
                    }
                    .glassPanel()
                }
                if searching >= 8, model.shown.isEmpty {
                    Button {
                        numberPad = true
                    } label: {
                        Label(settings.t("لا تتعرف العدسة عليها؟ اكتب رقم البطاقة أو امسح رمز QR", "Not recognised? Type the label's number, or scan its QR code"),
                              systemImage: "number.square")
                            .font(.footnote)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassPanel()
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
                HStack {
                    Text(settings.t("اضغط على بطاقة لفتحها. القطع التي عليها ⌖ في المتحف تتعرف عليها العدسة.", "Tap a card to open it. Objects marked ⌖ in the Museum tab are the ones the Lens knows."))
                        .font(.footnote)
                    Spacer()
                    if !model.shown.isEmpty {
                        Button(settings.t("مسح", "Clear"), systemImage: "arrow.counterclockwise") { model.reset() }
                            .buttonStyle(.glass)
                    }
                }
                .glassPanel()
            }
            .padding(Theme.Spacing.l)
            .animation(.smooth, value: model.guess)
        }
    }

    private var statusText: String {
        switch model?.status ?? .starting {
        case .starting: settings.t("تشغيل الكاميرا…", "Starting the camera…")
        case .indexing(let done, let total):
            settings.t("تجهيز التعرّف على المجموعة \(done)/\(total) (مرة واحدة فقط)", "Learning the collection \(done)/\(total) (first time only)")
        case .looking: settings.t("وجّه الكاميرا نحو قطعة أو صفحة أو معلم أو رمز QR", "Point at an object, a page, a monument or a QR label")
        case .unsupported: settings.t("هذا الجهاز لا يدعم الواقع المعزز.", "This device doesn't support AR.")
        case .cameraDenied: settings.t("اسمح لعلقمي باستخدام الكاميرا من الإعدادات.", "Allow Alqami to use the camera in Settings.")
        }
    }
}

/// A soft square in the middle of the picture: where recognition looks.
private struct Reticle: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 28)
            .strokeBorder(Theme.gold.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [14, 10]))
            .frame(width: 230, height: 230)
            .allowsHitTesting(false)
    }
}

/// The record behind a Lens result.
struct LensResultSheet: View {
    let key: String
    @Environment(ArtifactStore.self) private var artifacts
    @Environment(MonumentStore.self) private var monuments

    var body: some View {
        NavigationStack {
            if let parsed = LensKey.parse(key) {
                if parsed.kind == "artifact", let artifact = artifacts.artifact(id: parsed.id) {
                    ArtifactDetailView(artifact: artifact)
                } else if parsed.kind == "monument", let monument = monuments.monuments.first(where: { $0.id == parsed.id }) {
                    MonumentDetailView(monument: monument)
                } else if parsed.kind == "moon" {
                    MoonRecordLoader(id: parsed.id)
                }
            }
        }
        .navigationDestination(for: Artifact.self) { ArtifactDetailView(artifact: $0) }
    }
}

private struct LensContainer: UIViewRepresentable {
    let model: MuseumLensModel

    func makeUIView(context: Context) -> ARView {
        let view = ARViewPool.take()
        model.start(in: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        ARViewPool.release(uiView)
    }
}
