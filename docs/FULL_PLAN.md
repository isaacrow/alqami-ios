# Alqami: the full plan (2 December 2026)

Built from the deep research report (`reports/Best museum apps worldwide 2026.md`: flagship museums, Middle East,
Islamic and shrine apps, AR projects, AI characters, accessibility and family games, app-store reviews, iOS 26/27),
the owner's earlier projects (Alqami 8, Daldal, alqami3, Al-Qamar) and the earlier plans in `reports/` and `docs/`.

**What the research says wins:** a visit that never fails in the gallery (offline, lock screen, next stop, your own
language); one reveal per object on the real thing; AI that plays real recorded voices and cites records; almost no
friction to start (a QR code on the label).

## The ranked list and where each item stands

| # | Item | Status |
|---|---|---|
| 1 | Offline visit packs | **Mostly there**: every model, the Lens index and the depth model ship inside the app. Apple-hosted packs (smaller first download) need the Developer account |
| 2 | Al-Waili answers with his real recorded lectures | **Built** (this round): 7,265 passages from 148 lectures, Arabic BM25 search on the device, "Hear him say it" cards played from the second, search of all his lectures; the AI only introduces his words |
| 3 | Persian and Urdu interface | **Needs human translators** (Apple Translation has neither); the app is ready for String Catalogs |
| 4 | Recognition visitors can trust | **Next**: printable A4 QR label sheets for staff, an "Is this …?" confirm step, a staff recognition test, multi-object sweep |
| 5 | Real floor plan with service points | **Needs the museum's plan**; the map, search, sensory notes and AR arrows are ready for it |
| 6 | Hologram twin on the real object | **Built** (this round): twin beside a recognised object, joined by a glowing line, turning, with period, material and size marked on it. Next: per-side notes, iOS 27 object tracking |
| 7 | Ziyarah of al-Abbas | **Needs the shrine's approved text and audio** |
| 8 | A simple default mode and Assistive Access | **Next** |
| 9 | Family quest hints ("Help me"), fixed collect-12 target | **Next** |
| 10 | Iraqi Sign Language video | **Needs filming with Deaf Iraqi signers** |
| 11 | Arbaeen layer: the Najaf–Karbala walk by numbered poles, arrival alerts | Arrival at a monument **built** (this round); the walk by poles **next** (port from Daldal) |
| 12 | Manuscripts and linked data: Kitab al-Shifa hotspots, knowledge graph, Moon charts | **Next** (port from alqami3 and Alqami 8) |
| 13 | Crowd broadcast Live Activity | **Needs a shrine data feed and the Developer account** |
| 14 | Accessibility depth: VoiceOver on AR objects, Nutrition Labels | **Next** |
| 15 | Native iOS 27 Gaussian splats, level of detail, cloth | **Next** (iOS 27 only, behind an availability check) |
| 16 | More on-device metrics | **Next** |
| 17 | Karbala tabletop scene | **Waits for written religious review** |

Also built this round, from the reviews: **tours resume where you left off**, with "Start over".

## Skip list (from the research)
No generated voice for al-Waili when his real one exists. No spatial-scene photos, `ManipulationComponent` or
room relighting on iPhone (visionOS only). No Apple Intelligence for Arabic users until Apple supports Arabic. No
accounts, public leaderboards or Game Center for children.

## Before launch
Apple Developer account, TestFlight, the shrine's written agreement, heirs' consent for the characters, the real
floor plan, the Gemini key keeper, and testing every AR screen on an iPhone.
