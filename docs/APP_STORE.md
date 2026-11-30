# Publishing Alqami on the App Store

## What's already done in the app

- **Privacy:** `Alqami/Resources/PrivacyInfo.xcprivacy` declares no tracking and no collected data; the only
  "required reason" APIs are UserDefaults (language, favourites) and disk space (the Studio's storage line).
  Recognition, speech, the guide and scans all run on the device.
- **Permissions**, each explained in Arabic and English: camera, location (only for on-site AR), microphone and
  speech recognition (talking characters), photo library (saving AR photos), local network (Shared AR).
- **Accessibility:** VoiceOver labels on catalogue cards and AR controls, Reduce Motion stops the 3D turntable's
  spin, right-to-left layout in Arabic, Dynamic Type text.
- **Offline:** every 3D model is bundled, so the museum works without internet.

## What you need to do

1. **Apple Developer Program** (99 USD a year) at developer.apple.com, as an individual or as the museum.
2. In `project.yml`, set `DEVELOPMENT_TEAM` to your team ID, then `xcodegen generate`.
3. In App Store Connect, create the app with bundle ID `net.alqami.app`, Arabic as the primary language.
4. Build an archive (Xcode › Product › Archive, or add signing secrets to the CI) and upload it.
5. **TestFlight** with museum staff first: test the Lens on the real objects, the characters' voices, and Shared AR.
6. **App size:** with every model bundled the app is large. If Apple's cellular download limit matters, move the
   models to **Background Assets** (downloaded after install) — the app already falls back to downloading models
   it doesn't find in the bundle (`ModelCache`).
7. **AI disclosure:** the characters are labelled "AI recreation" in the app; say the same in the review notes.
8. **App Clip (optional):** see `AlqamiClip/` and the App Clip section below.

## Listing text

**Name:** علقمي · Alqami
**Subtitle (ar):** متحف التراث العراقي بالواقع المعزز
**Subtitle (en):** Iraq's heritage museum in AR

**Description (ar):**
علقمي متحف للتراث العراقي والإسلامي في هاتفك. شاهد مقتنيات متحف الكفيل وروائع الشرق الأدنى القديم والمخطوطات
بالأبعاد الثلاثية، وضعها في غرفتك بحجمها الحقيقي. قف أمام معالم العراق — ملوية سامراء والحضر وآشور وبابل — بحجمها
الحقيقي، أو في مكانها الحقيقي حين تزورها. وجّه الكاميرا نحو قطعة أو مخطوطة أو ملصق QR ليعرض علقمي بطاقتها عليها.
تحدّث مع الجواهري والمتنبي والوائلي بأصواتهم في غرفتك، وامسح أي قطعة بالأبعاد الثلاثية، وادخل إلى صورك عبر باب
في غرفتك. كل ذلك على جهازك، دون جمع أي بيانات.

**Description (en):**
Alqami is a museum of Iraqi and Islamic heritage on your iPhone. Turn the Al-Kafeel Museum's treasures, Ancient
Near East masterpieces and manuscripts in 3D, and stand them in your room at their real size. Stand before Iraq's
monuments — the Malwiya of Samarra, Hatra, Assur, Babylon — at real size, or where they really stand when you
visit. Point the camera at an object, a manuscript or a QR label and Alqami shows its record on it. Talk with
al-Jawahiri, al-Mutanabbi and al-Waili in your room, scan any object in 3D, and walk into your photos through a
doorway. All on your device; no data collected.

**Keywords:** متحف,تراث,العراق,آثار,مخطوطات,واقع معزز,museum,heritage,Iraq,AR,manuscripts,3D

## App Clip

An App Clip lets a visitor who doesn't have Alqami scan a QR label and get a small version of the app instantly.
It needs the Developer Program, an App Clip experience in App Store Connect pointing at your AR-site URL, and the
associated domain on that site. Until then, the AR site (`.github/workflows/ar-site.yml`) gives the same "no app"
experience through AR Quick Look.
