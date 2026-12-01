# Museum app feature catalogue: innovative features in museum and heritage apps, 2024-2026

Context: features that Alqami (native iOS, Iraq, Arabic-first heritage AR app) could adopt. Alqami already has life-size AR monuments, an object-recognition Lens, AI talking historical characters, Object Capture scanning, photo-to-3D "Memories" portals, shared AR and guided tours. Dates are marked; items before 2024 are flagged [OLDER]. Most results come from vendor or project pages, so most figures are self-reported unless marked otherwise.

## AI features (grounded conversational guides, ask-the-object, personalised tours, visual search, translation, sign language, voice cloning)

### Takeaway
Two AI features now have measured results: grounded LLM guides and AI-personalised tours (time, interests, access needs). Personalised tours were completed more often than linear ones (65% vs 52%, Smartify data). Results for chat guides are mixed. One large deployment (Sanxingdui) scored well, but two controlled studies found no gain over an existing app. Confident wrong answers and an "uncanny" synthetic voice are the main risks. AI translation and text-to-speech are the most mature AI features, and offering content in the visitor's own language roughly doubles listening time.

### Cited Findings
**Conversational guides grounded in collections ("ask the object")**
- A scoping review lists 27 deployed generative-AI museum systems. Only six had evaluations strong enough to judge. Most are pilots — [MDPI scoping review "When the Machine Speaks for the Collection"](https://www.mdpi.com/3043-0550/1/1/3)
- Sanxingdui Museum, China (2025): handheld guide combining a knowledge graph with an LLM. Of 69,550 real visitor questions, about 95.6% were answered correctly (author-scored). Speech recognition was about 95% accurate and indoor positioning about 85%. A survey of more than 2,300 visitors gave NPS 69. This is the only production-scale system with strong evidence — [MDPI review](https://www.mdpi.com/3043-0550/1/1/3)
- Nationalmuseum Stockholm (2025): photo-based LLM chatbot guide. A controlled study (n=30) found no significant difference from the existing app. Visitors were frustrated by image-recognition errors and a "not-quite-human" synthetic voice. Accademia Carrara's team asked whether they had built an "uncanny guide" — [MDPI review](https://www.mdpi.com/3043-0550/1/1/3)
- WhiteTesseract Monet exhibition (2026): XR plus conversational AI. In a controlled study (n=26), average viewing time rose from about 35 s to 98 s (p<0.001). About 60% of 529 exchanges went beyond simple fact-seeking — [MDPI review](https://www.mdpi.com/3043-0550/1/1/3)
- West Lake Museum, China (2026), LLM "cyber guides": visitors' trust was selective and could be damaged by a single bad exchange — [MDPI review](https://www.mdpi.com/3043-0550/1/1/3)
- Other deployments: Eleusis Archaeological Museum (ChatGPT avatar and voiceover, 2025), Warsaw Academy of Fine Arts (voice-to-voice retrieval chatbot, about 60% of answers grounded in exhibition documents), Discovery Cube (GPT-4 companion for children, rated 4.45/5 for age-appropriateness), and Lindholm Høje Viking Museum (generative NPCs in VR, 2025) — [MDPI review](https://www.mdpi.com/3043-0550/1/1/3)
- Australian Museum: conversational querying of about 1.7M digitised specimen records. Users asked an average of 9.7 questions per session, and reliability came up as a recurring concern — [arXiv 2603.10285](https://arxiv.org/html/2603.10285); [MDPI review](https://www.mdpi.com/3043-0550/1/1/3)
- London Transport Museum: an AI "Digital Museum Guide" attached to a 1927 poster uses retrieval over the museum's own documents. The National Gallery ("Voice of the Gallery" conversational audio guide) and the London Museum ("Clio 1.0") have similar projects — [MuseumNext](https://www.museumnext.com/article/bringing-a-museum-collection-to-life-with-conversational-ai/); [Culture4Causes AI observatory](https://culture4causesnetwork.org/en/ai-practices-observatory)
- Autun Museum chatbot lessons (Ask Mona vendor blog) — [Ask Mona](https://www.askmona.ai/blog/ai-in-museums-lessons-from-the-autun-museum-chatbot)
- Smartify's own guidance says a chatbot that answers wrongly with confidence is worse than one that gives no answer. It warns that AI labels flatten the curatorial voice ("sounds like every other AI-generated museum label") and calls AI "a drafting tool, not a publishing tool" — [Smartify: what works, what doesn't](https://smartify.org/partners/articles/using-ai-in-cultural-experiences-what-works-what-doesn-t)

**AI-personalised tours**
- Smartify (2025): an AI-generated tour for each visitor, built in seconds. The Smithsonian American Art Museum was an early trialist — [TrendWatching, Apr 2025](https://trendwatching.com/innovation-of-the-day/smartify-uses-ai-to-generate-a-personalized-audio-tour-for-every-museum-visitor)
- SAAM visitors choose tours by available time, access needs and art interests. The guide is in English, Spanish and ASL and includes archival artist-voice audio. Take-up and completion beat goals, but no figures are published — [Smartify SAAM case study](https://smartify.org/partners/case-studies/ar-game-smithsonian-american-art-museum)
- Measured (Smartify 2025, self-reported):
  - personalised tours had a 65% completion rate vs 52% for linear tours
  - one national collection had about 5,500 custom tours created in 2025
  - tours with 14-22 stops most reliably hit the 20-40 minute listening benchmark

  — [Smartify: 42 million visitors 2025](https://smartify.org/partners/articles/museum-digital-engagement-2025)
- Hamburger Kunsthalle and the Acropolis Museum offer AI personalisation by time and interests. The Acropolis Museum went bring-your-own-device and reached about 40,000 users a month — [Smartify Hamburger Kunsthalle](https://smartify.org/partners/case-studies/hamburger-kunsthalle); [Smartify Acropolis](https://smartify.org/partners/case-studies/acropolis-museum)

**AI translation and text-to-speech (the most proven category)**
- Smartify 2025, self-reported:
  - at early-adopter venues, 15% of users used translation or text-to-speech
  - 140,000 translations and 70,000 dictations to date
  - average listening was about 17 min in the visitor's own language vs under 11 min in others (Japanese 31 vs 7 min; Italian 19 vs 7 min)
  - Smartify estimates that monolingual content loses about 60% of potential international listening time

  — [Smartify 2025](https://smartify.org/partners/articles/museum-digital-engagement-2025)
- Bloomberg Connects (1,300-1,500+ institutions; its own pages give different counts) auto-translates text into 50 languages. Milwaukee Art Museum (Feb 2025) added AI-generated "podcast-style conversations" about selected works — [Georgia Museum of Art](https://georgiamuseum.org/enhancing-accessibility-georgia-museum-of-art-joins-bloomberg-connects/); [MAM press](https://mam.org/info/pressroom/?p=6597); [bloombergconnects.org](https://bloombergconnects.org/)

**AI sign language**
- SignGuide, Archaeological Museum of Thessaloniki: an AI guide that understands visitor questions in sign language and answers in sign language through videos or avatars — [ERCIM News 141](https://ercim-news.ercim.eu/en141/special/towards-more-inclusive-museums-using-ai-guidance-in-sign-language)
- Sign-Speak at the Susan B. Anthony Museum: visitors scan a QR code to reach an AI signing-avatar interpreter. The STQRY platform has partnered with Signapse for AI ASL translation — [search summary of Sign-Speak / AI for Good](https://aiforgood.itu.int/bridging-communication-gaps-with-ai-powered-accessibility/); [STQRY x Signapse](https://www.stqry.com/blog/elevating-accessibility-stqry-partners-with-signapse)
- RIT/NTID Dyer Arts Center app: ASL video, transcripts and audio and visual descriptions — [RIT](https://www.rit.edu/artdesign/news/app-makes-museum-experience-more-accessible)

**AI visual search ("find works like this")**
- The Met's Art Explorer proof of concept returns visually similar works from its Open Access collection, and the Met has added semantic (embedding) search. "Art Aura" is a multimodal AI discovery experience for the Met on Google Arts & Culture (page dated Jul 2026) — [Met: semantic search](https://www.metmuseum.org/perspectives/introducing-semantic-search-at-the-met); [Met/Microsoft/MIT](https://www.metmuseum.org/perspectives/met-microsoft-mit-exploring-art-open-access-ai-whats-next); [Google Arts & Culture](https://artsandculture.google.com/story/2QVhGXGF3WQdwg)
- Cleveland Museum of Art "Share Your View": a visitor's photo is matched to collection works by AI reverse image search — [CMA AI tools](https://www.clevelandart.org/ai-tools-overview)
- Open-source CLIP-based multi-museum semantic art search — [GitHub semantic-art-search](https://github.com/KristianMSchmidt/semantic-art-search)

**Voice cloning / resurrected figures (controversy)**
- Dalí Museum "Ask Dalí" (Apr 2024): a lobster-phone AI Dalí with an ElevenLabs voice trained on his interviews. It answered more than 30,000 questions. Critics asked whether a likeness of a deceased artist's voice should be used without consent, and scholars said the answers fail to capture his personality — [NPR](https://npr.org/2024/04/21/1246117954/salvador-dali-artificial-intelligence-lobster-telephone-museum); [Scholastic Art](https://art.scholastic.com/issues/2024-25/010125/ask-dali.html); [ElevenLabs](https://elevenlabs.io/blog/dalis-voice-how-ai-is-bringing-the-surrealist-back-to-life)
- An ICCV 2025 workshop paper argues that posthumous AI creation becomes a "fundamental transgression" once it goes beyond the artist's existing work. It proposes consent, transparency and labelling principles — [ICCVW 2025 Zhang](https://openaccess.thecvf.com/content/ICCV2025W/WCCA/papers/Zhang_Preservation_vs._Fabrication_An_Ethical_Framework_of_Consent_Transparency_and_ICCVW_2025_paper.pdf)
- Boston Globe (Aug 2026) reported on Harvard Art Museums' use of AI ("artists were surprisingly okay with it"). I could not read the details — [Boston Globe](https://www.bostonglobe.com/2026/08/19/arts/harvard-art-museums-used-ai-artists-were-surprisingly-okay-with-it/)

### Inferences
- Alqami's AI characters should answer from Alqami's own curated Arabic and English sources (retrieval) and say "I don't know" rather than guess. Label them clearly as AI reconstructions, not the real historical person's words or voice, as the Dalí and ICCV debate suggests. A visible "sources" chip under each answer would address the trust problem seen at West Lake.
- A "Plan my visit" generator (time available × interests × access needs → 14-22 stops) is low-risk and has measured upside.
- Arabic-first with automatic translation plus text-to-speech, and Kurdish where possible, is probably the highest-return AI feature for international visitors (the own-language listening-time effect).
- The Lens could add a "find works like this" mode (on-device embeddings across Iraqi collections such as Assyrian reliefs and cylinder seals).

### Gaps
- No AI-generated audio-description deployment with measured results was found (apps like ArtSnap AI and MuseumAI do this from photos, but nothing verified).
- No AI restoration or colourisation of ruins in a museum app was found in my searches. This needs a separate search.
- No Arabic Sign Language AI avatar for museums was found.

## AR/VR features (polychromy, time-travel over ruins, life-size reconstructions, treasure hunts, spatial audio, Vision Pro, shared AR)

### Takeaway
The proven heritage-AR pattern is on-site "then and now" reconstruction anchored to real foundations or monuments. Examples: the Acropolis Chronos app, Pompeii Portyl, Augusta Raurica, Delos CirculAR, AlUla's Hegra AR glasses, and the touring Notre-Dame HistoPad exhibition (more than 380,000 visitors across 11 cities). Polychromy (restoring original colour) is an active 2024-2026 research and exhibition theme (Met Chroma AR, EU PERCEIVE). The museum market on Vision Pro is still thin, mostly third-party spatial galleries.

### Cited Findings
**Polychromy / colour restoration**
- The Met's "Chroma" exhibition has an AR component (by Bluecadet) that shows the original colours of ancient sculpture — [Met Chroma AR](https://www.metmuseum.org/exhibitions/chroma/chroma-ar)
- EU PERCEIVE project (DH 2025; National Archaeological Museum of Naples, MUNCH): AI and virtual reconstruction of polychrome statues. The "Gifts of Isis" exhibit lets visitors compare each statue's present appearance with its possible ancient colours — [PERCEIVE DH2025 paper](https://diglib.eg.org/handle/10.2312/dh20253350); [CORDIS](https://cordis.europa.eu/article/id/465720-applying-innovation-to-preserve-cultural-heritage-colour)
- [OLDER] Munich cast museum "Lebendiger Gips" (2019-20), TUM AR app that restores colour to plaster casts. Bowdoin College Museum of Art projected colour onto an Assyrian relief, a directly relevant Iraqi precedent — [Boye & Co PDF](https://www.boye-co.com/s/colorizing-sculpture.pdf); [Euronews 2022](https://www.euronews.com/culture/2022/07/14/visit-the-exhibition-bringing-colour-back-to-ancient-marble-statues)

**Time travel / reconstruction over ruins**
- Acropolis "Chronos" app (backed by the Greek Culture Ministry) puts the Parthenon sculptures held in London back on the monument in AR — [SCMP](https://scmp.com/yp/discover/lifestyle/travel/article/3237413/technology-meets-history-app-allows-users-see-how-ancient-greek-sites-looked-back-day)
- Pompeii (Portyl/Histoury): the site was LiDAR-scanned, then artists built reconstructions on the mesh with archaeologists advising — [PopSci](https://popsci.com/science/pompeii-reconstruction-app/); [VentureBeat](https://venturebeat.com/business/portyl-travel-app-brings-ancient-ruins-to-live-with-immersive-ar)
- Augusta Raurica (Switzerland, about 140,000 visitors a year): Roman spaces reappear on their foundations — [Tamschick](https://tamschick.com/works/augusta-raurica)
- Delos "CirculAR" app (Nov 2025): 3D monuments shown in their original locations — [Greek Reporter](https://greekreporter.com/2025/11/09/greeces-ancient-delos-revived-through-circular-augmented-reality-app/)
- Hegra, AlUla: transparent AR smart glasses overlay reconstructions of the Nabataean city, with geo-triggered narration and soundscapes. Louvre Abu Dhabi's "Quantum Dome" is free-roaming group VR that includes medieval Baghdad. The Grand Egyptian Museum (fully inaugurated late 2025) uses mixed-reality holographic installations — [Arab News](https://www.arabnews.com/node/2641047/amp)
- Retouch Ayutthaya (Thailand) is another ruins AR app — [App Store](https://apps.apple.com/us/app/-/id6480505792)
- Histovery HistoPad "Notre-Dame de Paris: The Augmented Exhibition": tablet AR with time "portals" starting from 1160. Promotional figure of more than 380,000 visitors across 11 cities. It kept touring in 2024 after the cathedral reopened — [Museums Victoria](https://museumsvictoria.com.au/media-releases/medieval-meets-modernity-step-inside-notre-dame-at-immigration-museum-this-summer/); [NPR Dec 2024](https://www.npr.org/2024/12/04/nx-s1-5194487/augmented-reality-exhibition-highlights-notre-dame-cathedrals-850-history)

**Iraq-specific precedents**
- Tech4Heritage: an Iraqi-European 3D preservation training project (Nassiriyah, Babylon, Mosul, Sulaymaniyah) with an iOS app showing trainees' 3D models — [App Store](https://apps.apple.com/mx/app/tech4heritage/id6737809560)
- [OLDER] VR of Mosul and Nineveh sites, including al-Nuri, made by local engineers. QAF Lab planned a Nineveh mystery game. Rekrei/RecoVR Mosul crowdsourced photogrammetry of destroyed Mosul Museum objects. UNESCO al-Nuri 3D is on Google Arts & Culture — [Phys.org/AFP 2022](https://phys.org/news/2022-08-virtual-reality-revives-iraq-war-ravaged.html); [VOA](https://voanews.com/a/science-health_iraqs-ancient-nineveh-re-created-vr-technology/6189015.html); [MIT Open Doc Lab](https://opendoclab.mit.edu/virtuallythere/team/recovr-mosul/); [Google A&C](https://artsandculture.google.com/asset/al-nuri-complex-vr-lab-unesco/RAF1TThCeXDl_g)

**Vision Pro / spatial**
- Museum-style visionOS apps are mostly third-party: Museas (spatial collection, new immersive environments in v3.0), Art Authority Museum (about 100 rooms, membership; a reviewer warned about not seeing your real surroundings), Mix Modern Museum, and The Museum That Never Was — [Museas App Store](https://apps.apple.com/us/app/museas/id6496682427); [TidBITS Jun 2024](https://tidbits.com/2024/06/24/experiencing-art-immersion-with-the-vision-pro/); [The Museum That Never Was](https://apps.apple.com/app/id6477230794)
- In Sept 2025 Apple previewed immersive films, including one set at a UNESCO World Heritage Site — [Apple Newsroom](https://www.apple.com/newsroom/2025/09/apple-previews-new-immersive-films-for-apple-vision-pro/)
- The Art Newspaper describes the headset's visual quality as astonishing but notes its cost (about $3,500) limits museum use — [The Art Newspaper 2024](https://www.theartnewspaper.com/2024/02/02/face-time-how-the-art-world-is-preparing-to-work-with-the-apple-vision-pro); [TAN 2025 AR market](https://www.theartnewspaper.com/2025/05/30/augmented-reality-growing-appeal-art-market)

**AR games / treasure hunts**
- SAAM "The Temple of Invention" (Smartify, 2025): an AR game styled as an 1800s paper theatre built on Victorian patent drawings. Players uncover stories of inventors — [Smartify SAAM](https://smartify.org/partners/case-studies/ar-game-smithsonian-american-art-museum)

### Inferences
- Alqami already has life-size monuments. Its biggest gap is an era slider or "then and now" mode on site: anchor a reconstruction to the real ruin (al-Hadba minaret before and after 2017, the Ishtar Gate in situ at Babylon vs. its Berlin reconstruction, Nimrud palace reliefs with lamassu). This is how Chronos does the Parthenon marbles, and returning objects held abroad is a strong narrative for Iraq too.
- A polychromy toggle on Assyrian reliefs and lamassu (traces of paint are documented, and Bowdoin did this with projection) would be distinctive and fits the Lens: recognise the object, then offer a "Show original colour" button. It should show a confidence or "hypothesis" label, as PERCEIVE presents "possible" polychromy.
- Spatial audio soundscapes triggered by location (AlUla model) can be layered over existing reconstructions with RealityKit spatial audio.
- A Vision Pro / visionOS port of existing RealityKit assets is a low-competition niche, but the audience is small.

### Gaps
- No verified 2024-2026 data on haptics in museum AR.
- No measured learning or dwell results for ruins AR apps were found (the sources are promotional).
- Shared or multiplayer heritage AR examples beyond Louvre Abu Dhabi group VR were not found.

## Games and engagement (quests, badges, family modes, leaderboards, escape-room stories, NFTs)

### Takeaway
Family quests with collectibles and story frames ("retrieve 12 stars", photo challenges with badges) are common and cheap. Tying digital badges to physical rewards is a recommended pattern. NFTs/digital collectibles had a 2021-22 wave with reputational backlash and poor returns (Uffizi netted €70k of €240k; British Museum criticised). No major 2024-26 revival was found, so avoid them.

### Cited Findings
- Louvre Abu Dhabi "Secret of the Dome Stars": a QR-started quest to retrieve 12 magical stars that power the dome. Progress is stored locally with no account needed — [MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/)
- [OLDER, 2018] Science Museum Group × Aardman "Treasure Hunters": a family photo-challenge app where players team up on some rounds to earn special badges — [SMG Learning](https://learning.sciencemuseumgroup.org.uk/resources/treasure-hunters-gamify-museum-visit); [App Store](https://apps.apple.com/us/app/id1354951582)
- Vendors offer quizzes and games (Smartify) and recommend tying badges to real perks such as shop discounts (STQRY) — [Smartify games](https://smartify.org/partners/articles/turn-curiosity-into-play-with-games-and-quizzes-from-smartify); [STQRY gamify](https://www.stqry.com/blog/how-to-gamify-your-stqry-powered-experience); [Cuseum](https://cuseum.com/blog/implementing-gamification-in-museums)
- A Duke paper describes site-specific mixed reality for gamified learning in museum spaces — [DukeSpace](https://dukespace.lib.duke.edu/items/f40908e2-7f36-4dac-ba70-109c291fa307/full)
- SAAM offers a dedicated "Family Tour" alongside the AR game — [Smartify SAAM](https://smartify.org/partners/case-studies/ar-game-smithsonian-american-art-museum)
- [OLDER] NFT backlash: the Uffizi's Michelangelo Doni Tondo NFT sold for €240,000, but the museum netted €70,000 and its director admitted poor due diligence. Italy moved to halt such sales. Bendor Grosvenor wrote that the British Museum "demeans itself" with Hokusai and Turner NFTs — [The Art Newspaper Jun 2022](https://www.theartnewspaper.com/2022/06/13/uffizi-gallery-makes-only-euro70000-from-michelangelo-nft-that-sold-for-euro240000); [The Art Newspaper Feb 2022](https://www.theartnewspaper.com/2022/02/09/the-british-museum-demeans-itself-by-selling-its-works-as-nftsand-will-probably-live-to-regret-it)
- Smartify reports 2025 year-on-year view growth for statues (+548%), sculpture (+248%), monuments (+246%) and funerary objects (+187%). This suggests rising engagement with the object types Alqami focuses on — [Smartify 2025](https://smartify.org/partners/articles/museum-digital-engagement-2025)

### Inferences
- Alqami could add a "collect the seals" quest: find and scan cylinder seals or tablets with the Lens to unlock AR seal rollings and badges. Its offline-first design (progress stored locally) mirrors Louvre Abu Dhabi.
- A story-driven escape room fits Alqami's characters, for example "Help Ashurbanipal's librarian recover lost tablets" across a site, with shared AR for families.
- Skip NFTs. Offer free, non-tradable collectible cards instead.

### Gaps
- No 2024-26 measured outcomes (retention, dwell) for museum quests or leaderboards were found.
- No evidence was found on leaderboards specifically in heritage apps.

## Accessibility tech (audio description, tactile replicas, sign-language video, easy-read, sensory maps, quiet hours)

### Takeaway
Leading apps now bundle ASL video, audio description, captions and transcripts, auto-translation, VoiceOver, font scaling and high contrast as standard. Tactile 3D-printed replicas are widespread, but few are linked to synced audio (80% of surveyed museums have replicas, 35% pair them with audio). Sensory maps and quiet times are common in "for All" apps.

### Cited Findings
- A 2025 Sensors study of 15 European museums found 80% offer 3D-printed models but only 35% integrate synchronised audio description. Blind and low-vision users asked for clear feedback and adjustable volume and playback speed — [Sensors 2025](https://www.mdpi.com/1424-8220/25/15/4811/xml)
- A 2025 prototype paired four 3D-printed archaeological replicas on a rotating stand with audio interaction — [CEUR PATCH-05](https://ceur-ws.org/Vol-4206/PATCH-05.pdf)
- BentoMuseum (IJHCS, Apr 2025): a layered 3D-printed museum map placed on an iPad, where touch triggers audio — [CACM research highlight](https://cacm.acm.org/research-highlights/bentomuseum-3d-and-layered-interactive-museum-map-for-blind-visitors)
- Museum of Touch (Australia, since 2023) publishes reusable workflows for touch models combined with audio guides — [Architecture AU](https://architecture.com.au/archives/reading-architecture/museum-of-touch)
- Smartify lists audio description, sign-language tours, screen reader support, high contrast and text resizing. V&A Dundee co-created accessible audio guides with disabled users — [Smartify AI page](https://smartify.org/partners/solutions/enhance-with-ai); [Smartify V&A Dundee](https://smartify.org/partners/case-studies/v-a-dundee)
- Bloomberg Connects includes VoiceOver, captions and transcripts, image zoom and font sizing — [Georgia Museum of Art](https://georgiamuseum.org/enhancing-accessibility-georgia-museum-of-art-joins-bloomberg-connects/)
- Sensory maps in apps: Field Museum for All (sensory map with quiet areas) and PMA for All (sensory map plus scheduling tools). AMNH and the Art Institute of Chicago publish high- and low-sensory floor maps. MIT Museum and Shedd offer sensory-friendly hours — [Field Museum for All](https://apps.apple.com/us/app/id1171510231); [PMA for All](https://apps.apple.com/mm/app/pma-for-all/id1426569538); [AMNH](https://www.amnh.org/plan-your-visit/accessibility/sensory-resources-for-visitors); [AIC](https://www.artic.edu/visit/accessibility/visitors-with-autism-or-sensory-processing-disorders); [MIT Museum](https://mitmuseum.mit.edu/programs/sensory-friendly-morning)
- A 2025 UW thesis built a sensory map for LeMay car museum by measuring light and decibel levels and surveying visitors — [UW ResearchWorks](https://digital.lib.washington.edu/researchworks/items/9d63800c-51d9-46a5-b510-160dfeeb3e80)
- Sign language: SignGuide (Thessaloniki), RIT Dyer app (ASL), Sign-Speak avatar (see the AI section above) — [ERCIM](https://ercim-news.ercim.eu/en141/special/towards-more-inclusive-museums-using-ai-guidance-in-sign-language); [RIT](https://www.rit.edu/artdesign/news/app-makes-museum-experience-more-accessible)

### Inferences
- Alqami's Object Capture scans could be exported as STL files so partner museums can print tactile replicas. Each replica would carry an NFC or QR tag that opens the Arabic audio description in the app, closing the 80% vs 35% gap.
- Arabic accessibility is underserved: Arabic easy-read text (AI drafts, human review), Iraqi Sign Language video for key stops, and a reduce-motion / "calm AR" mode (no sudden audio, lower particle effects) for neurodivergent users.
- AR scenes need audio-description equivalents. VoiceOver should narrate what appears in the AR reconstruction.

### Gaps
- No dyslexia-font adoption data for museum apps was found, and no Arabic-script dyslexia guidance was found.
- No examples of Arabic Sign Language or Iraqi Sign Language in museum apps were found.

## Social and memory (post-visit summaries, shareable cards, UGC, co-creation, live events)

### Takeaway
Post-visit recaps are a commercial feature (Smartify mailers summarise "everything they did"), and AI-personalised souvenirs (visit-summary web pages via QR code) were piloted in 2025. Co-creation with generative AI has drawn high participation in installations. Independent evidence at scale is lacking.

### Cited Findings
- Smartify's post-visit mailers recap the visitor's day and drive return visits. Whether the recaps are AI-generated is not confirmed — [ASVA/Smartify deck Nov 2024](https://asva.co.uk/app/uploads/2024/11/ASVA-Smartify-session_The-rise-of-Digital-Visitor-Guides-1.pdf); [Smartify marketing](https://smartify.org/partners/products/marketing)
- Swiss pilot (Feb 2025): a physical souvenir plus a personalised website (via QR code) with an AI analysis and summary of the individual's exhibition visit. The pilot was judged promising, and interviews explored visitors' concerns about AI — [SocietyByte](https://societybyte.swiss/en/2025/02/24/ai-museum-experience)
- US National Archives exhibition using AI for personalised discovery — [AAM](https://www.aam-us.org/?p=167661)
- Linger (Aalto 2024) studied ways to extend the museum experience after the visit — [Aalto PDF](https://users.aalto.fi/~luceroa1/publications/2024/wang24_linger.pdf)
- Co-creation: in a collaborative LLM storytelling installation, more than 3,000 visitors co-wrote 27 narratives in 9 days. Other examples: GenFrame, an image-generating frame (Denmark, 2024), and the "Era of Prompts" exhibition (Tainan, 2026) — [MDPI review](https://www.mdpi.com/3043-0550/1/1/3)
- About half of Smartify listens in 2025 came from venue web apps that need no install. This matters for frictionless sharing — [Smartify 2025](https://smartify.org/partners/articles/museum-digital-engagement-2025)

### Inferences
- Alqami could build an auto-generated "Visit Story": an Arabic and English card with the monuments seen, AR selfies with characters, and a Memories portal. It should be shareable as an image or App Clip link and open a web preview for non-users.
- Co-creation: let users contribute family photos of Mosul and Baghdad sites to a community "Memories" archive (in the spirit of Rekrei crowdsourcing), with moderation.

### Gaps
- No verified data on live-streamed museum AR events or user-generated content moderation outcomes was found.
- No measured return-visit uplift from post-visit summaries was found.
