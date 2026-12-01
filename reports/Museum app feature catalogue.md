# Alqami leads on spectacle, trails on basics

Alqami already offers almost every differentiator the world's best museum apps compete on: image recognition, look-alike search, life-size AR, a grounded AI guide, talking characters, shared AR, number, QR and NFC lookup, a no-install App Clip and AR Quick Look site, kiosk mode, and prayer times with Qibla. No museum, heritage or shrine app in this research combines more than three of them. What it lacks is the ordinary layer that makes an app feel complete and that users complain about when it is missing: **narration that keeps playing on the lock screen with a "next stop" control, a floor plan that finds objects, toilets and prayer rooms, packs that make the whole visit work offline, family and kids' content, audio description, and a user interface in Persian and Urdu.** That last language set is the one the Imam Ali shrine already ships. The shrine and pilgrimage apps add a third tier Alqami has not touched: lost-person tools, a "save my spot" location, ziyarah texts and live streams. Apple's kits can deliver nearly all of it, but the language picture is uneven. **Everything branded Apple Intelligence (Foundation Models, Siri AI, Visual Intelligence, Image Playground) excludes Arabic, Persian and Urdu. Live Text does not read Arabic. Apple's Translation framework handles Arabic but not Persian, Urdu or Kurdish.** Alqami's Gemini routing is therefore essential, and it fails offline in exactly the conditions Karbala's crowds create. The next build should be unglamorous: background audio, offline packs with pre-translated Persian and Urdu, an IMDF floor plan with prayer rooms, a pilgrim card in Wallet, Persian and Urdu localisation, and kiosk hardening. Then-and-now monuments, polychromy, family quests and a personalised visit planner should follow.

## Alqami already clears the baseline and owns features no peer has

The baseline is now set by a shared platform rather than by any one museum. Bloomberg Connects hosts the Met, MoMA, the Guggenheim, the Frick, Tate and **more than 1,000 institutions (1,500+ by Bloomberg's own count)**, and is rated 4.8 from 7,700 ratings ([App Store](https://apps.apple.com/us/app/connects-arts-culture/id1476456847); [bloombergconnects.org](https://bloombergconnects.org/)). A visitor who has used it expects lookup by number or QR (the QR box arrived in January 2026), highlights and themed tours, kids' and audio-description tracks, an exhibition map, captions and transcripts, and text that scales to 200% ([App Store](https://apps.apple.com/us/app/connects-arts-culture/id1476456847); [MoMA Audio](https://www.moma.org/visit/momaaudio)). The Rijksmuseum shows what "complete" looks like in its own app. It sells tickets in-app, shows a live blue dot, plots a route through the works a visitor has picked, and finds the nearest toilet or café ([App Store](https://apps.apple.com/us/app/rijksmuseum/id621307961); [Rijksmuseum app](https://rijksmuseum.nl/en/app)). Recognition is rarer and still imperfect. Cleveland's ArtLens scans only "a selection" of 2D works, Smartify says it "cannot identify every work", and Louvre Abu Dhabi labels its Art Scan as a beta that may be inaccurate ([ArtLens](https://clevelandart.org/artlens-app); [Smartify](https://apps.apple.com/us/app/smartify-arts-and-culture/id1102736524); [LAD App Store](https://apps.apple.com/app/id1300130209)).

Against that bar, the Alqami codebase covers the core. It has a 227-artifact catalogue with Arabic and English search, favourites and read-aloud. It has six narrated tours, among them Arms of Al-Kafeel, Manuscripts and Qur'ans, and Iraq's World Heritage. Visitors can type a museum number on a keypad, read an NFC label, or scan a QR label that stands the 3D model on the code. A DINOv2 recogniser runs on the Neural Engine across 183 Al-Kafeel objects, and an "objects that look like this" list draws on the same embeddings. VisionKit Live Text works on object photos, and a My Visit card can be shared (repository: `Alqami/Museum/VisitTools.swift`, `Alqami/Tours/Tours.swift`, `README.md`). It then goes well past the baseline. It has 48 life-size monuments that stand at their real sites using GPS and compass, Memories portals, shared AR over MultipeerConnectivity, Object Capture for visitors, AI characters that disclose they are AI recreations, a guide whose answers show which museum records they came from, and a provenance label on every 3D model (repository: `Alqami/Data/ModelProvenance.swift`, `Alqami/Guide/GuideView.swift`).

These map onto the features that 2025–2026 entrants compete on. Louvre Abu Dhabi has an AI Companion. Qatar Museums has moved to an AI-guided platform. The Prado's Samsung-built Photo Prado uses AI segmentation for souvenir photos ([LAD App Store](https://apps.apple.com/app/id1300130209); [MuseumNext](https://www.museumnext.com/?p=39102); [Samsung Newsroom](https://news.samsung.com/es/samsung-y-el-museo-del-prado-presentan-la-nueva-app-con-ia-photo-prado-para-llevarse-un-recuerdo-fotografico-gratuito-de-la-visita-al-museo)). Arabic is a real differentiator on its own. **The Met (10 languages), Getty (about 10) and the British Museum (8) offer no Arabic audio**, while Louvre Abu Dhabi (7 languages) and Smartify (13) do ([Met](https://www.metmuseum.org/Home/Visit); [Getty](https://www.getty.edu/visit/center/getty_guide.html); [BM](https://www.britishmuseum.org/collection/audio-tour-highlights); [LAD](https://www.louvreabudhabi.ae/whats-online/louvre-abu-dhabi-app)). The proven heritage-AR pattern is on-site "then and now" reconstruction. The Acropolis Chronos app, Pompeii's Portyl, Delos CirculAR, AlUla's Hegra glasses and the touring Notre-Dame HistoPad all use it ([SCMP](https://scmp.com/yp/discover/lifestyle/travel/article/3237413/technology-meets-history-app-allows-users-see-how-ancient-greek-sites-looked-back-day); [PopSci](https://popsci.com/science/pompeii-reconstruction-app/); [Greek Reporter](https://greekreporter.com/2025/11/09/greeces-ancient-delos-revived-through-circular-augmented-reality-app/); [Arab News](https://www.arabnews.com/node/2641047/amp); [NPR](https://www.npr.org/2024/12/04/nx-s1-5194487/augmented-reality-exhibition-highlights-notre-dame-cathedrals-850-history)). Alqami has the life-size models but not yet the time-travel layer.

## The missing features are the ones users complain about

App-store reviews show what visitors actually punish. Bloomberg Connects users complain that it "freezes for 5–10 seconds" on opening, that the back button fails, and that there is **no button to advance to the next numbered artwork**. One reviewer called it "poorly designed for use in a museum." Smartify users complain that audio jumped from AirPods to the speaker at each stop, that they had to unlock the screen repeatedly to resume a tour, and that search stayed stuck ([Bloomberg Connects reviews](https://apps.apple.com/us/app/connects-arts-culture/id1476456847); [Smartify reviews](https://apps.apple.com/us/app/smartify-arts-and-culture/id1102736524)). ArtLens users report that items marked as scannable do not register, and a National Gallery guide was criticised for leaving a wing off the map and for audio that "mispronounces nearly everything" ([ArtLens](https://apps.apple.com/us/app/artlens/id580839935); [NG third-party guide](https://apps.apple.com/gb/app/id1034118469)). The industry advice is blunt: many visitors "just want to know what floor the Monet is on and whether there's coffee nearby" ([Cuseum](https://cuseum.com/blog/mobile-apps-for-museums-strategies-and-trends-for-2025)).

Alqami is exposed on several of these points. The narrator sets a `.playback` audio session, but `project.yml` declares no `audio` background mode, and the code has no Now Playing or remote-command integration. Tours will therefore probably stop when the phone locks, which is exactly the Smartify complaint. This should be tested on a device. Tours already move on by themselves, which handles "next stop" inside the app, but there is no lock-screen control for it. The bigger gaps are in wayfinding. Alqami has no indoor floor plan, no "where is this object?", and no map of facilities. Rijksmuseum and ArtLens both treat these as core ([Rijksmuseum](https://rijksmuseum.nl/en/app); [ArtLens](https://apps.apple.com/us/app/artlens/id580839935)). **Prayer rooms appear on Gulf museums' websites (MIA Doha, NMoQ) but in none of the apps found**, so a floor plan showing the prayer area, the lost-guidance desk and the exits is a cheap feature that would stand out ([MIA](https://mia.org.qa/en/visit/visitor-guidelines/); [NMoQ](https://nmoq.org.qa/en/visit/visitor-guidelines/)).

Personalisation is the best-evidenced gap. Smartify's 2025 data across 42 million visitors shows **AI-personalised tours completed 65% of the time against 52% for linear ones**, with 14–22 stops reliably reaching the 20–40 minute listening benchmark ([Smartify](https://smartify.org/partners/articles/museum-digital-engagement-2025)). The Smithsonian American Art Museum lets visitors choose by time, access needs and interests ([Smartify SAAM](https://smartify.org/partners/case-studies/ar-game-smithsonian-american-art-museum)). Rijksmuseum uses "a few questions" to pick a route ([App Store](https://apps.apple.com/us/app/rijksmuseum/id621307961)). Alqami's six fixed tours sit in the 52% column. A "Plan my visit" generator would move it to the 65% column. It needs no large language model: filtering and ordering stops by gallery and theme works offline and in every language.

Families and accessibility are the other ordinary gaps. The Met, MoMA, SAAM and Louvre Abu Dhabi all run kids' or family tracks ([Met](https://metmuseum.org/bloomberg-connects); [MoMA](https://www.moma.org/visit/momaaudio); [LAD kids app](https://www.louvreabudhabi.ae/en/Whats-Online/kids-app-for-tablets)). Louvre Abu Dhabi's "Secret of the Dome Stars" quest is started from a QR code and stores progress on the device with no account ([MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/)). Alqami has neither. On accessibility, MoMA, the British Museum and the National Gallery publish audio description, and the BM's British Sign Language guide is free ([BM](https://www.britishmuseum.org/collection/audio-tour-highlights); [NG](https://www.nationalgallery.org.uk/audio-tours)). The "for All" apps add sensory maps with quiet areas ([Field Museum for All](https://apps.apple.com/us/app/id1171510231); [PMA for All](https://apps.apple.com/mm/app/pma-for-all/id1426569538)). Alqami has accessibility labels in eleven views but no custom rotors, no audio description of AR scenes and no comfort mode. One tactile opportunity suits it in particular. **80% of 15 surveyed European museums offer 3D-printed replicas, but only 35% pair them with synchronised audio description** ([Sensors 2025](https://www.mdpi.com/1424-8220/25/15/4811/xml)). Alqami's Object Capture pipeline already produces the meshes. An NFC tag on each printed replica would close that gap.

## Pilgrims need Persian, Urdu, offline use and lost-person tools before more AR

Shrine apps in Iraq are single-purpose Arbaeen utilities, and most run on Android. The al-Abbas shrine's own app, Irshad al-Ta'ihin, supports physical lost-guidance centres that reunited **about 5,000 people with their families in one Arbaeen**. Children and the elderly were lost most often ([Google Play](https://play.google.com/store/apps/details?id=imam.org.alost); [ABNA](https://en.abna24.com/news/1847679/Al-Abbas-Shrine-Lost-Guidance-Centers-have-reunited-nearly-5-000)). The Imam Husayn shrine's lost-and-found app (August 2024) is Android-only ([Shia Waves](https://shiawaves.com/english/ahlulbayt-occasions/109371-imam-hussein-holy-shrine-launches-mobile-app-to-search-for-lost-items-during-holy-arbaeen/)). The Imam Ali shrine's app is the most complete. It runs in **Arabic, Persian, English and Urdu** and offers lost-person reporting and search, maps of more than 15 services, a hotel guide, hospitality booking and proxy ziyarah ([Shia Waves](https://shiawaves.com/english/ahlulbayt-occasions/109345-imam-ali-holy-shrine-launches-multilingual-electronic-guidance-app-to-serve-arbaeen-pilgrims/)). Third-party apps fill other needs. Dalil Karbala saves a home location by GPS with no internet. Tariq al-Husayn offers offline maps and a 3,000-term phrase translator in six languages. Al-Zayir streams a daily live ziyarah with the text on the same screen ([Dalil Karbala](https://apps.apple.com/us/app/-/id1448363814); [CafeBazaar](https://cafebazaar.ir/app/com.test.arbaeen_app?l=en); [Al-Zayir](https://apps.apple.com/us/app/al-zayir/id1270008993)). The Saudi Nusuk app is the best-resourced model. It offers **more than 130 services**, crowd-aware maps, an AI question service, a "Pilgrim Journey" teaching programme, and devotional tools such as a tasbih and du'a collections ([pep.gov.sa](https://pep.gov.sa/en/news/984); [pep.gov.sa](https://pep.gov.sa/en/news/974); [Gulf News](https://gulfnews.com/world/gulf/saudi/saudi-arabia-nusuk-app-unveils-new-features-to-enhance-pilgrim-experience-in-mecca-and-medina-1.500039691)).

Alqami should not try to become Nusuk. The museum is its job. Three shrine-tier features still belong in it, because they cost little and serve the visitors who walk into Al-Kafeel. The first is a **pilgrim card**: a Wallet pass that also shows as an offline QR in the app, carrying name, group-leader phone, hotel or mawkib, and language, with a "save my spot" pin beside it. This is the cheapest response to the 5,000-reunion figure. Lost-person search itself should stay with the shrine, reached by a deep link. The second is **ziyarah texts** for al-Abbas, with audio and translation, linking to the shrines' own live streams rather than hosting them ([WikiShia: Remote Ziyara](https://en.wikishia.net/view/Remote_Ziyara)). The third is **Persian and Urdu as full UI languages**. Alqami's interface is Arabic and English only (`AppLanguage` has `ar` and `en`; repository: `Alqami/App/AppSettings.swift`). Persian, Urdu and Kurdish reach visitors only through an online Gemini translation button. Smartify found visitors listen about **17 minutes in their own language against under 11 in another** ([Smartify](https://smartify.org/partners/articles/museum-digital-engagement-2025)), so the gap costs attention as well as convenience.

Religious design norms are a constraint, not a feature, and Alqami already meets the key one: its personas never voice the Prophet, the Imams or al-Abbas. The Madinah Prophet's Biography museum uses holograms and 3D reconstructions of the Prophet's belongings and setting, never of his person ([Arab News](https://www.arabnews.com/node/2598828/saudi-arabia); [Blooloop](https://blooloop.com/museum/news/museum-prophet-muhammad-saudi-arabia/)). Sistani's ruling is reported as permitting depiction with restrictions, other jurists forbid it, and all agree that no image may claim to be the real likeness ([sistani.org](https://sistani.org/english/qa/01292); [al-Islam.org](https://al-islam.org/node/73429)). That rules out two new features. A "step into history" selfie must never composite a visitor next to a holy figure. Image Playground-style generation should not be used near sacred content.

Manuscripts are the content opportunity the shrine has already prepared. The al-Abbas shrine runs a library founded in 1963, a Manuscripts Restoration Centre and a Digital Information Centre. It has published restorations of a 6th-century AH Qur'an and of a Qur'an more than 200 years old, and in February 2026 it added more than 900 historical Iraqi newspapers to its archive ([Wikipedia](https://en.wikipedia.org/wiki/Library_of_Al-Abbas_Holy_Shrine); [imamhussain.org](https://imamhussain.org/english/28558); [alarbaeen.ir](https://alarbaeen.ir/en/news/7687/the-al-abbasas-holy-shrine-develops-its-documentary-archive-with-more-than-900-iraqi-historical-newspapers)). No public deep-zoom or IIIF viewer from an Iraqi shrine was found. Berlin's Museum für Islamische Kunst shows that a digitisation story can itself be public content ([SMB](https://islamic-art.smb.museum/en/story/al-qazwini-digitization)). Restoration stories with before-and-after images, deep zoom, and curated transcriptions would put Alqami ahead of every Iraqi shrine site. The transcriptions have to be written by people, because Apple cannot read the script (see the next section).

## Apple's kits cover almost everything, but Apple Intelligence still cannot speak Arabic

Language-neutral kits carry no Arabic risk beyond translating Alqami's own strings and laying them out right to left. These are ARKit, RealityKit, Core ML, Vision similarity, segmentation and pose, Core NFC, Core Location, PassKit, ActivityKit, WidgetKit, ShazamKit, Background Assets and App Clips. The language-bound kits split sharply, according to Apple's own feature-availability page and developer forums ([Apple iOS feature availability](https://www.apple.com/ios/feature-availability/)):

| Kit | Arabic | Persian | Urdu | What it means for Alqami |
|---|---|---|---|---|
| Foundation Models (on-device and Private Cloud Compute) | **No** | No | No | Unavailable when the device language is Arabic ([Forums 805378](https://developer.apple.com/forums/thread/805378)). iOS 27's pluggable LLM providers may let Gemini sit behind the same API, but whether the language gate applies to third-party providers is unconfirmed ([WWDC26 iOS guide](https://developer.apple.com/wwdc26/guides/ios/)). |
| Siri AI, Visual Intelligence, Image Playground, Writing Tools | **No** | No | No | Siri AI launched in English, French, Japanese, Korean, Portuguese and Spanish, and iOS 27.2 added more, but not Arabic ([feature availability](https://www.apple.com/ios/feature-availability/); [tbreak](https://tbreak.com/ios-27-2-siri-ai-conversation-recall-languages/)). Low value for Alqami's core audience. |
| Classic Siri, App Intents, Spotlight | Yes (Saudi Arabia, UAE) | No | No | Spotlight indexing of the 227 artifacts and Shortcuts still work for Arabic users. |
| Translation framework | **Yes** | **No** | **No** | Covers Arabic, Turkish and Hindi on device and offline. Persian, Urdu and Kurdish are absent ([Wikipedia: Translate (Apple)](https://en.wikipedia.org/wiki/Translate_(Apple)); [TranslationSession](https://developer.apple.com/documentation/translation/translationsession)). Alqami already routes those three to Gemini, which needs a network. |
| Live Text, DataScanner text | **No** | No | No | The Live Text photo view cannot select Arabic manuscript text. The code already says so (repository: `Alqami/Museum/VisitTools.swift`). |
| Visual Look Up | Yes (Saudi Arabia) | No | No | Works, but knows little about Iraqi artifacts. |
| Vision OCR (RecognizeTextRequest) | Unconfirmed | Unconfirmed | Unconfirmed | Apple does not list the languages. Call `supportedRecognitionLanguages` on an iOS 26/27 device before building anything on it ([docs](https://developer.apple.com/documentation/vision/recognizetextrequest/supportedrecognitionlanguages)). |
| SpeechAnalyzer / SpeechTranscriber (iOS 26) | Listed, but the asset download fails for at least one developer | No | No | Fall back to SFSpeechRecognizer, whose Arabic dictation runs on device ([Forums 797835](https://developer.apple.com/forums/thread/797835)). |
| AVSpeechSynthesizer | Yes (system voice) | Unconfirmed | Unconfirmed | Personal Voice has no Arabic. Pre-recorded narration is the safe path for names and pronunciation. |
| Live Captions, Live Translation (calls, AirPods) | No | No | No | Alqami must supply its own captions. |
| On-device image descriptions, Magnifier text detection | Yes | Unconfirmed | Unconfirmed | Blind visitors can use the system tools alongside Alqami. |
| VoiceOver | Conflicting on Apple's page | — | — | Arabic VoiceOver has long existed, but the feature-page parse conflicted. Test on a device. |
| QuickType keyboards | Yes (MSA, Najdi; Arabizi in iOS 26) | Yes | Yes | Visitors can type questions in all three. |

Hardware is the second constraint. **iPads have no NFC reader and no Taptic Engine, and most have no UWB or LiDAR.** Kiosk iPads should hide the NFC button and rely on the camera, QR codes and the number keypad, leaving NFC, UWB and haptics to visitors' iPhones ([Core NFC](https://developer.apple.com/documentation/corenfc); [Core Haptics](https://developer.apple.com/documentation/corehaptics)). Maps are the third. **Apple lists Iraq for satellite imagery only, with no Look Around, detailed city maps, turn-by-turn directions or AR walking directions.** Geo anchors are therefore unlikely to work in Karbala, and any indoor or shrine map must be self-rendered from IMDF or GeoJSON in MapKit ([feature availability](https://www.apple.com/ios/feature-availability/); [IMDF](https://register.apple.com/resources/imdf/)). Alqami's GPS-and-compass placement of monuments is the right workaround. Apple Pay is not available in Iraq, but Wallet passes do not need it ([Wallet developer](https://developer.apple.com/wallet/)).

WWDC26 adds five relevant tools. iOS ARKit now has object tracking whose reference objects are shared with visionOS without retraining, which turns Lens from "identify the object" into "anchor content onto it". RealityKit gains Gaussian splats, cloth, physical-space lighting and Reverb Mesh, though whether each of these ships on iOS 27 is unconfirmed. A new NowPlaying framework covers lock-screen controls. Generated subtitles are added, with the supported languages not stated. An Evaluations framework lets the AI characters be regression-tested ([WWDC26 visionOS guide](https://developer.apple.com/wwdc26/guides/visionos/); [WWDC26-283](https://developer.apple.com/videos/play/wwdc2026/283); [WWDC26-279](https://developer.apple.com/videos/play/wwdc2026/279); [WWDC26-312](https://developer.apple.com/videos/play/wwdc2026/312); [WWDC26-256](https://developer.apple.com/videos/play/wwdc2026/256); [WWDC26-298](https://developer.apple.com/videos/play/wwdc2026/298)). None of these adds Arabic to Apple Intelligence. One risk is known: Game Center sign-in (`GKLocalPlayer.local.authenticateHandler`) has been reported to break RealityView world tracking ([Forums 786543](https://developer.apple.com/forums/thread/786543)). Achievements should therefore stay in local storage, as Louvre Abu Dhabi's quest does, and not use Game Center.

## Feature-by-feature gap table

Legend for the Alqami column: **Yes** (in the codebase), **Partial**, **No**. "Neutral" in the Arabic column means the kit has no language dependency beyond Alqami's own localised strings. "Has it" judgements come from the repository at commit 82ad6c1. Items marked "verify" were inferred from configuration rather than tested on a device.

### Before the visit

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| What's on: exhibitions and events | Bloomberg Connects, Getty, AIC, Smartify | SwiftUI plus content feed; EventKit to add to calendar | Neutral | No |
| Visit info (hours, rules, dress code) | Bloomberg Connects, AIC, Prado | SwiftUI; WidgetKit for prayer-aware opening hours | Neutral | No |
| Tickets or entry pass stored for the door | Rijksmuseum, Smartify | PassKit / Wallet (no Apple Pay needed) | Neutral; Apple Pay absent in Iraq | No (not needed while entry is free) |
| Offline download of the whole guide | AIC; Tariq al-Husayn (maps); Louvre Abu Dhabi criticised for lacking it | Background Assets (Apple-hosted packs, iOS 26) | Neutral | Partial (3D models cached on demand; AI, Persian, Urdu and Kurdish translation and Gemini need a network) |
| Route-picker quiz or personalised plan | Rijksmuseum, Smartify AI tours (65% vs 52% completion), SAAM, Qatar Museums | Deterministic planner; Foundation Models only for supported languages | Foundation Models: no Arabic, Persian or Urdu | No (six fixed tours) |
| No-install entry from QR or web | Smartify web apps (about half of 2025 listens), Bloomberg Connects browser guide, MIA Doha QR guides | App Clips, AR Quick Look | Neutral | Yes (App Clip plus AR Quick Look site) |
| Nearby venues and sites | Smartify, Qatar Museums | MapKit | Iraq: satellite only | Yes (48 monuments on the Iraq map) |

### Finding and identifying objects

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Number keypad lookup | Bloomberg Connects, Met, Getty, BM, Rijksmuseum | SwiftUI | Neutral (verify it accepts Arabic-Indic digits ٠–٩) | Yes |
| QR lookup | Bloomberg Connects (2026), Getty Mood Journeys | VisionKit DataScanner, App Clip Codes | Neutral | Yes (model stands on the code) |
| NFC tap label | No flagship found | Core NFC (iPhone only) | Neutral | Yes (hide it on kiosk iPads) |
| Image-recognition scan | Cleveland ArtLens, Smartify, Louvre Abu Dhabi Art Scan (beta) | Core ML, Vision | Neutral | Yes (DINOv2, 183 objects; ARKit object detection) |
| "Covers this object" indicator and beta label | ArtLens scan icon, Louvre Abu Dhabi beta label | SwiftUI | Neutral | No (add a scan badge on labels and records) |
| AR anchored onto the real object | No museum app found | ARKit object tracking (iOS 27), Create ML | Neutral | Partial (taught objects, manuscript page pins) |
| Visual "looks like this" search | Met Art Explorer, CMA Share Your View | Vision feature prints, Core ML embeddings | Neutral | Yes |
| Audio-fingerprint recognition (no beacons) | None found | ShazamKit custom catalogs | Neutral | No |
| Read label or manuscript text | System feature only | VisionKit Live Text, Vision OCR | **Live Text: no Arabic**; OCR unconfirmed | Partial (Live Text present, but cannot read Arabic) |

### Wayfinding

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Interactive indoor floor plan | Bloomberg Connects, MoMA, Rijksmuseum, ArtLens, Louvre Abu Dhabi | MapKit plus self-rendered IMDF; RoomPlan for surveying | Neutral; no Apple indoor coverage in Iraq | No |
| Blue-dot indoor position | Rijksmuseum, ArtLens "Find Me", AIC and Tate (older) | Core Location beacons, ARKit world maps | Neutral | No |
| Where is this object, and a route to it | Rijksmuseum, Smartify | MapKit / IMDF | Neutral | No |
| Facilities (toilets, exits, lifts) | Rijksmuseum, ArtLens | IMDF | Neutral | No |
| Prayer rooms on the map | Websites only (MIA, NMoQ); no app found | IMDF | Neutral | No |
| Outdoor site AR at true position | Hegra, Delos, Pompeii | ARKit `.gravityAndHeading`, Core Location | No geo anchors or Look Around in Iraq | Yes |
| Save my spot / return to hotel | Dalil Karbala | Core Location (offline) | Neutral | No |
| Crowd or queue status | Nusuk crowd-aware maps; al-Abbas AI pilgrim counting | ActivityKit broadcast push | Neutral | No |

### Tours and content

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Highlights tour | Met 100 Highlights, BM Top Ten, Getty | SwiftUI, AVFoundation | Neutral | Partial ("Treasures of the shrine" plays this role) |
| Themed tours | BM, Getty, Rijksmuseum, ArtLens | Same | Neutral | Yes (six) |
| Mood or emotion tours | Getty Mood Journeys | Same | Neutral | No (low priority) |
| Visitor-built route through favourites | Rijksmuseum, ArtLens | Same plus planner | Neutral | No (favourites exist) |
| Kids' and family track | Met, MoMA, SAAM, Louvre Abu Dhabi | Same | Neutral | No |
| Narration on the lock screen, with next and previous | Expected; Smartify criticised for lacking it | AVAudioSession background audio, MPNowPlayingInfoCenter, NowPlaying framework (iOS 27) | Neutral | Partial (tours auto-advance; no background audio mode or Now Playing found; verify) |
| Images synced to the narration | Smartify Timed Images (2026) | SwiftUI timeline | Neutral | No |
| Video and expert interviews | Bloomberg Connects, Rijksmuseum, Tate | AVKit | Neutral | No |
| Correct pronunciation of names | NG guide criticised | Pre-recorded audio; AVSpeech Arabic voice | Arabic system voice exists; Persian and Urdu voices unconfirmed | Partial (synthetic ar-SA voice) |
| Deep zoom on images and manuscripts | Bloomberg Connects, Rijksmuseum, Aga Khan (older) | SwiftUI zoom or IIIF tiles | Neutral | Partial (full-screen photo) |
| Manuscript reader: page turning, script and illumination notes, transcription | No Iraqi shrine site found | PencilKit (tracing), SwiftUI | Transcription must be human-authored | Partial (page tracking with pins) |
| Restoration stories | SMB Berlin; shrine's restoration centre material | SwiftUI | Neutral | No |

### AI

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Grounded "ask the museum" guide | Louvre Abu Dhabi, Qatar Museums, London Museum Clio, Sanxingdui (95.6% correct of 69,550 questions) | Foundation Models plus iOS 27 provider plug-in; Gemini | **Foundation Models: no Arabic**; routed to Gemini | Yes (sources shown) |
| AI talking historical characters | Dalí Museum "Ask Dalí", Orsay | RealityKit, Speech, AVFoundation | Arabic via Gemini; ASR as below | Yes (with AI disclosure) |
| Voice questions | Sanxingdui (about 95% ASR accuracy) | SpeechAnalyzer, SFSpeechRecognizer | Arabic: SpeechAnalyzer unreliable, SFSpeech works; Persian and Urdu absent | Yes |
| Translate content into the visitor's language | Bloomberg Connects (50 languages), Smartify (15% of users) | Translation framework | Arabic, Turkish, Hindi yes; **Persian, Urdu, Kurdish no** | Yes (Apple plus Gemini; online only for Persian, Urdu and Kurdish) |
| Full UI in Persian and Urdu | Imam Ali shrine app, Tariq al-Husayn, Nusuk (35 localisations) | String Catalogs | Fully supported by iOS | No (Arabic and English only) |
| AI evaluation and red-team suite | London Museum Clio (3–4 months of testing) | Evaluations framework (Xcode 27) | Neutral | Partial (safeguards present; no test suite found) |
| AI souvenir photo, "step into history" | Photo Prado, Google Arts & Culture Art Selfie | Vision person segmentation, foreground instance mask | Neutral | No |
| Generative images | Google Arts & Culture Art Transfer | Image Playground | No Arabic; religious risk | No (skip) |
| System camera search and Siri for artifacts | Smartify (Spotlight) | App Intents, Core Spotlight, Visual Intelligence | Spotlight works; Siri AI and Visual Intelligence have no Arabic | No |
| Sign-language guide by AI | SignGuide Thessaloniki, Sign-Speak | — | No Arabic or Iraqi Sign Language example found anywhere | No |

### AR and spatial

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Real-size objects in your space | Google Arts & Culture Art Projector | ARKit, RealityKit, AR Quick Look | Neutral | Yes (artifacts and 48 monuments) |
| Then-and-now era slider over ruins | Acropolis Chronos, Pompeii, Delos, Augusta Raurica, HistoPad | RealityKit | Neutral; keep the slider left to right in RTL | No |
| Polychromy (original colour) toggle | Met Chroma AR, EU PERCEIVE, Bowdoin (Assyrian relief) | RealityKit materials | Neutral | No |
| Time portals into the past | Notre-Dame HistoPad | RealityKit portals, Gaussian splats | Neutral | Yes (Memories) |
| Shared or group AR | Louvre Abu Dhabi Quantum Dome (VR) | ARKit collaboration, MultipeerConnectivity, SharePlay | Neutral | Yes |
| Location-triggered spatial soundscapes | AlUla Hegra | PHASE, RealityKit spatial audio, Reverb Mesh (WWDC26) | Neutral | No |
| Visitor 3D scanning | None found | Object Capture, scene reconstruction | Neutral | Yes (Studio) |
| AI camera restyling | None found | Core ML | Neutral | Yes (Reality mode) |
| Vision Pro edition | Museas, Art Authority (third-party) | visionOS, shared reference objects | Neutral | No |

### Games and engagement

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Quest or treasure hunt with collectibles | Louvre Abu Dhabi Dome Stars, SMG Treasure Hunters, SAAM AR game, Smartify mini-games | Local storage plus Lens | Neutral | No |
| Achievements and leaderboards | Little evidence in heritage apps | Game Center (reported to conflict with AR) | Neutral | No (keep badges local if built) |
| Real-world reward for badges | Recommended by STQRY | — | Neutral | No |
| NFTs and digital collectibles | Uffizi, British Museum (backlash) | — | — | No (avoid) |

### Accessibility

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| VoiceOver labels and rotors | Bloomberg Connects, Getty | UIAccessibility | Arabic VoiceOver: verify (Apple page conflicts) | Partial (labels; no rotors) |
| Dynamic Type to 200%, high contrast | Bloomberg Connects | SwiftUI | Neutral; Nastaliq needs extra line height | Not verified |
| Captions and transcripts | Bloomberg Connects, Getty, Smartify | Generated subtitles (iOS 27) | Live Captions has no Arabic; generated-subtitle languages unknown | Partial (character subtitles) |
| Audio description, including of AR scenes | MoMA, BM, NG | AVFoundation, VoiceOver | Neutral (content must be authored) | No |
| Sign-language video | BM (BSL), NG, RIT (ASL) | AVKit | No Iraqi Sign Language example found | No |
| Tactile replicas linked to audio | 80% of museums have replicas; 35% link audio | Object Capture to STL, Core NFC | Neutral | No (pipeline exists) |
| Sensory map, quiet times, comfort mode | Field Museum for All, PMA for All, AMNH | SwiftUI, Reduce Motion | Neutral | No |
| Simplified mode for elderly visitors | Assistive Access support | Assistive Access (iOS 17) | Neutral | No |

### Faith and pilgrimage

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Prayer times and Qibla | HUB Mokib 1176, standard in pilgrim apps | Core Location heading; own Ja'fari calculation | Neutral | Yes (tours pause at the adhan) |
| Ziyarah texts with audio and translation | Al-Zayir, Nusuk du'a library | AVFoundation | Translation: Persian and Urdu need pre-made text | No |
| Live stream / remote ziyarah | Rezvan (Mashhad), Al-Zayir, Imam Husayn site | AVKit (HLS) or deep link | Neutral | No |
| Proxy ziyarah | Imam Ali shrine app, Astan Quds | Deep link | Neutral | No |
| Lost-person card and reunification | Al-Abbas Irshad al-Ta'ihin, Imam Ali shrine app | PassKit pass, offline QR, deep link | Neutral | No |
| Lost items | Imam Husayn shrine app (Android) | Deep link | Neutral | No |
| Devotional tools (tasbih, du'a) | Nusuk | SwiftUI | Neutral | No (out of scope) |
| Donations | Rezvan | External link (App Review 3.2.2) | Neutral | No (keep external) |
| No depiction of holy figures | Madinah Prophet's Biography museum | Policy | — | Yes |

### After the visit and community

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Favourites / personal collection | ArtLens, BM, Rijksmuseum, Smartify, Louvre Abu Dhabi | SwiftUI, CloudKit for sync | Neutral | Yes (local) |
| Shareable visit card | ArtLens, Louvre Abu Dhabi, Swiss AI souvenir pilot | ImageRenderer, ShareLink | Neutral | Yes (My Visit) |
| Post-visit recap web page | Smartify mailers, Swiss pilot | App Clip link, web | Neutral | Partial (card only) |
| "What to see next" | Smartify | Embeddings | Neutral | Partial (look-alikes) |
| Browse the collection from home | Bloomberg Connects, Rijksmuseum, Prado | — | Neutral | Yes |
| Widget ("artifact of the day", next prayer) | Smartify widget | WidgetKit | Neutral | No |
| Live Activity for tour progress | None found | ActivityKit | Neutral | No |
| In-gallery wall synced with phones | ArtLens Wall | Kiosk plus CloudKit | Neutral | Partial (kiosk without sync) |
| Community photo archive of lost sites | Rekrei / RecoVR Mosul | CloudKit public database plus moderation | Neutral | No |

### Kiosk and operations

| Feature | Who has it | Apple kit | Arabic / Persian / Urdu status | Alqami |
|---|---|---|---|---|
| Kiosk attract screen, idle reset, staff PIN | ArtLens Wall, Louvre Abu Dhabi tablets | SwiftUI | Neutral | Yes |
| App locks itself to one app | — | Autonomous Single App Mode (`requestGuidedAccessSession`), MDM | Neutral | Partial (manual Guided Access) |
| Device-aware features (hide NFC and haptics on iPad) | — | Capability checks | Neutral | Verify |
| Content updates without an App Store release | Getty (Linked Art, IIIF API) | Background Assets, JSON manifest | Neutral | No (JSON bundled) |
| Privacy-preserving usage analytics | Smartify benchmarks | On-device aggregation | Neutral | No (nothing collected) |

## Prioritised build list

The order follows three rules taken from the evidence. Fix what reviewers punish before adding spectacle. Serve the languages and connectivity Karbala actually has. Prefer features that need no Apple Intelligence.

**Priority 1: before the next big visitor season (0–3 months)**

1. **Background narration with lock-screen controls.** Add the `audio` background mode, an MPNowPlayingInfoCenter entry with remote next and previous commands (the NowPlaying framework on iOS 27), and correct Bluetooth routing. This answers the two most common audio-guide complaints ([Smartify reviews](https://apps.apple.com/us/app/smartify-arts-and-culture/id1102736524); [Bloomberg Connects reviews](https://apps.apple.com/us/app/connects-arts-culture/id1476456847)).
2. **Offline visit packs** through Background Assets. Include models, pre-rendered Arabic narration, the recognition index, and **pre-translated, human-reviewed Persian, Urdu and Kurdish text**, so pilgrim translation no longer depends on Gemini at Arbaeen ([Background Assets](https://developer.apple.com/documentation/backgroundassets)).
3. **Persian and Urdu UI localisation**, using String Catalogs and Nastaliq line height, to match the Imam Ali shrine's language set ([Shia Waves](https://shiawaves.com/english/ahlulbayt-occasions/109345-imam-ali-holy-shrine-launches-multilingual-electronic-guidance-app-to-serve-arbaeen-pilgrims/)).
4. **An IMDF floor plan** for Al-Kafeel, surveyed with RoomPlan and rendered in MapKit. It should show prayer areas, toilets, exits, the lost-guidance desk, and a "where is this object" link from every record ([IMDF](https://register.apple.com/resources/imdf/)).
5. **A pilgrim card** (Wallet pass plus offline QR) with "save my spot", and deep links to the shrines' lost-person and lost-item services ([ABNA](https://en.abna24.com/news/1847679/Al-Abbas-Shrine-Lost-Guidance-Centers-have-reunited-nearly-5-000); [Dalil Karbala](https://apps.apple.com/us/app/-/id1448363814)).
6. **Kiosk hardening.** Autonomous Single App Mode through `requestGuidedAccessSession` on supervised iPads, capability-gating of NFC, LiDAR and haptics, and a test that the number keypad accepts Arabic-Indic digits.
7. **Lens honesty and a fallback.** Show a "scannable" badge on covered objects, label recognition as beta, and offer the number or QR route whenever confidence is low. This follows the ArtLens and Louvre Abu Dhabi practice ([LAD App Store](https://apps.apple.com/app/id1300130209)). Stop presenting Live Text as a way to read Arabic manuscripts. Show curated transcriptions instead, and test Vision OCR's `supportedRecognitionLanguages` on a device.

**Priority 2: the next differentiators (3–9 months)**

8. **"Plan my visit"**: choose time available, interests and access needs, and get a 14–22-stop route through favourites or themes. It should be deterministic first and offline in every language ([Smartify](https://smartify.org/partners/articles/museum-digital-engagement-2025)).
9. **Then-and-now era slider** on the 48 monuments, for example al-Hadba minaret before and after 2017, and the Ishtar Gate at Babylon and in Berlin. Add a **polychromy toggle** for Assyrian reliefs, labelled as a hypothesis in the way PERCEIVE presents "possible" colours ([Met Chroma](https://www.metmuseum.org/exhibitions/chroma/chroma-ar); [PERCEIVE](https://diglib.eg.org/handle/10.2312/dh20253350)).
10. **Family quest** in the Dome Stars model, such as "collect the seals" with the Lens. Store progress on the device, require no account, avoid Game Center, and frame it respectfully ([MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/)).
11. **Accessibility pass**: audio description for every AR moment, captions, a VoiceOver rotor ("objects in this room"), a comfort mode (no camera, no motion, large text), and support for Assistive Access.
12. **Manuscript reader and restoration stories**: deep zoom, page turning, script and illumination notes, and before-and-after restoration images, made with the shrine's restoration centre ([imamhussain.org](https://imamhussain.org/english/28558)).
13. **Ziyarah of al-Abbas**: text, recorded audio, and pre-made translations, with links to the shrines' own live streams.
14. **"Step into history" souvenir photo** using Vision person segmentation next to a monument (never next to a holy figure), added to the My Visit card. This follows Photo Prado and Google Arts & Culture ([Samsung Newsroom](https://news.samsung.com/es/samsung-y-el-museo-del-prado-presentan-la-nueva-app-con-ia-photo-prado-para-llevarse-un-recuerdo-fotografico-gratuito-de-la-visita-al-museo)).
15. **ShazamKit exhibit recognition**, so an artifact opens automatically when the visitor stands by an exhibit's audio or video loop. No beacons are needed ([ShazamKit](https://developer.apple.com/documentation/shazamkit)).

**Priority 3: platform bets and long-tail features (9–24 months)**

16. iOS 27 **ARKit object tracking** from Create ML reference objects, sharing one asset set with a later Vision Pro edition ([WWDC26-283](https://developer.apple.com/videos/play/wwdc2026/283)).
17. **Live Activity** for tour progress, a **widget** for the artifact of the day and the next prayer, and **App Intents and Spotlight** entities for the 227 artifacts. Visual Intelligence and Siri AI only once they support Arabic.
18. **Tactile replicas**: export STL files from Object Capture, and fit each printed replica with an NFC tag that opens its Arabic audio description ([Sensors 2025](https://www.mdpi.com/1424-8220/25/15/4811/xml)).
19. **Location-triggered spatial soundscapes** at monuments (the AlUla model), using RealityKit spatial audio and Reverb Mesh where iOS supports it.
20. An **Evaluations framework** suite for the characters (accuracy, religious sensitivity, refusals), a CMS with a content manifest, **crowd status** by broadcast Live Activity, a moderated **community Memories archive**, and **Iraqi Sign Language** video for key stops. No museum app anywhere was found doing the last one.

The skip list matters as much as the build list. NFTs drew backlash and poor returns: the Uffizi netted €70,000 from a €240,000 sale ([The Art Newspaper](https://www.theartnewspaper.com/2022/06/13/uffizi-gallery-makes-only-euro70000-from-michelangelo-nft-that-sold-for-euro240000)). Image Playground does not support Arabic and carries religious risk. Game Center leaderboards are reported to conflict with AR sessions. Paid tours, a shop and accounts would undercut a free, no-account, shrine-backed app that visitors trust.

## Conclusion

The catalogue turns the usual question around. Alqami does not need to copy anyone's headline feature. The features it is missing are the ones its peers never put in a press release: narration that keeps playing on the lock screen, a map with toilets and prayer rooms, a planner, a children's track, and a user interface in Persian and Urdu. These are cheap, they need no Apple Intelligence, and they are exactly what reviewers punish when they are absent. The shrine apps show a gap no museum app fills. Iraq's pilgrim services are fragmented, mostly Android-only, and built for a single event. A polished iOS app that carries an offline pilgrim card and links to those services, without duplicating them, would earn daily use beyond the museum visit.

Apple's 2026 platform rewards an architecture Alqami already chose: its own recogniser, its own AI router and its own offline content. The one place where that choice leaks is translation. Gemini fills the Persian, Urdu and Kurdish gap only while there is signal, so the next step is to pre-translate those languages and ship them in offline packs. Several points need checking on a device before any of the work above relies on them: Vision OCR for Arabic, SpeechAnalyzer's Arabic assets, Arabic VoiceOver, whether Gaussian splats ship on iOS 27, and whether iOS 27's LLM-provider path bypasses the Apple Intelligence language gate.
