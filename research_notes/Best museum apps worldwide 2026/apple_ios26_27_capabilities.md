# Apple iOS 26 / iOS 27 Capabilities Usable on iPhone for "Alqami" (museum/heritage AR, Karbala, Arabic-first)

Method note: Platform availability below comes mainly from Apple's own documentation metadata, read on 2026-12-02 from the machine-readable endpoint behind each doc page (`developer.apple.com/tutorials/data/documentation/<path>.json`, field `metadata.platforms[].introducedAt`). Each claim cites the human-readable doc page that matches it. "Confirmed" means Apple's docs list the platform. "Unconfirmed" means a session or third party implies it but the docs don't list it. iOS 27 shipped on 14 Sep 2026 ([Apple Newsroom](https://www.apple.com/newsroom/2026/09/major-updates-for-apples-software-platforms-are-now-available/)).

## Q1. iOS 27 ARKit object tracking with reference objects on iPhone (WWDC26 session 283)

### Takeaway
iOS 27 adds reference-object tracking to ARKit on iPhone through the existing `ARWorldTrackingConfiguration`. `detectionObjects` (an iOS 12 API) is for mostly stationary objects. The new `trackingObjects` (iOS 27.0) is for high-frame-rate tracking of moving objects. Both take `.referenceobject` files trained in Create ML from a USDZ, the same files used on visionOS. Apple gives no accuracy figures and no device list. For Alqami, artifacts with a good photoreal USDZ (replicas, display objects, models of shrine elements) could anchor content without image markers.

### Cited Findings
- Apple: "In iOS 27, we're adding support for reference objects in our ARKit APIs." Reference objects trained in Create ML are "not platform specific… supported in both iOS and visionOS apps," and are the same reference object files used on visionOS. — [WWDC26 session 283](https://developer.apple.com/videos/play/wwdc2026/283/)
- Apple: "we're releasing an ARKit API that supports the same functionality as visionOS… once you create a reference object, you can use it in both your iOS and visionOS app and get the same level of tracking quality." The session also says high-frame-rate tracking and the metric-space pose API "are now available on both visionOS and iOS." — [WWDC26 session 287](https://developer.apple.com/videos/play/wwdc2026/287/). Note the conflict: session 283 presents the metric-space correction API (`coordinateSpace(correction:)`) and `ReferenceObject.Configuration.highFrameRateTrackingEnabled` as visionOS ARKit APIs. On iOS, high frame rate is selected through `trackingObjects`.
- iOS API in session 283's sample: `ARReferenceObject(archiveURL:)` loads a `.referenceobject`. You set `configuration.detectionObjects = [stationary]` ("Low frame rate") and `configuration.trackingObjects = [moving]` ("High frame rate"), then run `ARSession`. `session(_:didAdd:)` delivers an `ARObjectAnchor`, which you attach to `AnchorEntity(anchor:)` in `ARView`. `didUpdate` gives poses plus `anchor.isTracked`, and `didRemove` handles cleanup. — [WWDC26 session 283](https://developer.apple.com/videos/play/wwdc2026/283/)
- `ARWorldTrackingConfiguration.trackingObjects`: iOS/iPadOS 27.0 — [Apple docs](https://developer.apple.com/documentation/arkit/arworldtrackingconfiguration/trackingobjects)
- `detectionObjects`: iOS 12.0. `ARReferenceObject` and `ARObjectAnchor`: iOS 12.0. These are long-standing types that now accept ML-trained reference objects. — [detectionObjects](https://developer.apple.com/documentation/arkit/arworldtrackingconfiguration/detectionobjects), [ARReferenceObject](https://developer.apple.com/documentation/arkit/arreferenceobject), [ARObjectAnchor](https://developer.apple.com/documentation/arkit/arobjectanchor)
- Training: Create ML on Mac, Object Tracking template, input is "only a USDZ model." There is a new choice between Standard and Extended training modes. Extended "increases the accuracy and robustness of tracking," is recommended together with high-frame-rate tracking, and takes "significantly longer." CLI: `xrun createml objecttracker --source X.usdz --output X.referenceobject --training-mode extended --all-angles`, which can run on a remote machine. — [WWDC26 session 283](https://developer.apple.com/videos/play/wwdc2026/283/)
- Objects without a photoreal model: you can 3D-print a marker, mount it on the object, and train on the marker. — [WWDC26 session 283](https://developer.apple.com/videos/play/wwdc2026/283/)
- Accuracy: the session gives no numbers. It only demos robustness under partial hand occlusion. — [WWDC26 session 283](https://developer.apple.com/videos/play/wwdc2026/283/)
- Third-party commentary says the iOS metric-space and HFR behavior should be benchmarked before relying on it. — [GitHub issue (third-party)](https://github.com/ka0923s-a11y/HTDT-Capture/issues/268)

### Inferences
- The session's iOS sample uses `ARView` and `ARSession`, not `RealityView` with `SpatialTrackingSession`. Alqami (RealityView-based) would likely need an `ARView` path or an ARKit session bridge for object anchors. Whether `SpatialTrackingSession` or `AnchorEntity(.object…)` on iOS supports reference objects is unconfirmed.
- Training is Mac-side and offline, so a Karbala team can produce `.referenceobject` files from existing Object Capture USDZ scans. The files can then ship as Background Assets asset packs.
- Large immovable objects (shrine doors, minbars) are probably poor candidates. Apple's demos are hand-held or tabletop objects. This is not verified.

### Gaps
- Apple publishes no minimum iPhone model for iOS object tracking. LiDAR is not stated as required or not required.
- No quantitative accuracy, maximum object count, or object-size limits were found.
- It is unclear whether `ReferenceObject.Configuration` or the coordinate-space correction API exist on iOS. The docs pages for those weren't checked, and sessions 283 and 287 disagree.

## Q2. RealityKit on iOS 26/27: component-by-component platform truth

### Takeaway
Several "headline" RealityKit components are visionOS-only per Apple's docs: `ViewAttachmentComponent`, `ManipulationComponent`, `PresentationComponent`, `ImagePresentationComponent` (spatial scenes), `EnvironmentBlendingComponent`, and `SurroundingsLight` (physical-space lighting, visionOS and macOS only). Several features many assume are visionOS-only are documented for iOS 27: Gaussian splats, cloth simulation, navigation meshes, projective textures, soft-shadow `lightSize`, `LevelOfDetailComponent`, and reverb meshes. iOS 26 adds `GestureComponent` and `MeshInstancesComponent`.

### Cited Findings (Apple docs `introducedAt`)
| API | iOS availability | Source |
|---|---|---|
| `GaussianSplatComponent` / `GaussianSplatResource` | **iOS 27.0** (also iPadOS, macOS, visionOS 27) | [component](https://developer.apple.com/documentation/realitykit/gaussiansplatcomponent), [resource](https://developer.apple.com/documentation/realitykit/gaussiansplatresource) |
| `ClothSimulationComponent`, `ClothBodyComponent` | **iOS 27.0** (no macOS) | [sim](https://developer.apple.com/documentation/realitykit/clothsimulationcomponent), [body](https://developer.apple.com/documentation/realitykit/clothbodycomponent) |
| `NavigationMeshResource`, `NavigationComponent` | **iOS 27.0** | [mesh](https://developer.apple.com/documentation/realitykit/navigationmeshresource), [component](https://developer.apple.com/documentation/realitykit/navigationcomponent) |
| `SpotLightComponent.ProjectiveTexture` | **iOS 27.0** | [doc](https://developer.apple.com/documentation/realitykit/spotlightcomponent/projectivetexture) |
| `SpotLightComponent.Shadow.lightSize` (soft shadows) | **iOS 27.0** | [doc](https://developer.apple.com/documentation/realitykit/spotlightcomponent/shadow/lightsize) |
| `LevelOfDetailComponent` | **iOS 27.0** | [doc](https://developer.apple.com/documentation/realitykit/levelofdetailcomponent) |
| `ReverbMeshResource` | iOS 27.0 (the session says it "can only truly be experienced on an Apple Vision Pro" and works only in immersive spaces) | [doc](https://developer.apple.com/documentation/realitykit/reverbmeshresource), [WWDC26 279](https://developer.apple.com/videos/play/wwdc2026/279/) |
| `SpotLightComponent.SurroundingsLight`, `PointLightComponent.SurroundingsLight` (physical-space lighting) | **Not iOS**: macOS 27 and visionOS 27 only | [spot](https://developer.apple.com/documentation/realitykit/spotlightcomponent/surroundingslight), [point](https://developer.apple.com/documentation/realitykit/pointlightcomponent/surroundingslight) |
| `GestureComponent` | **iOS 26.0** | [doc](https://developer.apple.com/documentation/realitykit/gesturecomponent) |
| `MeshInstancesComponent` (GPU instancing) | **iOS 26.0** | [doc](https://developer.apple.com/documentation/realitykit/meshinstancescomponent) |
| `ManipulationComponent` | **visionOS 26 only** | [doc](https://developer.apple.com/documentation/realitykit/manipulationcomponent) |
| `ViewAttachmentComponent` | **visionOS only** | [doc](https://developer.apple.com/documentation/realitykit/viewattachmentcomponent) |
| `PresentationComponent` | **visionOS 26 only** | [doc](https://developer.apple.com/documentation/realitykit/presentationcomponent) |
| `ImagePresentationComponent` (spatial scenes from 2D photos) | **visionOS 26 only** | [doc](https://developer.apple.com/documentation/realitykit/imagepresentationcomponent) |
| `EnvironmentBlendingComponent` | **visionOS 26 only** | [doc](https://developer.apple.com/documentation/realitykit/environmentblendingcomponent) |
| `RealityView` | iOS 18.0 | [doc](https://developer.apple.com/documentation/realitykit/realityview) |
| `RealityViewCameraContent` (iOS camera content, `.camera`) | iOS 18.0 | [doc](https://developer.apple.com/documentation/realitykit/realityviewcameracontent), [camera](https://developer.apple.com/documentation/realitykit/realityviewcameracontent/camera) |
| `SpatialTrackingSession` | iOS 18.0 | [doc](https://developer.apple.com/documentation/realitykit/spatialtrackingsession) |
| `BillboardComponent`, `ImageBasedLightComponent`, `VideoPlayerComponent` | iOS 18.0 | [billboard](https://developer.apple.com/documentation/realitykit/billboardcomponent), [IBL](https://developer.apple.com/documentation/realitykit/imagebasedlightcomponent), [video](https://developer.apple.com/documentation/realitykit/videoplayercomponent) |
| `AccessibilityComponent` (VoiceOver on entities) | iOS 17.0 | [doc](https://developer.apple.com/documentation/realitykit/accessibilitycomponent) |

- WWDC26 279 API details: soft shadows via `SpotLightComponent.Shadow` `lightSize` (meters) plus `.medium`/`.high` quality. Splats via `GaussianSplatResource.BufferResource(count:position:scale:rotation:opacity:sphericalHarmonics:)`, and the API "does not assume a specific file format," so you bring your own PLY/SPZ loader. Navigation via `NavigationController(entity:).computePath(from:to:)`. LOD via `LevelOfDetailComponent.addByCameraDistance` / `addByScreenArea`. Thermal guidance via `ProcessInfo.thermalState`. Lightmaps are baked in Reality Composer Pro 3. Physical-space lighting is "only supported for spotlights and point lights." — [WWDC26 session 279](https://developer.apple.com/videos/play/wwdc2026/279/)
- The splat demo ran on Vision Pro, and the sample is titled "Gaussian splats on visionOS," although the docs list iOS 27. — [WWDC26 279](https://developer.apple.com/videos/play/wwdc2026/279/)
- In WWDC25, `ManipulationComponent` was presented for 6DOF grab and rotate (`releaseBehavior = .stay`) and `ViewAttachmentComponent` for attaching SwiftUI to entities without declaring them in the RealityView initializer. Both were presented in a visionOS context. — [WWDC25 session 287](https://developer.apple.com/videos/play/wwdc2025/287/); [Apple forums WWDC25 Group Lab summary](https://developer.apple.com/forums/thread/791456)
- Reality Composer Pro 3 (WWDC26) adds an Assistant, Animation Graph, Script Graph, Navigation Meshes, subsurface scattering in Shader Graph, Behavior Trees, and Compute Graphs. Session 287 says nothing specific about which of these apply to iOS. — [WWDC26 session 287](https://developer.apple.com/videos/play/wwdc2026/287/)
- Known RealityView camera bugs on iOS 26:
  - A RealityView presented in a `fullScreenCover`/sheet shows no camera feed but works when shown directly. — [Apple forums 786543](https://developer.apple.com/forums/thread/786543)
  - After an earlier RealityView, later ones never show the camera feed (FB22536529, April 2026, no confirmed fix found). — search snippet of [Apple forums](https://developer.apple.com/forums/thread/786645)
  - Switching `.spatialTracking` to `.virtual` keeps the camera orientation; `content.camera.resetOrientation()` is suggested. — [Apple forums 829083](https://developer.apple.com/forums/thread/829083)
  - `captureHighResolutionFrame` reported broken on iOS 26. — [Apple forums 801508](https://developer.apple.com/forums/thread/801508)

### Inferences
- For Alqami on iPhone: use `GestureComponent` (iOS 26) or custom gestures instead of `ManipulationComponent`. Use RealityView `attachments`, or SwiftUI overlays projected to screen, instead of `ViewAttachmentComponent` (`RealityView` attachments availability on iOS was not checked).
- Spatial-scene photo conversion (`ImagePresentationComponent`) can't be used on iPhone. Apple has no iOS spatial-scene API that I could confirm.
- With an iOS 27 minimum or `if #available(iOS 27, *)`, Alqami could:
  - render native Gaussian-splat scans of Karbala sites (this replaces custom splat shaders)
  - animate cloth for flags and banners with `ClothSimulationComponent`
  - guide virtual figures along navigation meshes
  - project stained-glass or mashrabiya light patterns via `ProjectiveTexture`
  - use LOD for heavy monument models
- Physical-room relighting (`SurroundingsLight`) is not available on iPhone, so the session-283 flashlight relight demo can't be reproduced on iOS.
- Keep a single long-lived RealityView or AR session and avoid modal presentation of camera RealityViews, given the black-camera reports.

### Gaps
- No Apple engineer confirmation of a fix for the multiple-RealityView black-camera bug.
- Splat performance on iPhone (splat counts, A-series requirements) is unknown.
- Physical-space lighting on iOS is not documented. The docs omit iOS, so treat it as unavailable.

## Q3. Foundation Models: Arabic, tool calling, guided generation

### Takeaway
Foundation Models is iOS 26.0+ (`SystemLanguageModel`, `Tool`, `@Generable`). iOS 27 adds `PrivateCloudComputeLanguageModel`, a `LanguageModel` protocol for third-party models, image input, `OCRTool`/`BarcodeReaderTool`, and Dynamic Profiles. Arabic is not an Apple Intelligence language in iOS 27, so the on-device Apple model is not a reliable Arabic text generator for Alqami today. The new `LanguageModel` protocol lets other providers' models sit behind the same session API.

### Cited Findings
- `SystemLanguageModel`, `supportedLanguages`, `Tool`, and `Generable` are iOS 26.0. `PrivateCloudComputeLanguageModel` and `LanguageModel` are iOS 27.0. — [SystemLanguageModel](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel), [supportedLanguages](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel/supportedlanguages), [Tool](https://developer.apple.com/documentation/foundationmodels/tool), [Generable](https://developer.apple.com/documentation/foundationmodels/generable), [PCC model](https://developer.apple.com/documentation/foundationmodels/privatecloudcomputelanguagemodel), [LanguageModel](https://developer.apple.com/documentation/foundationmodels/languagemodel)
- iOS 27 (WWDC26 session 241):
  - New on-device model "rebuilt from the ground up," better at tool calling, with on-device context `contextSize` of 8192 and token counting from iOS 26.4.
  - Image input via `Attachment(UIImage)` in prompts.
  - New system tools `OCRTool` and `BarcodeReaderTool` (backed by Vision), plus a Spotlight-powered local RAG search tool.
  - PCC model: 32K context, reasoning levels, requires an entitlement, free for developers with under 2M first-time downloads, and per-user daily allowance.
  - `DynamicProfile` for switching instructions, tools, and model.
  - Anthropic and Google publish Swift packages conforming to `LanguageModel`, and the framework is being open-sourced.
  - The session makes no mention of Arabic or other languages.

  — [WWDC26 session 241](https://developer.apple.com/videos/play/wwdc2026/241/)
- iOS 27 Apple Intelligence languages: English, Danish, Dutch, French, German, Italian, Norwegian, Portuguese, Spanish, Swedish, Turkish, Vietnamese, Chinese (simplified and traditional), Japanese, and Korean. Arabic is not listed. Siri AI is an English beta first. — [Apple Newsroom, Sep 2026](https://www.apple.com/newsroom/2026/09/major-updates-for-apples-software-platforms-are-now-available/); [iOS 27 Feature Availability](https://www.apple.com/ios/feature-availability/)
- In iOS 26, Arabic support was limited to keyboard features (Arabizi, bilingual Arabic–English keyboard), not model features. — search snippet referencing [WWDC25](https://developer.apple.com/videos/play/wwdc2025/222/)

### Inferences
- Alqami should gate Foundation Models with `SystemLanguageModel.default.availability` and `supportsLocale(_:)`, and use it for English, Turkish, and other supported-language guides. For Arabic, use curated content or a third-party `LanguageModel` (iOS 27).
- Guided generation (`@Generable` structs) and tools work well for structured outputs such as tour plans and quiz items in supported languages.
- Apple Intelligence also requires an eligible device. Regional availability in Iraq was not found. The feature-availability tables are by language, not country.

### Gaps
- I found no official runtime list of `supportedLanguages` values for iOS 27. Arabic absence is inferred from the Apple Intelligence language list.
- The PCC entitlement name and daily limits were not stated.

## Q4. Translation framework and Speech (SpeechAnalyzer) language support

### Takeaway
The Translation framework (`TranslationSession` iOS 18, `.translationPresentation` iOS 17.4) works on iPhone. Arabic is supported in iOS 27 system translation. Persian, Urdu, and Kurdish are not in any iOS 27 translation list, so Iranian, Pakistani, and Kurdish pilgrims would need a third-party solution. Arabic is in Apple's dictation, on-device speech, and Siri speech lists. `SpeechAnalyzer` and `SpeechTranscriber` are iOS 26, but I couldn't confirm that Arabic is among `SpeechTranscriber.supportedLocales`.

### Cited Findings
- `Translation` framework: iOS 17.4. `TranslationSession`: iOS 18.0. `LanguageAvailability` (status checks): iOS 18.0. — [Translation](https://developer.apple.com/documentation/translation), [TranslationSession](https://developer.apple.com/documentation/translation/translationsession), [LanguageAvailability](https://developer.apple.com/documentation/translation/languageavailability)
- iOS 27 language lists ([Feature Availability](https://www.apple.com/ios/feature-availability/)):
  - System-wide translation: Arabic, Danish, Dutch, English (UK/US), Finnish, French, German, Hebrew, Hindi, Indonesian, Italian, Japanese, Korean, Malay, Mandarin (mainland/Taiwan), Norwegian Bokmål, Polish, Portuguese (Brazil), Russian, Spanish, Swedish, Thai, Turkish, Ukrainian, and Vietnamese.
  - Translate app: the same set, minus some (Arabic, Hindi, Turkish included).
  - Persian, Urdu, and Kurdish appear only in keyboard or system-language sections, not in translation.
- iOS 27 Live Translation (Messages, FaceTime, AirPods) does not include Arabic. — [Feature Availability](https://www.apple.com/ios/feature-availability/)
- Dictation includes Arabic (Saudi Arabia, UAE), and on-device dictation includes Arabic. Arabic is also listed for on-device Siri speech processing and for audio message transcription. — [Feature Availability](https://www.apple.com/ios/feature-availability/)
- `SpeechAnalyzer`, `SpeechTranscriber`, and `DictationTranscriber`: iOS 26.0. — [SpeechAnalyzer](https://developer.apple.com/documentation/speech/speechanalyzer), [SpeechTranscriber](https://developer.apple.com/documentation/speech/speechtranscriber), [DictationTranscriber](https://developer.apple.com/documentation/speech/dictationtranscriber)

### Inferences
- An Arabic-first app gets Arabic↔English/Turkish/Hindi/Indonesian/Malay/Russian on-device translation for free via `TranslationSession`. That covers a large part of Karbala's foreign visitors, but not Iranians (Persian) or Pakistanis/Indians speaking Urdu. Pre-translated content or server MT is needed for those.
- For Arabic voice queries, `DictationTranscriber` is a safer bet than `SpeechTranscriber` if the latter lacks Arabic. This needs a runtime check via `supportedLocales` and `AssetInventory`.

### Gaps
- `SpeechTranscriber.supportedLocales` content for Arabic was not found in any source. Verify on a device.
- Iraqi Arabic dialect handling (ar-IQ) is not documented.

## Q5. Visual Intelligence, App Intents entities, Spotlight

### Takeaway
Visual Intelligence (iOS 26.0) lets an app supply results when a user points the camera at something or screenshots it. The app does this through an `IntentValueQuery` (App Intents, iOS 26) that receives a `SemanticContentDescriptor`. `IndexedEntity` (iOS 18) puts App Entities into Spotlight. `AssistantEntity` exposes entities to Apple Intelligence. However, the Visual Intelligence system feature is not offered in Arabic.

### Cited Findings
- `VisualIntelligence` framework: iOS 26.0. `SemanticContentDescriptor`: iOS 26.0. — [Visual Intelligence](https://developer.apple.com/documentation/visualintelligence), [SemanticContentDescriptor](https://developer.apple.com/documentation/visualintelligence/semanticcontentdescriptor)
- `IntentValueQuery`: iOS 26.0. `IndexedEntity`: iOS 18.0. `AssistantEntity` ("An app entity that Apple Intelligence can discover"): iOS 18.0. — [IntentValueQuery](https://developer.apple.com/documentation/appintents/intentvaluequery), [IndexedEntity](https://developer.apple.com/documentation/appintents/indexedentity), [AssistantEntity](https://developer.apple.com/documentation/appintents/assistantentity)
- iOS 27 Visual Intelligence feature languages exclude Arabic. — [Feature Availability](https://www.apple.com/ios/feature-availability/)
- Vision additions for iOS 26: `RecognizeDocumentsRequest` (structured document/table OCR) and `DetectLensSmudgeRequest`. — [RecognizeDocumentsRequest](https://developer.apple.com/documentation/vision/recognizedocumentsrequest), [DetectLensSmudgeRequest](https://developer.apple.com/documentation/vision/detectlenssmudgerequest)

### Inferences
- Alqami could register exhibits and monuments as `IndexedEntity`/`AppEntity` objects for Spotlight and Siri. It could also answer Visual Intelligence camera lookups (a user points at a dome or plaque and gets Alqami results). Reach is limited to users whose device language is a supported Visual Intelligence language.
- `DetectLensSmudgeRequest` can warn visitors before AR or photo capture in dusty outdoor conditions.

### Gaps
- No WWDC session page was fetched for the exact Visual Intelligence integration flow. The `IntentValueQuery` + `SemanticContentDescriptor` linkage comes from doc presence, not a fetched guide.

## Q6. Background Assets, App Clips, Live Activities broadcast

### Takeaway
iOS 26 adds Apple-hosted "Managed Background Assets" via `AssetPackManager` and `AssetPack`: up to 200 GB total and 100 packs per app. This suits the heavy USDZ, splat, and reference-object content. App Clips can be 100 MB uncompressed on iOS 17+ for digital invocations, or 15 MB for physical (QR/NFC) invocations unless you use the demo link. Broadcast push for Live Activities (iOS 18) updates every subscriber through one APNs channel message.

### Cited Findings
- `AssetPackManager` and `AssetPack` ("An archive of assets that the system downloads together"): iOS 26.0. The Background Assets framework itself is iOS 16. — [AssetPackManager](https://developer.apple.com/documentation/backgroundassets/assetpackmanager), [AssetPack](https://developer.apple.com/documentation/backgroundassets/assetpack), [Background Assets](https://developer.apple.com/documentation/backgroundassets)
- Apple-hosted asset packs are limited to a 200 GB total per app record and 100 packs per app. A forum post cites 200 packs, which conflicts with Apple's help page. — [App Store Connect Help: asset pack size limits](https://developer.apple.com/help/app-store-connect/reference/app-uploads/apple-hosted-asset-pack-size-limits); [forum 827100](https://developer.apple.com/forums/thread/827100); [WWDC25 session 325](https://developer.apple.com/videos/play/wwdc2025/325)
- App Clip: on iOS 17+, the uncompressed App Clip can be up to 100 MB if it supports only digital invocations and doesn't support iOS 16. Physical invocations are limited to 15 MB, except via the App Store Connect demo link. WWDC23 originally announced 50 MB, which conflicts with the current docs, and the docs take precedence. — [Apple doc: choosing functionality for your App Clip](https://developer.apple.com/documentation/appclip/choosing-the-right-functionality-for-your-app-clip); [App Store Connect max build sizes](https://developer.apple.com/help/app-store-connect/reference/maximum-build-file-sizes/); [WWDC23 10178](https://developer.apple.com/videos/play/wwdc2023/10178/)
- Live Activities broadcast:
  - Available from iOS 18, using `PushType.channel(_:)` in `Activity.request(…pushType:)`.
  - Channels are created through APNs channel-management requests.
  - The capability is enabled on developer.apple.com.
  - One request can update "thousands" of Live Activities with no per-device token storage.
  - Forum reports note delivery gaps.

  — [Setting up broadcast push](https://developer.apple.com/documentation/usernotifications/setting-up-broadcast-push-notifications); [Sending broadcast requests](https://developer.apple.com/documentation/usernotifications/sending-broadcast-push-notification-requests-to-apns); [PushType](https://developer.apple.com/documentation/activitykit/pushtype); [WWDC24 10069](https://developer.apple.com/videos/play/wwdc2024/10069/); [forum 792916](https://developer.apple.com/forums/thread/792916)

### Inferences
- Shrine crowd levels, prayer times, or ziyarat procession updates (for example during Arbaeen) could go out as one broadcast channel per event. This avoids storing millions of tokens.
- An App Clip invoked from an NFC/QR plaque at a site must stay under 15 MB, or use the demo link, which allows up to 100 MB. Heavy 3D content should stream as asset packs.

### Gaps
- The App Clip 100 MB limit's interaction with physical App Clip Codes in iOS 26/27 was not re-verified for changes.

## Q7. Accessibility: Assistive Access, Accessibility Nutrition Labels, Guided Access

### Takeaway
iOS 26 adds a SwiftUI `AssistiveAccess` scene, so apps can supply a simplified UI when Assistive Access is on. `accessibilityAssistiveAccessEnabled` (iOS 18) detects the mode. Accessibility Nutrition Labels appear on App Store pages for iOS 26+ devices and can be managed through the App Store Connect API. Guided Access customization uses long-standing UIKit APIs (`UIGuidedAccessRestrictionDelegate`, iOS 7). That suits museum kiosk iPads and iPhones.

### Cited Findings
- `AssistiveAccess` scene: iOS 26.0, "A scene that presents an interface appropriate for Assistive Access on iOS and iPadOS." — [Apple docs](https://developer.apple.com/documentation/swiftui/assistiveaccess)
- `EnvironmentValues.accessibilityAssistiveAccessEnabled`: iOS 18.0. — [Apple docs](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityassistiveaccessenabled)
- `AccessibilitySettings` (deep-link to settings): iOS 14.0. — [Apple docs](https://developer.apple.com/documentation/accessibility/accessibilitysettings)
- `UIGuidedAccessRestrictionDelegate` (custom Guided Access restrictions): iOS 7.0. — [Apple docs](https://developer.apple.com/documentation/uikit/uiguidedaccessrestrictiondelegate)
- RealityKit `AccessibilityComponent` (VoiceOver labels for 3D entities): iOS 17.0. — [Apple docs](https://developer.apple.com/documentation/realitykit/accessibilitycomponent)
- Accessibility Nutrition Labels:
  - Shown on devices running iOS 26 and the other 26-series OSes or later.
  - Answered per device, against Apple-defined criteria for each feature (VoiceOver, Voice Control, Larger Text, Dark Interface, Differentiate Without Color, Sufficient Contrast, Reduced Motion, Captions, Audio Descriptions).
  - Manageable via the App Store Connect API.

  — [App Store Connect Help overview](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels); [manage labels](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/manage-accessibility-nutrition-labels); [WWDC25 session 224](https://developer.apple.com/videos/play/wwdc2025/224). The specific feature list is from my knowledge of session 224, which I did not re-fetch.

### Other frameworks confirmed on iPhone (for completeness)
- `ShazamKit` `SHSession` (iOS 15): could recognize recorded recitations or audio guides from a custom catalog. — [doc](https://developer.apple.com/documentation/shazamkit/shsession)
- `RoomPlan` `RoomCaptureSession` (iOS 16, iOS/iPadOS/Catalyst only). One forum thread reports a bug on the latest OS. — [doc](https://developer.apple.com/documentation/roomplan/roomcapturesession); [forum 820033](https://developer.apple.com/forums/thread/820033)
- Object Capture: `ObjectCaptureSession` (iOS 17) and on-device `PhotogrammetrySession` (iOS 17). These are the source of USDZ files for Create ML reference objects. — [ObjectCaptureSession](https://developer.apple.com/documentation/realitykit/objectcapturesession), [PhotogrammetrySession](https://developer.apple.com/documentation/realitykit/photogrammetrysession)
- Vision `CalculateImageAestheticsScoresRequest` (iOS 18) can pick the best visitor photo. — [doc](https://developer.apple.com/documentation/vision/calculateimageaestheticsscoresrequest)

### Inferences
- Alqami could add an `AssistiveAccess` scene, for example a big-button "Visit / Listen / Pray times" flow, for elderly pilgrims.
- Alqami could set `AccessibilityComponent` on AR artifacts so VoiceOver users hear Arabic descriptions.
- Alqami could publish Nutrition Labels, which are a visible differentiator on the App Store.

### Gaps
- No iOS 27-specific accessibility API additions were researched. The WWDC26 accessibility sessions weren't fetched.
- The `PassKit`, `WidgetKit`, and `Core ML` iOS 26/27 changes were not researched within the tool budget. Treat them as uncovered.
