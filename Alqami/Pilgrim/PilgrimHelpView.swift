import CoreImage.CIFilterBuiltins
import CoreLocation
import SwiftUI
import UIKit

/// Help for crowded days (Arbaeen brings over 20 million visitors to Karbala, and the shrines' Irshad al-Ta'ihin
/// centres reunite thousands of lost people each year): save your spot and find your way back, and carry a pilgrim
/// card a volunteer can read if you're separated. Everything works offline and stays on the phone.
struct PilgrimHelpView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        List {
            Section {
                NavigationLink { SavedSpotView() } label: {
                    Label(settings.t("احفظ مكاني وارجع إليه", "Save my spot and find it again"), systemImage: "mappin.and.ellipse")
                }
                NavigationLink { PilgrimCardView() } label: {
                    Label(settings.t("بطاقة الزائر", "Pilgrim card"), systemImage: "person.text.rectangle")
                }
            } footer: {
                Text(settings.t("يعمل دون إنترنت، ولا يُرسل شيء من هاتفك.", "Works without internet; nothing leaves your phone."))
            }
            Section(settings.t("إن ضعت أو أضعت أحداً", "If you're lost, or have lost someone")) {
                Label(settings.t("اذهب إلى أقرب مركز «إرشاد التائهين» أو اسأل أي متطوع في العتبة.", "Go to the nearest Irshad al-Ta'ihin (lost visitors) centre, or ask any shrine volunteer."),
                      systemImage: "person.2.wave.2")
                Label(settings.t("أرِهم بطاقة الزائر على شاشة القفل.", "Show them your pilgrim card on your lock screen."), systemImage: "lock.iphone")
                Label(settings.t("اتفق مع مجموعتك مسبقاً على نقطة لقاء، واحفظها هنا.", "Agree a meeting point with your group in advance, and save it here."), systemImage: "flag.2.crossed")
                Label(settings.t("الأطفال وكبار السن هم الأكثر ضياعاً: اجعل لكل منهم بطاقة.", "Children and older people get lost most: make each one a card."), systemImage: "figure.and.child.holdinghands")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("مساعدة الزائر", "Pilgrim help"))
    }
}

// MARK: Save my spot

nonisolated struct SavedSpot: Codable, Sendable {
    let latitude: Double
    let longitude: Double
    let note: String
    let saved: Date

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    static var stored: SavedSpot? {
        get { UserDefaults.standard.data(forKey: "pilgrim.spot").flatMap { try? JSONDecoder().decode(SavedSpot.self, from: $0) } }
        set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "pilgrim.spot") }
    }
}

struct SavedSpotView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LocationService.self) private var location
    @State private var compass = HeadingProvider()
    @State private var spot = SavedSpot.stored
    @State private var note = ""

    var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            if let spot, let here = location.location {
                let distance = here.distance(from: CLLocation(latitude: spot.latitude, longitude: spot.longitude))
                let bearing = GeoMath.bearing(from: here.coordinate, to: spot.coordinate)
                VStack(spacing: Theme.Spacing.m) {
                    Text(spot.note.isEmpty ? settings.t("مكانك المحفوظ", "Your saved spot") : spot.note).font(.title2.weight(.bold))
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 110))
                        .foregroundStyle(distance < 25 ? .green : Theme.gold)
                        .rotationEffect(.degrees(bearing - (compass.heading ?? 0)))
                        .animation(.smooth, value: compass.heading)
                        .environment(\.layoutDirection, .leftToRight)
                    Text(distance < 25 ? settings.t("وصلت تقريباً", "You're about there")
                                       : Measurement(value: distance, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road)))
                        .font(.largeTitle.weight(.bold).monospacedDigit())
                    Text(settings.t("دقة الموقع ±\(Int(here.horizontalAccuracy)) م · حُفظ \(spot.saved.formatted(date: .omitted, time: .shortened))",
                                    "Accuracy ±\(Int(here.horizontalAccuracy)) m · saved \(spot.saved.formatted(date: .omitted, time: .shortened))"))
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else if spot != nil {
                ProgressView(settings.t("أبحث عن موقعك…", "Finding where you are…"))
            } else {
                ContentUnavailableView(settings.t("لم تحفظ مكاناً بعد", "No spot saved yet"), systemImage: "mappin.slash",
                                       description: Text(settings.t("قف في المكان الذي تريد العودة إليه واحفظه.", "Stand where you'll want to come back to, and save it.")))
            }
            Spacer()
            TextField(settings.t("ملاحظة (مثلاً: موكب أهل البصرة، الباب ٣)", "Note (e.g. the Basra mawkib, gate 3)"), text: $note)
                .textFieldStyle(.roundedBorder)
            Button {
                guard let here = location.location else { return }
                let saved = SavedSpot(latitude: here.coordinate.latitude, longitude: here.coordinate.longitude, note: note, saved: .now)
                SavedSpot.stored = saved
                spot = saved
                note = ""
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } label: {
                Label(spot == nil ? settings.t("احفظ مكاني الآن", "Save my spot now") : settings.t("احفظ مكاني الجديد", "Save a new spot"),
                      systemImage: "mappin.and.ellipse").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent).foregroundStyle(.black)
            .controlSize(.large)
            .disabled(location.location == nil)
        }
        .padding(Theme.Spacing.l)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(settings.t("مكاني", "My spot"))
        .onAppear {
            location.start()
            compass.start()
        }
        .onDisappear { compass.stop() }
    }
}

// MARK: Pilgrim card

nonisolated struct PilgrimCard: Codable, Sendable {
    var name = ""
    var group = ""
    var phone = ""
    var stay = ""
    var emergency = ""
    var note = ""

    static var stored: PilgrimCard {
        get { UserDefaults.standard.data(forKey: "pilgrim.card").flatMap { try? JSONDecoder().decode(PilgrimCard.self, from: $0) } ?? PilgrimCard() }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "pilgrim.card") }
    }

    /// What the QR code holds: plain text any phone camera shows.
    var qrText: String {
        ["الاسم / Name: \(name)", "المجموعة / Group: \(group)", "الهاتف / Phone: \(phone)",
         "السكن / Staying at: \(stay)", "للطوارئ / Emergency: \(emergency)", note.isEmpty ? "" : "ملاحظة / Note: \(note)"]
            .filter { !$0.hasSuffix(": ") && !$0.isEmpty }
            .joined(separator: "\n")
    }
}

struct PilgrimCardView: View {
    @Environment(AppSettings.self) private var settings
    @State private var card = PilgrimCard.stored
    @State private var saved = false

    var body: some View {
        Form {
            Section(settings.t("المعلومات (تبقى على هاتفك)", "Details (kept on your phone)")) {
                TextField(settings.t("الاسم", "Name"), text: $card.name)
                TextField(settings.t("المجموعة أو القافلة", "Group or caravan"), text: $card.group)
                TextField(settings.t("رقم الهاتف", "Phone number"), text: $card.phone).keyboardType(.phonePad)
                TextField(settings.t("مكان السكن أو الموكب", "Where you're staying, or your mawkib"), text: $card.stay)
                TextField(settings.t("رقم للطوارئ", "Emergency contact"), text: $card.emergency).keyboardType(.phonePad)
                TextField(settings.t("ملاحظة طبية أو لغة (اختياري)", "Medical note or language (optional)"), text: $card.note)
            }
            Section {
                cardFace
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                Button(settings.t("احفظ البطاقة في الصور (لشاشة القفل)", "Save the card to Photos (for your lock screen)"), systemImage: "photo.badge.arrow.down") {
                    if let image = ImageRenderer(content: cardFace.frame(width: 390, height: 844).environment(settings)).uiImage {
                        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                        saved = true
                    }
                }
                .disabled(card.name.isEmpty)
            } footer: {
                Text(settings.t("ثم: الإعدادات › خلفية الشاشة › أضف الصورة كشاشة قفل، ليقرأها المتطوع دون فتح هاتفك.",
                                "Then: Settings › Wallpaper › add the photo as your lock screen, so a volunteer can read it without unlocking your phone."))
            }
        }
        .navigationTitle(settings.t("بطاقة الزائر", "Pilgrim card"))
        .onChange(of: card.name) { _, _ in PilgrimCard.stored = card }
        .onChange(of: card.group) { _, _ in PilgrimCard.stored = card }
        .onChange(of: card.phone) { _, _ in PilgrimCard.stored = card }
        .onChange(of: card.stay) { _, _ in PilgrimCard.stored = card }
        .onChange(of: card.emergency) { _, _ in PilgrimCard.stored = card }
        .onChange(of: card.note) { _, _ in PilgrimCard.stored = card }
        .alert(settings.t("حُفظت في الصور", "Saved to Photos"), isPresented: $saved) { Button("OK") {} }
    }

    private var cardFace: some View {
        VStack(spacing: Theme.Spacing.m) {
            AlqamiLogo(height: 30)
            Text(settings.t("بطاقة زائر", "Pilgrim card")).font(.caption.weight(.semibold)).foregroundStyle(Theme.gold)
            Text(card.name.isEmpty ? "—" : card.name).font(.title.weight(.bold)).multilineTextAlignment(.center)
            VStack(spacing: 4) {
                if !card.group.isEmpty { Text(card.group) }
                if !card.phone.isEmpty { Text("☎︎ \(card.phone)").environment(\.layoutDirection, .leftToRight) }
                if !card.stay.isEmpty { Text(card.stay) }
                if !card.emergency.isEmpty { Text(settings.t("للطوارئ: \(card.emergency)", "Emergency: \(card.emergency)")) }
            }
            .font(.callout)
            if let qr = Self.qrImage(card.qrText) {
                Image(uiImage: qr).interpolation(.none).resizable().frame(width: 150, height: 150)
                    .padding(8).background(.white, in: .rect(cornerRadius: 8))
            }
            Text(settings.t("إن وجدتني تائهاً، خذني إلى مركز إرشاد التائهين", "If you find me lost, please take me to a lost visitors centre"))
                .font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .foregroundStyle(.white)
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [Theme.gold.opacity(0.3), Theme.ink], startPoint: .top, endPoint: .bottom),
                    in: .rect(cornerRadius: Theme.cornerRadius))
    }

    static func qrImage(_ text: String) -> UIImage? {
        guard !text.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
