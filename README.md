# علقمي · Alqami (iOS)

An Iraqi heritage museum in AR, written entirely in Swift with SwiftUI, RealityKit and ARKit, with no third-party
packages. It brings Alqami 8 (the web app) to the iPhone natively and reuses Daldal's life-size monuments and
geo-AR.

## What's in it

| Tab | What it does | Apple tech |
|---|---|---|
| **Museum** | 227 artifacts from Alqami 8 (Al-Kafeel Museum, Ancient Near East, manuscripts, Islamic art): Arabic/English search, categories, favourites, the museum's record, read aloud; a studio-lit 3D turntable and **real size in AR** (the size comes from the record, e.g. "الارتفاع 53 سم"). **Tours**: six narrated tours that move on by themselves. **Library**: Moon's published book records. | RealityKit (image-based light), AVSpeech, Foundation Models |
| **Iraq** | 48 monuments and statues on a satellite map, each a true-size model: stand them in front of you 1:1 or on a table, with sun shadows by the hour; **at the real site** they stand where they really are (GPS + compass). Pinch with your hand to turn and resize. | MapKit, ARKit `.gravityAndHeading`, LiDAR occlusion, shadows, Vision hand pose |
| **Lens** | **Museum Lens**: point at an object and its full record appears on it. It uses Alqami 8's own DINOv2 index on the Neural Engine (183 Al-Kafeel objects from 7 angles each), ARKit object detection for objects a curator taught it, and page tracking with labelled pins for manuscripts. **QR labels** show the record with the 3D model standing on the code; **book barcodes** open Moon. **Reality mode**: an on-device AI redraws the camera feed (after Tesla's Reality View). **Memories**: hold a photo in your hand as a deep 3D scene and walk into it. **Shared AR**: everyone nearby sees the same objects. | ARKit, Core ML, Vision, RealityKit portals and particles, MultipeerConnectivity |
| **Studio** | **Object Capture**: scan any real object into a real-size 3D model on the iPhone. **Scan 3D & Mesh**: a live LiDAR mesh of a room, wall or statue, saved as USDZ or shared as OBJ. **Teach the Lens** a museum object. Offline storage. | ObjectCaptureSession, PhotogrammetrySession, scene reconstruction, ModelIO |
| **Guide** | **Talking characters**: al-Jawahiri, al-Mutanabbi and al-Waili (Alqami 8's scanned busts) stand life-size in your room, listen to you and answer aloud, their mouths moving with their own voices. **Mirror mode** copies your head and mouth with face tracking. Text chat with them and with the museum guide, grounded in the records. | LowLevelMesh, AVAudioEngine, Speech, ARKit face tracking, Foundation Models |

### Added on 2 December 2026

- **Memories, like the SHARP Vision Pro reels:** any photo gets real depth from Apple's Core ML Depth Anything V2
  (bundled), becomes soft Gaussian-style splats (custom Metal shaders) with crumbling edges and hidden background
  behind every edge, pours out of the phone into your hand, follows your pinch, stays in the air where you let go,
  and grows to life size around you when you walk into it.
- **Virtual museum:** a gallery set out in your room by section; point at any piece with your hand and pinch to lift
  it, turn it, and hear it tell its story with RealityKit spatial audio.
- **Real-size AR:** screen recording to Photos (ReplayKit), people occlusion, a 1.75 m figure for scale, the
  object's own spatial voice, Apple's AR viewer one tap away.
- **Camera everywhere:** every AR screen draws the camera picture itself behind a see-through AR view, because
  RealityKit's own camera background showed black on some iPhones.
- **Compare photo and model** with a finger (after The Met's Chroma); **AR wayfinding** to any room on the map;
  **Pose like the statue** (ARKit body tracking); **Dig it up**, **Mend the piece**, **My cards**.
- **For visitors:** the guide answers for a child, a visitor or a researcher; narration speed 0.75–2×; Easy read;
  a sensory guide on the map; beacon zones that offer the object you're standing at; a one-tap visit rating.
- **For staff (kiosk mode):** on-device gallery insights (views and time per object, Lens misses, ratings), CSV export.

**Without the app:** every object and monument has a page that opens in Apple's **AR Quick Look** at real size,
with its record in the banner, plus printable QR labels (`ar-site` workflow). There is also an **App Clip**
(`AlqamiClip/`) for when the app is on the App Store.

Arabic first (right to left), English too. Everything runs on the device; nothing is collected
(`PrivacyInfo.xcprivacy`).

## Build

Every push to `main` builds an unsigned `.ipa` on GitHub's Macs (`.github/workflows/ios.yml`) and publishes it as the
latest release. Install it with Sideloadly or AltStore. On a Mac with Xcode 26:

```sh
brew install xcodegen && xcodegen generate && open Alqami.xcodeproj
```

Set `DEVELOPMENT_TEAM` in `project.yml`. AR needs a real iPhone; LiDAR models (Pro) add occlusion, Scan 3D & Mesh
and Object Capture; the TrueDepth camera adds Mirror mode.

## Workflows

| Workflow | What it does |
|---|---|
| **iOS** (every push) | Builds the DINOv2 Core ML model (cached), bundles every 3D model into the app, builds the `.ipa`. |
| **Artifact models** | Alqami 8's GLBs → compact USDZ (JPEG textures ≤ 1536 px, ≤ 80k triangles, Y-up) → release `models-2`. |
| **Fix model orientation** | One-off: makes published models Y-up. |
| **AR site** | The no-app AR Quick Look pages, real-size models and QR labels → GitHub Pages. |
| **Reality model export** | A Reality-mode model trained with `scripts/reality/train.py` → Core ML. |

## Docs

- [docs/REALITY_MODE.md](docs/REALITY_MODE.md): Reality mode's Core ML contract and training, compared with Tesla's model; Memories and SHARP Gaussian splats.
- [docs/APP_STORE.md](docs/APP_STORE.md): publishing checklist, listing text in Arabic and English, App Clip.

Designed and developed by Isaac Faleh Ali Almohammed (اسحاق فالح علي آل محمد).
