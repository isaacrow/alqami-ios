# Every idea from the plans, and where it stands (2 December 2026)

Sources checked: the AR research brief and its catalogue (Smithsonian, Met Chroma, Prague, Edo-Tokyo, Korea, Miraikan,
Kunstpalast, Artizon, AMNH, Streetmuseum, Tate, ETH…), the Complete Museum App Blueprint (sections 1–8), the earlier
`reports/` roadmap and feature catalogue, and `docs/OVERNIGHT_PLAN.md`.

**In the app** = built and compiling in CI (not yet tested on a device). **Needs the museum** = the code can't do it
alone: it needs data, an account, hardware or a decision only the museum or the owner can give.

## Discover and recognise
| Idea | Status |
|---|---|
| "Shazam for art": point the camera, see the record | In the app: Museum Lens (DINOv2, taught objects, manuscripts) |
| QR labels, NFC tags, number keypad | In the app |
| QR → AR without the app (Dalí, WebAR) | In the app: AR Quick Look site and App Clip (the Clip goes live with the App Store) |
| Proximity triggers (beacons, Prague, Korea) | In the app; **needs the museum's beacon list** (`beacons.json`) |
| Camera-to-chat about the recognised object | In the app: the Lens opens the object, "Ask the guide" chats about it |
| Read and translate an inscription (ETH) | In the app (Gemini; needs a Gemini key) |
| Miraikan-style audio markers for blind visitors | Partly: VoiceOver everywhere, audio description, Touch to feel. Sound-triggered sync **needs exhibit audio** |

## Reconstruct, compare, reveal
| Idea | Status |
|---|---|
| Objects in your room at real size (Smithsonian, BBC Civilisations) | In the app, with recording, people occlusion, scale figure, spatial voice |
| Compare original and reconstruction (Met Chroma) | In the app: Compare photo and model |
| Then and now over the real place (Streetmuseum) | In the app: Photo over the place (monuments) |
| X-ray, underdrawing, layers (Belvedere, DIA) | **Needs the museum's layers** (X-ray or infrared images); the compare slider will show them once given |
| Polychromy, missing pieces, era states (intact / destroyed / rebuilt) | **Needs scholarly reconstructions** from the museum; never invented by the app |
| Walk into a scene (Hidden Florence, Memories) | In the app: Memories and the virtual museum |
| Reality mode (AI redraws the camera) | In the app |

## Guide and story
| Idea | Status |
|---|---|
| Audio tours, lock screen, transcripts, speed 0.75–2× | In the app |
| Curated tours by time and interest | In the app: Plan my visit |
| Visitor-built route | In the app: My tour from favourites |
| AI docent grounded in records, child / visitor / researcher | In the app |
| Talking historical characters (Queen's House) | In the app (with AI-recreation notices) |
| Voice in the visitor's language | In the app for Arabic and English; Persian, Urdu and Kurdish answers through Gemini |
| Curator interviews, sign-language videos | **Needs the museum's recordings** |
| Waveform scrubbing | Not applicable: narration is spoken by the iPhone, not recorded audio |

## Find your way
| Idea | Status |
|---|---|
| Museum map with filters and search | In the app (sample plan); **needs the real floor plan** |
| AR arrows to a room | In the app; **needs the plan's north direction** |
| Blue-dot indoor positioning (UWB, VPS) | **Needs hardware or a scanned map**; beacons are supported |
| Step-free routing, lift status | **Needs the real plan's lifts and ramps** |
| Sensory guide (loud, dark, crowded, quiet) | In the app; **needs the museum's notes per room** |
| Prayer rooms and times, Qibla | In the app |
| Crowd-aware routing | **Needs live counts** (ticketing or sensors) |

## Play and keep
| Idea | Status |
|---|---|
| Quests and scavenger hunts (Keeper, Korea stamps) | In the app: Family quests |
| Puzzles and hands-on games (DIA) | In the app: Dig it up, Mend the piece, Rebuild the jar, Pose like the statue |
| Collectible cards (Edo-Tokyo, MINT) | In the app: My cards |
| Make your own (Tate) | In the app: Compose your scene |
| Saved collection, visit card, sharing | In the app: favourites, My visit card, AR photos and clips |
| For you recommendations (AMNH) | In the app |

## Access and comfort
| Idea | Status |
|---|---|
| VoiceOver, Dynamic Type, Voice Control | In the app |
| Easy read (Kunstpalast simple language) | In the app |
| Audio description of AR moments | In the app |
| Comfort mode (less motion), warm-iPhone protection | In the app |
| Touch to feel for blind visitors | In the app |
| Quiet galleries: headphone prompt, pause when unplugged | In the app |
| NaviLens / RightHear | **Needs a licence** from those companies |
| Hearing loops | Hardware in the building, not the app |

## Before and after the visit
| Idea | Status |
|---|---|
| Visit planner and hours | In the app (Plan my visit); live hours **need the museum's schedule** |
| Offline | In the app: every model, the Lens index and the depth model are inside the app |
| Timed tickets, Apple Wallet passes, membership | **Needs an Apple Developer account and the museum's ticketing system** |
| Donations, shop | **Needs the museum**: Apple allows in-app giving only for approved nonprofits; Apple Pay isn't in Iraq yet; a web page is the honest route |
| Post-visit rating | In the app |

## For staff
| Idea | Status |
|---|---|
| Publish objects, tours, plans and beacons without an App Store release | In the app: content manifest (`content/manifest.json`); **needs the museum to host it** |
| Privacy-first analytics (dwell, Lens misses, AR opened, languages, ratings), CSV | In the app, on the device only |
| Kiosk mode for gallery iPads | In the app |
| Clear my data | In the app |
| Headless CMS, roles, approvals, collections-system sync | **Needs a server**; the manifest is the first step |
| Push notifications and geofenced alerts | **Needs an Apple Developer account** (push certificates) |

## Apple platform
| Idea | Status |
|---|---|
| Siri and Shortcuts: ask about an object, open an object | In the app |
| Spotlight search for objects | In the app |
| Live Activities / widgets for a running tour | Not yet: needs a widget extension target; good next step |
| Vision Pro edition | Later: a separate visionOS app |
| Native `GaussianSplatComponent` | Later: when Apple ships it on iOS; Memories uses its own splat shaders now |
