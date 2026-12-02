# Alqami overnight plan (2 December 2026)

Every phase ends with a CI build on `main`. Phases are ordered by what visitors feel most.

## Phase 1 — The camera, everywhere
RealityKit's own camera background shows black on the owner's iPhone, while the camera itself works. The real-size AR,
Memories and the virtual museum now draw the camera picture themselves. Do the same for every other AR screen: Museum Lens,
Shared AR, the talking characters, Scan 3D & Mesh, and Teach an object. One shared camera-picture source, attached by the AR
view pool, drawn behind a see-through AR view.

## Phase 2 — Reconstruct and compare (The Met's Chroma, Belvedere's X-ray)
- Compare slider on an object's page: the museum's photograph and the 3D reconstruction side by side, wiped with a finger,
  clearly labelled as photograph versus reconstruction.
- "Original colour" view for AI reconstructions is NOT invented: only museum-provided layers would be shown; the slider
  works with what the record has.

## Phase 3 — Living labels (Artivive, Dalí QR AR)
The Lens already pins records onto recognised objects. Add: when a QR label or a recognised object is found, the object's
3D model rises out of the label and turns, with its name, and a tap opens its page.

## Phase 4 — AR wayfinding
From the floor plan, "Take me there": a trail of gold arrows on the floor toward the chosen gallery, using the plan's
distances and the compass (honest about its accuracy: a direction guide, not centimetre navigation).

## Phase 5 — Play (Edohaku cards, DIA quizzes, the National Gallery's Keeper)
- Pose like the statue: ARKit body tracking scores how closely the visitor matches a statue's pose.
- Rebuild the jar: RealityKit physics puzzle, shards to pick up and set together.
- Collectible cards for every object found by the Lens, dig, or quest.

## Phase 6 — Access and comfort
- Easy-read mode: shorter text, bigger type, simpler layout on object pages.
- Sensory guide: galleries marked for loud, dark or crowded, from the museum's floor plan data.

## Phase 7 — Ship
Final build, an updated README feature list, and the .ipa.

## Status (end of the night)
- Phase 1 done: every AR screen draws the camera picture itself (`Alqami/AR/CameraPicture.swift`).
- Phase 2 done: Compare photo and model (`Museum/CompareView.swift`).
- Phase 3 was already in the Lens (the 3D model stands on QR labels).
- Phase 4 done: Take me there in AR (`Museum/WayfindingARView.swift`); needs the real plan's `northDegrees`.
- Phase 5 done: Pose like the statue, Mend the piece, My cards. The physics jar puzzle is not built.
- Phase 6 done: Easy read; sensory notes on the map (sample data on the sample plan).
- Phase 7 done: README.
- Extra: Siri and Shortcuts ("Ask Alqami about…"); Touch to feel (haptic shape from depth).
- Not tested on a device: all of it was built in CI only.
