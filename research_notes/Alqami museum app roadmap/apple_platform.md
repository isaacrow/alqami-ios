# Apple platform capabilities for a native museum AR app (iOS 26 / visionOS 26, plus WWDC26 / iOS 27 and visionOS 27)

Context note: today is 2026-12-01. WWDC26 (June 2026) has happened and iOS 27 / visionOS 27 have shipped (an Apple newsroom page refers to iOS 27.2). The brief asks about iOS 26, but several of the most useful features (Gaussian splats in RealityKit, iOS object tracking that matches visionOS, image input for Foundation Models) arrived with the 2026 releases, so they are covered below and labelled by release. Items marked "(not re-verified this session)" come from known Apple documentation URLs that I did not fetch in this pass. Treat them as lower confidence.

## 1. RealityKit / ARKit on iOS 26–27: RealityView vs ARView, tracking, new components, splats, object tracking

### Takeaway
RealityView with `content.camera = .spatialTracking` plus `SpatialTrackingSession` is Apple's forward path on iOS. ARView still works, and Apple has not deprecated it in anything I found, but RealityView on iOS has open, unresolved black-camera bugs when more than one RealityView sits in a navigation flow. For a museum app the big 2026 additions are RealityKit Gaussian splat rendering (`GaussianSplatComponent`), an iOS ARKit object-tracking API that matches visionOS (one reference object works on both), physical-space lighting, navigation meshes, and cloth. Splat availability on iOS is unconfirmed.

### Cited Findings
**RealityView and the black-camera bugs (directly relevant to Alqami's recent "black AR camera" fixes)**
- In a forum thread, a parent RealityView uses `content.camera = .virtual`. A child view presented via `.fullScreenCover` uses a RealityView with `content.camera = .spatialTracking`, and it shows only black. Presenting the child directly works. — [Apple Developer Forums 786543](https://developer.apple.com/forums/thread/786543)
- Same thread, March 2026: the same failure happens when pushing in a `NavigationStack`. Filed as FB22537390 (NavigationStack: feed never appears) and FB22536529 (if/else variant: tapping the screen sometimes brings the feed back). The poster also reports problems with the camera not turning off and with `FloorAnchor`. — [Forums 786543](https://developer.apple.com/forums/thread/786543)
- Apple engineer reply (April 2026): a fix "may involve system software changes", and Apple asked for Feedback reports with sample projects. No workaround is confirmed. — [Forums 786543](https://developer.apple.com/forums/thread/786543)
- Related reports:
  - Once one RealityView has run earlier in a flow, later spatial-tracking RealityViews, or an ARView wrapped for SwiftUI, may never show the camera feed.
  - A RoomPlan session followed by RealityKit gives a black screen.
  - Setting `GKLocalPlayer.local.authenticateHandler` (Game Center sign-in) breaks RealityView world tracking. The bug came back after being marked fixed.
  - Sources: [Forums 786543](https://developer.apple.com/forums/thread/786543); [Game Center breaks RealityView world tracking](https://developer.apple.com/forums/thread/761705); [ARKit forum tag](https://developer.apple.com/forums/tags/arkit)
- `captureHighResolutionFrame` from a RealityKit session is reported broken on iOS 26. — [Forums 801508](https://developer.apple.com/forums/thread/801508)
- Getting `ARMeshAnchor` (LiDAR mesh) data from a RealityView is a known developer pain point. — [Forums 773741](https://developer.apple.com/forums/thread/773741)
- Switching a RealityView between virtual and spatial tracking modes keeps the camera transform (reported issue). — [Forums 829083](https://developer.apple.com/forums/thread/829083)

**WWDC25 (iOS 26 / visionOS 26) RealityKit additions**
- `ManipulationComponent`: one configuration call adds the input target, collision, hover effect and manipulation components, so users can pick up and rotate entities. Released objects snap back unless you set `releaseBehavior`. — [WWDC25 session 287 "What's new in RealityKit"](https://developer.apple.com/videos/play/wwdc2025/287)
- The same session also covers `EnvironmentBlendingComponent` (real-world occlusion of virtual content), `MeshInstancesComponent`, and a new SceneUnderstanding API. — [WWDC25 287](https://developer.apple.com/videos/play/wwdc2025/287)
- `ImagePresentationComponent` turns 2D photos and spatial content into 3D spatial scenes. Code checks `availableViewingModes.contains(.spatialStereo)`. The related Spatial3DImage APIs and the "Presenting images in RealityKit" sample are the starting point. This was described for visionOS 26. — [What's new in visionOS 26](https://developer.apple.com/wwdc25/guides/visionos/); [Forums: Spatial Scene API for iOS Apps](https://developer.apple.com/forums/thread/787237)

**WWDC26 (iOS 27 / visionOS 27) RealityKit additions** (all from [WWDC26 session 279 "Explore advances in RealityKit"](https://developer.apple.com/videos/play/wwdc2026/279))
- RealityKit is pitched as "build once" across visionOS, iOS, iPadOS, macOS and tvOS. The session gives no per-API availability.
- **3D Gaussian splats.** You fill `GaussianSplatResource.BufferResource(count:position:scale:rotation:opacity:sphericalHarmonics:)`, then attach `GaussianSplatComponent(GaussianSplatResource(...))`. No file format is assumed, so the app parses .ply/.spz itself. The demo ran on Vision Pro, and the sample is "Gaussian splats on visionOS".
- **Physical space lighting.** `SpotLightComponent.SurroundingsLight()` makes virtual lights light up real surfaces. Spot and point lights only.
- **Projective textures.** `SpotLightComponent.ProjectiveTexture(texture:)` projects a texture from a spotlight (stained-glass and caustics examples).
- **Soft shadows.** Set `lightSize` and `quality`. Baked lightmaps come from the Reality Composer Pro 3 light baker.
- **Navigation meshes.** `NavigationMeshResource`, `NavigationComponent` and `NavigationController.computePath`. Useful for guide characters walking a gallery.
- **Cloth simulation.** `ClothBodyComponent`, `ClothColliderComponent` and `ClothSimulationComponent`.
- **Level of detail.** `LevelOfDetailComponent.addByCameraDistance` / `addByScreenArea`, plus guidance to lower quality when `thermalStateDidChange` reports `.serious` or `.critical`.
- **Reverb meshes.** `ReverbMeshResource` / `ReverbComponent`. Immersive spaces on Vision Pro only.
- The visionOS 27 guide says RealityKit "now renders 3D Gaussian Splats" for photorealistic scans of real objects, but gives no iOS statement. A search snippet quotes an attendee saying the docs list iOS but Xcode doesn't expose the symbols. That is unverified. — [What's new in visionOS 27](https://developer.apple.com/wwdc26/guides/visionos/)

**Object tracking on iOS vs visionOS**
- Before 2026, iOS had only `ARObjectScanningConfiguration` / `ARReferenceObject` detection (what Alqami uses). Create ML–trained `.referenceobject` tracking was visionOS-only. (General knowledge, consistent with the WWDC26 framing that iOS is "new".)
- WWDC26 adds high-frame-rate tracking, extended Create ML training (more robust for objects held in the hand) and a metric-space pose API. The guide says these "are available on both visionOS and iOS". A new iOS ARKit API matches visionOS object tracking, and existing reference objects work on both platforms without retraining. — [What's new in visionOS 27](https://developer.apple.com/wwdc26/guides/visionos/); [WWDC26 session 283 "Explore enhancements to visionOS object tracking"](https://developer.apple.com/videos/play/wwdc2026/283); [WWDC26 session 287](https://developer.apple.com/videos/play/wwdc2026/287)
- Docs: [Implementing object tracking in your app](https://developer.apple.com/documentation/visionOS/implementing-object-tracking-in-your-app)
- Spatial accessories (IR LEDs plus IMU, tracked at up to 90 Hz) are Vision Pro only. — [visionOS 27 guide](https://developer.apple.com/wwdc26/guides/visionos/)

**Authoring**
- Reality Composer Pro 3 adds:
  - An AI asset generator ("Reality Composer Pro Assistant")
  - Script Graph (visual scripting)
  - Animation Graph
  - Navigation meshes
  - Shader Graph with subsurface scattering, hair and portal looks
- It targets both visionOS and iOS. — [WWDC26 287](https://developer.apple.com/videos/play/wwdc2026/287); [WWDC26 393](https://developer.apple.com/videos/play/wwdc2026/393)

### Inferences
- Alqami's ARView path is still the lowest-risk choice for life-size placement and `ARReferenceObject` detection on iOS 26. If it moves to RealityView, it should avoid stacking several RealityViews in one NavigationStack or fullScreenCover flow, given FB22537390 / FB22536529. Keep one long-lived RealityView and swap content in and out instead.
- The iOS 27 object-tracking API is a natural upgrade from `ARReferenceObject`. Train once in Create ML from a USDZ (Alqami already has Object Capture models) and use the same model on iPhone and Vision Pro. The minimum would become iOS 27.
- `GaussianSplatComponent` would let SHARP or photogrammetry splats render natively in place of MetalSplatter, but only once iOS symbol availability is confirmed in the Xcode 27 SDK.
- `EnvironmentBlendingComponent` and `SurroundingsLight` could make artifacts look properly lit and occluded inside real galleries.

### Gaps
- I could not confirm whether `GaussianSplatComponent` is available on iOS 27 (docs page 404'd, and the session gives no platform).
- I could not find the exact symbol name of the new iOS ARKit object-tracking API or its device requirements (A-series chip, LiDAR or not).
- I found no Apple statement deprecating ARView.
- `SpatialTrackingSession` (WWDC24, iOS 18) details were not re-verified this session.

## 2. SHARP, Gaussian splatting and "Spatial Scenes" from photos

### Takeaway
Apple's SHARP (December 2025) is a real, open-source single-image → metric 3D Gaussian splat model (GitHub apple/ml-sharp, Hugging Face apple/Sharp), with community Core ML ports. Its license (apple-amlr) needs legal review before commercial use. The iOS 26 Photos "Spatial Scenes" feature is a system feature. On visionOS the developer route is `ImagePresentationComponent` / Spatial3DImage. I found no confirmed public iOS API to generate spatial scenes.

### Cited Findings
- SHARP predicts 3D Gaussian parameters from one image in a single forward pass, in under a second on a standard GPU. The output is metric (absolute scale) and renders in real time for nearby viewpoints. CLI: `sharp predict -i ... -o ...` outputs 3DGS .ply. It runs on CPU, MPS or CUDA, and video rendering needs CUDA. — [github.com/apple/ml-sharp](https://github.com/apple/ml-sharp); [Hugging Face apple/Sharp](https://huggingface.co/apple/Sharp)
- The paper is "Sharp Monocular View Synthesis in Less Than a Second" (arXiv:2512.10685). — [9to5Mac](https://9to5mac.com/2025/12/17/apple-sharp-ai-model-turns-2d-photos-into-3d-views/)
- License: the model card lists apple-amlr. Code and model have separate LICENSE / LICENSE_MODEL files. — [Hugging Face apple/Sharp](https://huggingface.co/apple/Sharp)
- A community Core ML conversion exists for macOS/iOS. It reports about 1.9 s inference on an M4 Max. — [pearsonkyle/Sharp-coreml](https://huggingface.co/pearsonkyle/Sharp-coreml/blob/main/README.md)
- Limitation: SHARP renders nearby viewpoints well and does not hallucinate unseen sides. — [9to5Mac](https://9to5mac.com/2025/12/17/apple-sharp-ai-model-turns-2d-photos-into-3d-views/)
- Spatial Scenes appeared in Photos in iOS 26 beta 1. Developers asked about an iOS API, and the visionOS route is `ImagePresentationComponent` / Spatial3DImage. — [Forums 787237](https://developer.apple.com/forums/thread/787237); [visionOS 26 guide](https://developer.apple.com/wwdc25/guides/visionos/)

### Inferences
- A practical path for Alqami: run SHARP server-side or on a Mac on archival photos of artifacts and lost sites, ship the .ply/.spz files, and render them with MetalSplatter on iOS 26. Move to `GaussianSplatComponent` if it is confirmed on iOS 27.
- SHARP output only holds up for small camera moves. Present it as a "window into the photo", not a walk-around artifact. Walk-around artifacts should stay Object Capture meshes or multi-view splats.

### Gaps
- I did not verify MetalSplatter's current status or features this session.
- I found no public iOS API for Photos-style spatial scene generation.
- I did not determine whether the apple-amlr license permits commercial use.

## 3. Foundation Models, Image Playground, Visual Intelligence, App Intents / Siri

### Takeaway
The on-device model (about 3B parameters) has a hard 4096-token context window per session. It supports guided generation (`@Generable`) and tool calling, and Apple advises 3–5 tools at most. **Arabic is not a supported Apple Intelligence language** (16 languages as of late 2026), and the framework is gated on the device language. That is a major constraint for an Arabic-heritage museum app. WWDC26 added image input, Vision tools, a `LanguageModel` protocol that lets cloud models (Claude, Gemini) plug into the same API, and free Private Cloud Compute access for small developers.

### Cited Findings
**Context window and how tokens are counted**
- The context window is 4096 tokens per session. It counts instructions, prompts, tool schemas with their inputs and outputs, `Generable` schemas and responses. — [TN3193](https://developer.apple.com/tutorials/data/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window.md); [Managing the context window](https://developer.apple.com/documentation/foundationmodels/managing-the-context-window.md)
- Overflow throws `.exceededContextWindowSize`, and one developer reports it firing below 4096 tokens. There is no token-count API; use the Foundation Models Instrument. — [Forums 788847](https://developer.apple.com/forums/thread/788847); [Forums 800238](https://developer.apple.com/forums/thread/800238)

**Tools and guided generation**
- Keep tool and `@Guide` descriptions short and offer at most 3–5 tools. — [TN3193](https://developer.apple.com/tutorials/data/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window.md)
- `@Generable` gives "strong guarantees" that output matches the type. A forum lab summary says tool-call arguments may not always validate. — [Forums 833642](https://developer.apple.com/forums/thread/833642); [WWDC25 286](https://developer.apple.com/videos/play/wwdc2025/286/)

**Languages**
- Apple Intelligence supports 16 languages: Chinese (Simplified and Traditional), Danish, Dutch, English, French, German, Italian, Japanese, Korean, Norwegian, Portuguese, Spanish, Swedish, Turkish and Vietnamese. Arabic and Hindi are absent. — [MacObserver](https://www.macobserver.com/news/apple-intelligence-english-only-features-16-languages/); [Apple Support 121115](https://support.apple.com/121115)
- iOS 26.1 added 8 languages, and none of them is Arabic. — [9to5Mac](https://9to5mac.com/2025/11/11/ios-26-1-brings-apple-intelligence-to-these-eight-new-languages/)
- A developer reports Foundation Models is unavailable unless the device's system language is supported, and asks for a per-app override. — [Forums 805378](https://developer.apple.com/forums/thread/805378)

**WWDC26 Foundation Models additions**
- Image input (multimodal prompts).
- Vision framework tools (OCR, barcode) the model can call on-device.
- Dynamic Profiles (swap model, tools and instructions mid-session).
- A `LanguageModel` protocol so any provider (Claude, Gemini, others) plugs in.
- Private Cloud Compute: the next-generation Apple model, free for Small Business Program apps with under 2M first-time downloads.
- An Evaluations framework.
- Source: [WWDC26 Apple Intelligence guide](https://developer.apple.com/wwdc26/guides/apple-intelligence/); sessions [241](https://developer.apple.com/videos/play/wwdc2026/241), [319](https://developer.apple.com/videos/play/wwdc2026/319), [339](https://developer.apple.com/videos/play/wwdc2026/339)

**Image Playground (WWDC26)**
- A new Private Cloud Compute model generates images in many styles, including photorealistic, from a photo or a description. It is exposed through the Image Playground API. — [WWDC26 guide](https://developer.apple.com/wwdc26/guides/apple-intelligence/); [session 375](https://developer.apple.com/videos/play/wwdc2026/375)

**Visual Intelligence**
- Apps define entities, process images, return multiple result types and offer intents for one-tap actions. — [WWDC26 session 297](https://developer.apple.com/videos/play/wwdc2026/297)

**App Intents and Siri**
- App Intents schemas let Siri understand natural language without fixed phrases.
- Entity schemas feed the Spotlight semantic index.
- The View Annotations API maps on-screen views to entities.
- AppIntentsTesting validates the Siri, Shortcuts and Spotlight integration.
- Sources: [WWDC26 guide](https://developer.apple.com/wwdc26/guides/apple-intelligence/); [session 240](https://developer.apple.com/videos/play/wwdc2026/240)
- "Siri AI" is in beta in iOS 27.2 for English, French, Japanese, Korean, Portuguese and Spanish. — [Apple Newsroom, October 2026](https://www.apple.com/uk/newsroom/2026/10/siri-ai-is-available-in-more-languages-starting-today/)

### Inferences
- For Arabic-speaking visitors, Alqami needs a fallback. Through the `LanguageModel` protocol (iOS 27) it can route to a cloud model (for example Claude or Gemini) under the same Swift API, and keep the on-device model for supported locales. On iOS 26, Arabic users with an Arabic system language will simply see `.unavailable`.
- The 4096-token limit means artifact knowledge must be retrieved per question (tool call or RAG) rather than packed into the instructions. "LLM search using Core Spotlight" ([WWDC26 246](https://developer.apple.com/videos/play/wwdc2026/246)) is relevant here.
- Visual Intelligence integration could let a visitor point the camera at an artifact from system UI and land in Alqami's artifact page. App Intents entities ("Artifact", "Gallery") give Siri and Spotlight access.

### Gaps
- I did not find whether Image Playground's PCC model or the new Foundation Models features are restricted by language or region (the guide says "may not be available in all regions or languages").
- I found no Genmoji API details for 2026.
- The exact minimum OS for image input was not stated (presumably iOS 27).

## 4. Voices: AVSpeechSynthesizer, Personal Voice, Siri voices, Arabic

### Takeaway
Enhanced and premium voices are usable through AVSpeechSynthesizer, but the user must download them in Settings (each is over 100 MB), so the app must detect what is installed and fall back. Personal Voice needs explicit authorization, a real device and has quirks. Siri voices are not available to third-party apps. I could not confirm which Arabic voice qualities exist.

### Cited Findings
- Enhanced and premium voices arrived in iOS 16. They must be downloaded manually (over 100 MB each) and can be filtered by `quality == .premium`. — [Ben Dodson blog](https://bendodson.com/weblog/2024/04/03/using-your-personal-voice-in-an-ios-app/)
- Personal Voice: call `AVSpeechSynthesizer.requestPersonalVoiceAuthorization`, then filter `speechVoices()` by the `.isPersonalVoice` trait. Statuses are authorized, denied and unsupported. — [Apple doc: PersonalVoiceAuthorizationStatus.authorized](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer/personalvoiceauthorizationstatus-swift.enum/authorized.md); [WWDC23 10033](https://developer.apple.com/videos/play/wwdc2023/10033/)
- Pitfalls:
  - Using the synthesizer before authorization in the same session means the app must restart.
  - Personal Voice cannot be tested in the Simulator.
  - Background playback is an issue.
  - Enhanced and premium voices are silent in "Mac (Designed for iPad)" builds.
  - Sources: [Forums 764814](https://developer.apple.com/forums/thread/764814); [Forums 736335](https://developer.apple.com/forums/thread/736335); [Forums 736148](https://developer.apple.com/forums/thread/736148); [Forums 841198](https://developer.apple.com/forums/thread/841198)
- WWDC23 10033 also covers Speech Synthesis Provider audio-unit extensions, which let a third-party voice engine supply system-wide voices. — [WWDC23 10033](https://developer.apple.com/videos/play/wwdc2023/10033/)

### Inferences
- For good Arabic narration, pre-rendered audio (recorded or cloud TTS shipped via Background Assets) is more dependable than relying on the user having downloaded an Arabic enhanced voice.

### Gaps
- I could not confirm whether Arabic voices (for example "Majed") come in enhanced or premium quality, or which Personal Voice languages are supported. Enumerate `AVSpeechSynthesisVoice.speechVoices()` on a device.
- No source found on access to Siri voices; my understanding is there is none, but this was not verified this session.

## 5. App Clips, AR Quick Look, Live Activities, Wallet, SharePlay, indoor maps, beacons, UWB, Background Assets, size limits

### Takeaway
App Clips can be up to 100 MB on iOS 17+ for digital-only invocation, but App Clip Codes, NFC and QR codes keep the 15 MB limit. Managed Background Assets (iOS 26) gives Apple-hosted asset packs (up to 200 GB per app), which suits large USDZ/splat content, and iOS 27 adds localized packs. Apple Maps indoor maps cover only airports and are not exposed via MapKit, so museums need their own wayfinding.

### Cited Findings
**App Clips**
- 100 MB for iOS 17+ clips that support only digital invocation (website, Spotlight), where a reliable internet connection is likely. 15 MB for iOS 16+ physical invocation (App Clip Codes, QR, NFC). 10 MB for earlier versions. — [App Store Connect: Maximum build file sizes](https://developer.apple.com/help/app-store-connect/reference/maximum-build-file-sizes/)
- The deployment target must be iOS 17, not 16.4, to get the larger limit. — [Forums 740061](https://developer.apple.com/forums/thread/740061)
- Clip size varies by device and Xcode version, so leave a margin. — [Forums 740061](https://developer.apple.com/forums/thread/740061); [WWDC23 10178](https://developer.apple.com/videos/play/wwdc2023/10178)
- Launch failures from physical QR codes are reported. — [Forums 797010](https://developer.apple.com/forums/thread/797010)

**Background Assets**
- Managed Background Assets (iOS, iPadOS, macOS, tvOS and visionOS 26): the system handles download, updates and compression.
- Apple hosts the packs for TestFlight and App Store apps.
- Packs are built with an Xcode CLI tool and can be uploaded separately from the app build.
- Sources: [WWDC25 325](https://developer.apple.com/videos/play/wwdc2025/325); [App Store Connect: Apple-hosted asset packs](https://developer.apple.com/help/app-store-connect/manage-asset-packs/overview-of-apple-hosted-asset-packs)
- Up to 200 GB of Apple hosting per app. iOS 27 adds localized asset packs, so Arabic and English narration can download separately. — [WWDC26 378](https://developer.apple.com/videos/play/wwdc2026/378)

**Indoor maps (IMDF)**
- Apple Maps shows indoor maps only for public areas of airports, with owner permission. Other building types are not included. — [Indoor Maps in Apple Maps](https://register.apple.com/resources/indoor/program/indoor_maps)
- Those maps are not available via MapKit or MapKit JS. — [Indoor Maps FAQ](https://register.apple.com/resources/indoor/program/faq)
- IMDF is GeoJSON-based and an OGC Community Standard since 2021. The Indoor Positioning service is free. — [IMDF](https://register.apple.com/resources/imdf/); [Program](https://register.apple.com/resources/indoor/program)
- Apps can render their own IMDF with MapKit. — [WWDC19 241](https://developer.apple.com/videos/play/wwdc2019/241)
- Caveat: these sources date from 2019–2021.

**Not re-verified this session** (from Apple docs I know of)
- AR Quick Look supports custom banners and call-to-action buttons via URL fragment parameters (`callToAction`, `checkoutTitle`, `price`) and Apple Pay buttons (`applePayButtonType`). — [Adding an Apple Pay button or a custom action in AR Quick Look](https://developer.apple.com/documentation/arkit/adding-an-apple-pay-button-or-a-custom-action-in-ar-quick-look)
- ActivityKit Live Activities and the Dynamic Island suit a tour progress indicator. Push updates are possible, but duration is limited (about 8 hours active, plus up to 4 hours on the Lock Screen). — [ActivityKit](https://developer.apple.com/documentation/activitykit)
- PassKit Wallet passes cover tickets and memberships, with relevant locations and beacons and NFC passes (the latter needs entitlement approval). — [Wallet](https://developer.apple.com/documentation/walletpasses)
- SharePlay / GroupActivities can sync state for shared visits. — [GroupActivities](https://developer.apple.com/documentation/groupactivities)
- Nearby Interaction (UWB) gives distance and direction to accessories from iPhone 11 and later, with direction limited on some models. — [Nearby Interaction](https://developer.apple.com/documentation/nearbyinteraction)
- CoreLocation iBeacon region monitoring: [CLBeaconIdentityConstraint](https://developer.apple.com/documentation/corelocation/clbeaconidentityconstraint)

### Inferences
- Alqami's App Clip should split in two:
  - A ≤15 MB physical-invocation clip (App Clip Code or NFC on gallery labels) that streams the model on demand.
  - A digital clip up to 100 MB for the website or Maps.
- Heavy USDZ, splat and audio content should move to Apple-hosted Background Assets packs, with per-gallery packs and localized narration on iOS 27.
- Indoor wayfinding needs the museum's own IMDF rendered in MapKit, plus beacons, UWB anchors or AR image anchors for positioning. Apple Maps will not show museum interiors.

### Gaps
- I did not verify any 2025–2026 changes to the Live Activities, Wallet, SharePlay, Nearby Interaction or AR Quick Look specifics.
- I did not verify the App Store app size cap (4 GB uncompressed historically) this session.
- No evidence found on whether App Clips can use Managed Background Assets.

## 6. Vision Pro / visionOS for museums

### Takeaway
visionOS is the stronger platform for real-artifact object tracking: Create ML reference objects, and in visionOS 27 high-frame-rate, hand-held and metric-pose tracking. It also offers immersive spaces, spatial scenes and splats. The same reference objects now work on iOS 27. Enterprise APIs exist but need a managed-entitlement application, which suits museum-owned devices.

### Cited Findings
- visionOS 27 object tracking adds high-frame-rate tracking, Create ML extended training for hand-held objects and a metric-pose API. Reference objects work on iOS too. — [visionOS 27 guide](https://developer.apple.com/wwdc26/guides/visionos/); [WWDC26 283](https://developer.apple.com/videos/play/wwdc2026/283)
- RealityKit Gaussian splats are demoed on Vision Pro. — [WWDC26 279](https://developer.apple.com/videos/play/wwdc2026/279)
- `ImagePresentationComponent` turns 2D photos into 3D spatial scenes on visionOS 26. — [visionOS 26 guide](https://developer.apple.com/wwdc25/guides/visionos/)
- Foveated Streaming (visionOS 26.4+) streams from PCs and the cloud and supports CloudXR. — [visionOS 27 guide](https://developer.apple.com/wwdc26/guides/visionos/)
- Spatial Preview lets a team review USD scenes from a Mac on Vision Pro, with SharePlay collaboration. — [WWDC26 282](https://developer.apple.com/videos/play/wwdc2026/282)
- Spatial accessories (6DoF tracked hardware, up to 90 Hz) are Vision Pro only. — [visionOS 27 guide](https://developer.apple.com/wwdc26/guides/visionos/)
- Pitfall: main-camera access (an enterprise API) is reported failing on visionOS 26.1. — [Forums 807221](https://developer.apple.com/forums/thread/807221)
- Not re-verified: the enterprise APIs (main camera access, passthrough in a screen capture, increased performance headroom) were introduced in WWDC24 "Introducing enterprise APIs for visionOS". They need the Enterprise program and a license file. — [WWDC24 10139](https://developer.apple.com/videos/play/wwdc2024/10139/)

### Inferences
- A museum-owned Vision Pro could track real artifacts, overlay restoration states or provenance, show SHARP or Spatial Scene reconstructions of archival photos, and stream heavy scenes. The same Create ML reference objects would also power the iPhone app from iOS 27.

### Gaps
- I did not verify current enterprise API terms or the visionOS 27 enterprise additions.
- No museum deployment case studies were found in this pass.
