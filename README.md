# علقمي · Alqami (iOS)

An Iraqi heritage museum in AR, written entirely in Swift with SwiftUI, RealityKit and ARKit. No third-party
packages. Inspired by Alqami 8 (the web app) and reusing Daldal's life-size monuments and geo-AR.

## Rooms

| Tab | What it does | Apple tech |
|---|---|---|
| **Museum** | 227 artifacts from Alqami 8 (Al-Kafeel Museum, Ancient Near East, manuscripts, Islamic art). Search in Arabic or English, categories, favourites, the museum's own record, read aloud. 3D turntable, and **real size in AR**: the size is read from the record, e.g. "الارتفاع 53 سم". | RealityKit, AVSpeechSynthesizer |
| **Iraq** | 48 monuments and statues on a satellite map, each with a true-size model (Daldal's landmark models: real height and footprint). Stand them in front of you at 1:1 or tabletop scale, with real sun shadows by hour. **At the real site**, the monument is placed where it really stands, by GPS and compass. | MapKit, ARKit `.gravityAndHeading`, LiDAR occlusion, people occlusion, grounding shadows, directional-light shadows |
| **Lens** | **Museum Lens**: point at an object and Alqami says what it is, with a 3D card anchored on it. Objects taught in the Studio are found from any side; manuscript pages are tracked with Alqami 8's pins; everything else is matched by visual similarity. **Reality mode**: an on-device AI redraws the camera feed (after Tesla's Reality View). **Memories**: walk into a photo through a portal. | ARKit object detection and image tracking, Vision feature prints, Core ML on the Neural Engine, RealityKit portals and particles |
| **Studio** | **Scan any real object into 3D** on the iPhone (Object Capture, LiDAR devices), in real measurements, then see it in AR or share the USDZ. **Teach the Lens** a museum object (ARKit reference objects). Offline model storage. | ObjectCaptureSession, PhotogrammetrySession, ARObjectScanningConfiguration |
| **Guide** | Ask about anything in the collection, on device: the Alqami guide, or AI recreations of al-Jawahiri, al-Mutanabbi and al-Waili (from Alqami 8). Answers come from the records through a search tool. | Foundation Models (Apple Intelligence) with tool calling |

Arabic first (right to left), English too.

## Build

On a Mac with Xcode 26:

```sh
brew install xcodegen
xcodegen generate
open Alqami.xcodeproj
```

Set your team in `project.yml` (`DEVELOPMENT_TEAM`) and run on an iPhone. AR, the Lens and Object Capture need a real
device, not the Simulator. LiDAR iPhones (Pro models) add occlusion, scene depth and Object Capture.

Without a Mac: push to GitHub and `.github/workflows/ios.yml` builds an unsigned `.ipa` on GitHub's Macs (the same
setup as Daldal). Install it with Sideloadly or AltStore.

## Data and models

- `Alqami/Resources/Data/artifacts.json` is exported from Alqami 8's `src/data/alqamiArtifacts.ts`. Photos load from
  Alqami 8's GitHub Pages site.
- `Alqami/Resources/Data/iraq-monuments.json` joins Daldal's `models.json` (release `landmarks-1` of
  isaacrow/daldal-maps) with Daldal's heritage catalogue and Wikidata (CC0). Models download once and stay offline.
- **Artifact models**: RealityKit can't open GLB, so run **Actions › Artifact models** once. It decompresses
  Alqami 8's meshopt/Draco GLBs, converts them to USDZ with Blender, and publishes release `models-1` with
  `artifact-models.json`. The app reads it from `AppConfig.artifactModels`; change that URL if this repository isn't
  `isaacrow/alqami-ios`. To ship a model inside the app instead, drop `<artifact id>.usdz` into the app's resources.
- A curator can ship taught objects in an Xcode AR resource group named `AR Objects`.

## The AI models

See [docs/REALITY_MODE.md](docs/REALITY_MODE.md) for Reality mode's Core ML contract, how it compares with Tesla's
model, and how Memories uses Apple's SHARP Gaussian splats or photo depth.

Designed and developed by Isaac Faleh Ali Almohammed (اسحاق فالح علي آل محمد).
