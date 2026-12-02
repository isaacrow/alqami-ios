# Accessibility leaders and gamification/family features in museum apps (2024–2026), for Alqami

Scope note: about 20 searches and fetches. Primary sources (museum pages, App Store listings, academic PDFs) are used where they were found. Vendor claims are labelled as such. Several named targets (Edo-Tokyo card collecting, Korea stamp tours, MINT Museum AR cards, Smithsonian accessibility guidelines text, hearing loops, iOS Assistive Access, sign-language avatars) returned no usable sources in this pass. They are listed under Gaps rather than filled in from memory.

## Q1. Who leads on museum-app accessibility, and which features do they ship?

### Takeaway
The leaders combine three layers: (1) native screen-reader support with text-first fallbacks, such as linear text maps; (2) content in other modes, such as sign-language video by Deaf signers, easy read, transcripts and audio description; and (3) human or AI "remote sight" services (Aira, Be My Eyes) plus physical wayfinding codes (NaviLens, RightHear). Alqami already covers much of layers 1 and 2. Its clearest gaps are sign-language video, a text-only map mode, free remote visual interpreting and on-site wayfinding codes.

### Cited Findings

**Miraikan (Tokyo), Miraikan Assist**
- A dedicated app supports the exhibition visit for visually impaired visitors. About 50 markers in the permanent exhibition zones trigger audio and text explanations of each exhibit and how to experience it. — [Miraikan app page](https://www.miraikan.jst.go.jp/en/resources/app.html); [App Store](https://apps.apple.com/au/app/id6742645282)
- It works with VoiceOver on iOS and TalkBack on Android, and reads QR codes for deeper supplementary information. Sign-language explanation videos are offered only for certain exhibitions. — [Miraikan app page](https://www.miraikan.jst.go.jp/en/resources/app.html)
- The App Store listing says the developer collects no data from the app, and that the app needs an internet connection. — [App Store](https://apps.apple.com/au/app/id6742645282)
- Miraikan's Accessibility Lab also runs the "AI Suitcase", a navigation robot for visually impaired visitors that can be booked up to three weeks ahead. Its 2025 work includes field trials of autonomous navigation. — [AI Suitcase](https://www.miraikan.jst.go.jp/en/lab/AIsuitcase/); [Accessibility Lab](https://www.miraikan.jst.go.jp/en/lab/AccessibilityLab/); [Nippon Foundation 2024](https://en.nippon-foundation.or.jp/in-depth/field-notes/2024/20240702-111604.html)
- A June 2026 Japanese article mentions a "Miraikan Assist Plus". I saw only the search snippet and could not verify its features. — [Mynavi 2026-06-19](https://news.mynavi.jp/techplus/article/20260619-4602696/)

**Canadian Museum for Human Rights (CMHR)**
- The app is available in English, French, ASL and LSQ. Deaf and hard-of-hearing visitors can view it in ASL or LSQ, with extra sign-language content for several exhibits. Some onsite sign-language content is only available through the app. — [CMHR accessibility](https://humanrights.ca/visit/accessibility); [Seven accessibility features](https://humanrights.ca/story/seven-awesome-accessibility-features-museum)
- The on-screen signers are members of the Deaf community, not interpreters. This is a notable authenticity pattern. — [Seven accessibility features](https://humanrights.ca/story/seven-awesome-accessibility-features-museum)
- The museum began offering free Aira (live visual interpreter) access in 2025, through the app or Aira smart glasses. The 2026–2028 plan aims to "further promote and phase in" Aira as an alternative. — [CMHR Accessibility Plan 2026–2028](https://humanrights.ca/visit/accessibility/accessibility-plan-2026-2028)
- Discrepancy: the Canadian App Store listing shows only English and French, and the developer has not declared which accessibility features the app supports. The listing may be out of date. — [App Store CA](https://apps.apple.com/ca/app/cmhr/id916923574)
- CMHR publishes inclusive media production standards for exhibits, covering linear film and immersive media. — [CMHR Inclusive Design standards](https://id.humanrights.ca/media-production-standards-for-exhibits/linear-film-and-linear-immersive-media/)

**Bloomberg Connects (free platform used by hundreds of museums)**
- Supports VoiceOver and alt text. When a screen reader is detected, maps switch automatically to a linear, text-based version. — [An app for all abilities](https://support.bloombergconnects.org/article/265-an-app-for-all-abilities)
- Offers free professional human transcripts of audio and video through Rev, for English only. — [Audio and video transcripts](https://support.bloombergconnects.org/article/267-audio-and-video-transcripts)
- Gives partner museums accessibility suggestions for their content. — [Accessibility suggestions](https://support.bloombergconnects.org/article/314-accessibility-suggestions); [Accessibility statement](https://support.bloombergconnects.org/article/264-accessibility-statement)
- I found no source confirming built-in audio description or ASL as platform features.

**Smithsonian American Art Museum (SAAM), with Smartify**
- Audio guide in English, Spanish and ASL. AI-personalised tours let visitors choose by time available, access needs and preferences, alongside human-curated artist voices. — [Smartify case study](https://smartify.org/partners/case-studies/ar-game-smithsonian-american-art-museum)

**Aira and Be My Eyes in museums**
- In the museum model, Aira geofences the museum and visitors connect to a live visual interpreter at no charge. — [Aira museums](https://aira.io/museums); [Manitoba Museum](https://manitobamuseum.ca/plan-your-visit/accessibility/aira-explorer/)
- OMSI's geofence runs from the public transit stop and parking lots into the museum, so the service covers the journey as well as the galleries. — [Aira at OMSI](https://omsi.edu/articles/aira-at-omsi/)
- Other adopters:
  - The Strong National Museum of Play, free from October 2024. — [Strong press release](https://www.journalofplay.org/press-release/the-strong-offers-free-access-to-aira-app/)
  - Natural History Museum of Utah. — [NHMU](https://nhmu.utah.edu/aira)
  - Six Pennsylvania historic sites. — [PA PHMC](https://www.media.pa.gov:443/Pages/PHMC-Details.aspx?newsid=348)
- OMSI published a formal Aira evaluation in June 2024. The PDF could not be text-extracted in this session, so its numbers are not reported here. — [OMSI Aira Evaluation Report 2024](https://omsi.edu/wp-content/uploads/2024/06/Aira-Evaluation-Report_FINAL_6.25.2024.pdf)
- Be My Eyes runs a pilot with Meta and EssilorLuxottica at Pinacoteca di Brera (Milan). AI glasses connect visitors to sighted volunteers and trained operators for orientation during the tour. The URL indicates October 2026. — [Meta newsroom](https://about.fb.com/news/2026/10/meta-milans-pinacoteca-di-brera-and-essilorluxottica-expand-access-to-art-through-ai-glasses/)
- The Computer History Museum is testing AI glasses for blind visitors. — [KQED](https://www.kqed.org/news/12110212/computer-history-museum-tests-ai-glasses-for-blind-visitors)

**NaviLens and RightHear (wayfinding and label reading)**
- NaviLens codes can be read from a distance without precise framing. The app reads labels aloud and can give extra context that staff have programmed (vendor claim). — [NaviLens museums](https://www.navilens.com/en/sectors/tourism/museums)
- Springfield's History Museum on the Square turned NaviLens on in March 2024. — [NaviLens Springfield case](https://www.navilens.com/en/case-studies/springfield-history-museum); [SBJ](https://sbj.net/stories/technology-opens-doors-for-blind-people,94802)
- A transit deployment funded by the US Department of Transportation (MTA, 2025) reports detection from up to 150 ft and at 160° angles. — [US DOT report](https://rosap.ntl.bts.gov/view/dot/88877/dot_88877_DS1.pdf)
- Blandford Town Museum (UK, volunteer-run) received a £25,020 grant and used NaviLens. It also trained staff and volunteers to help visitors use their phones' own assistive technology. — [Heritage Fund, Dec 2025](https://www.heritagefund.org.uk/stories/app-transforming-visitor-experience-museum-goers-vision-impairment)
- The Susan B. Anthony Museum launched RightHear audio-cue navigation in May 2026. It is free for users. — [WAMC 2026-05-13](https://www.wamc.org/2026-05-13/susan-b-anthony-museum-launching-system-to-guide-visitors-with-visual-impairment)
- Evidence from IBM Research: in a study with 7 blind participants at a science museum, immersive spatialised sound was more effective and preferred for navigation than direct instructions. — [IBM Research, "Direct or Immersive?"](https://research.ibm.com/publications/direct-or-immersive-comparing-smartphone-based-museum-guide-systems-for-blind-visitors)

**Tactile replicas with audio (EMusA and related work)**
- EMusA (University of Haifa, PATCH workshop, CEUR Vol-4206, 2026): blind and low-vision visitors explore 3D-printed replicas on a rotating stand, with a tactile interface plus two audio modes, one of them a conversational AI agent. The exhibit has four replicas on "women's status in antiquity". The user study is still under way and no results are published. — [CEUR PATCH-05](https://ceur-ws.org/Vol-4206/PATCH-05.pdf)
- Related Haifa work found that interactive tangible interfaces with customisable audio controls (speed and volume) and clear tactile feedback significantly improved usability, perceived independence and satisfaction for blind and partially sighted visitors. — [Haifa CRIS](https://cris.haifa.ac.il/en/publications/enhancing-museum-accessibility-for-blind-and-low-vision-visitors-/); [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC12349205/)
- Earlier NFC "tap to hear" designs exist, such as curator-placed NFC tags and the TooTeko NFC ring for tactile works. — [CEUR Vol-3622](https://ceur-ws.org/Vol-3622/paper5.pdf)

**Easy Read and sign language in German museums**
- The Kunstpalast (Düsseldorf) app combines AR, audio and video tours with a tour in Leichte Sprache (easy language). The easy-read content was reviewed by an external Easy-to-Read centre (Allgäu/Swabia), which is a good validation pattern. The app is meant to replace loan audio guides. — [Kunstpalast press release 2024](https://kunstpalast.de/wp-content/uploads/2024/08/PM-Erweiterte-Kunstpalast-App-1.pdf); [Kunstpalast easy read](https://www.kunstpalast.de/en/easy-read/); [Kunstpalast app](https://www.kunstpalast.de/en/app/)
- The Deutsches Museum app advertises easy language, German Sign Language (DGS) and audio description content. — [App Store, Deutsches Museum](https://apps.apple.com/de/app/deutsches-museum/id1402601314)

**Sensory and autism-friendly provision**
- Melbourne Museum's sensory map colour-codes quiet and busy areas. Low-sensory spaces are shown in blue, and the map is available as a PDF or laminated copy. — [Museums Victoria](https://museumsvictoria.com.au/melbournemuseum/plan-your-visit/accessibility/the-autism-friendly-museum-draft)
- AMNH publishes floor-by-floor high- and low-sensory maps, with the Sensory Room shown in its Explorer app. — [AMNH sensory resources](https://www.amnh.org/plan-your-visit/accessibility/sensory-resources-for-visitors)
- Social narratives (photo-and-text "what to expect" guides) appear in several formats:
  - Art Institute of Chicago. — [AIC](https://www.artic.edu/visit/accessibility/visitors-with-autism-or-sensory-processing-disorders)
  - Scienceworks, with separate versions for young children, older children, school groups and sleepovers. — [Scienceworks](https://museumsvictoria.com.au/scienceworks/visiting/access/the-autism-friendly-museum)
  - NYU guide. — [NYU Sensory Resources Guide](https://wp.nyu.edu/sensory_resources_guide_for_museums/social-narrative)
- Quiet or sensory-friendly hours:
  - MIT Museum. — [MIT](https://mitmuseum.mit.edu/programs/sensory-friendly-morning)
  - Nova Scotia's Museum of Natural History, Sensory Friendly Sundays with reduced light and sound. — [NS Museum](https://naturalhistory.novascotia.ca/visit-us/sensory-resources)
  - The Met. — [The Met](https://www.metmuseum.org/events/programs/access/visitors-with-developmental-and-learning-disabilities/for-visitors-with-autism-spectrum-disorders)
- A 2026 Pratt IXD project designed sensory access for neurodivergent gallery visits ("at your pace"). — [Pratt IXD 2026](https://ixd.prattsi.org/2026/05/at-your-pace-designing-sensory-access-for-neurodivergent-gallery-visits/)
- I found no dedicated autism-friendly museum app that combines maps, social stories and quiet times. Sensory provision is mostly PDFs and web pages.

**Legal duties (EU)**
- The European Accessibility Act has applied since 28 June 2025, including to non-EU businesses that provide services in the EU. EN 301 549 is the presumptive standard and covers apps and kiosks as well as web. — [Deque EAA FAQ](https://www.deque.com/blog/european-accessibility-act-eaa-top-20-key-questions-answered/); [Acquia](https://www.acquia.com/blog/european-accessibility-act-and-en-301-549-your-complete-compliance-guide)
- Sources conflict on the WCAG version. The current EN 301 549 maps to WCAG 2.1 AA. Level Access says v4.1.1, which incorporates WCAG 2.2 AA, was published in September 2026. I have not verified that against the Official Journal. — [Level Access](https://www.levelaccess.com/topics/laws-and-standards/european-union/european-accessibility-act); [Siteimprove](https://siteimprove.com/en/blog/the-european-accessibility-act-frequently-asked-questions/)
- It is unclear whether a museum's own free guide app is an "EAA service". The EAA covers specific services, such as e-commerce and transport. — [DWT 2025](https://www.dwt.com/insights/2025/07/european-accessibility-act-digital-products)

### Inferences
- An Arabic-first answer to CMHR's ASL/LSQ app would be Iraqi Sign Language video for key relics, filmed with Deaf Iraqi signers rather than hearing interpreters. No source found here shows any Arabic museum app doing this, so it would be a differentiator.
- Bloomberg's automatic switch to a linear text map when VoiceOver is on is cheap to copy. It fits Alqami's existing sensory-notes map.
- Following Miraikan and NaviLens, physical markers (AR or QR codes on plinths and shrine thresholds) can anchor audio description for blind visitors without precise camera aiming. This complements Alqami's AR audio description.
- The Haifa evidence on user-controlled audio speed and volume supports adding speed control to Alqami's headphone-aware narration and Touch to feel.
- Kunstpalast's model of external validation for easy read suggests having Alqami's Arabic Easy read reviewed by an Arabic plain-language or intellectual-disability organisation.
- EAA obligations probably don't bind an Iraqi heritage app directly. Targeting WCAG 2.2 AA and EN 301 549 is still the safest benchmark if Alqami is sold to EU partners or tourists' operators.

### Gaps
- **Smithsonian Guidelines for Accessible Exhibition Design / digital guidelines:** no 2024–2026 text was retrieved.
- **Sign-language avatars** (for example signing 3D avatars in museums): no source was found. CMHR deliberately uses real Deaf signers.
- **iOS Assistive Access (iOS 17+) in museum apps:** no museum example or evaluation was found.
- **Hearing loops or Auracast in museums, 2024–2026:** not searched successfully.
- **OMSI Aira evaluation figures:** the PDF could not be extracted.
- **Miraikan Assist Plus features:** not verified.

## Q2. What are the best family, game and gamification features, and who does them?

### Takeaway
The best 2024–2026 family games are free, story-led quests for ages roughly 6–12. They need no login, keep heads up and eyes on the real object, include a "help me" escape hatch, and ship in the local language first. The Louvre Abu Dhabi's Arabic, English and French web game is the closest analogue to Alqami. Collecting mechanics (stars, gems, stamps, cards) are the common reward. Roblox and Minecraft worlds are used for reach beyond the building.

### Cited Findings

**Louvre Abu Dhabi, "The Secret of the Dome Stars" (2024)**
- A free, location-based game for ages 6–12. Volpi the sand fox asks players to recover 12 stars that power the dome. Each star is guarded by a character in a gallery, and players earn it by solving visual puzzles tied to artworks. — [MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/); [The National, Jul 2024](https://www.thenationalnews.com/arts-culture/art-design/2024/07/24/louvre-abu-dhabi-mobile-game); [Louvre Abu Dhabi page](https://prod-cm.louvreabudhabi.ae/en/online/the-secret-of-the-dome-stars)
- It is a web app with no download or login, opened by QR code or URL. Progress is stored locally on the device, and updates skip app-store review. — [MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/)
- Languages: Arabic, English and French at launch. Chinese and Russian were listed later. — [MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/); [Zawya](https://zawya.com/en/press-release/companies-news/louvre-abu-dhabi-unveils-the-secret-of-the-dome-stars-pwk1v4kg)
- Development:
  - Prototype testing with 19 families and 34 children over 3 days showed the story was too complicated, so it was simplified.
  - Players got stuck, so a "Help Me" button was added.
  - A soft launch in April ran before marketing.
  - The game was built with the studio Mosquito.
  - No completion or usage figures have been published. — [MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/)
- Recommended checks: can families find the first object without staff help, and do the instructions return attention to the collection? Have replacement puzzles ready for objects that go off display. — [MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/)

**National Gallery London, "Keeper of Paintings" franchise**
- "The Palette of Perception" (April 2022, ages 7–11) is a free AR trail. Children look for gems that Claws Monet the cat knocked out of the Keeper's palette. It works largely offline after first load and is played on Level 2. — [App Store](https://apps.apple.com/gb/app/keeper-of-paintings/id1596355310); [Royal Holloway](https://venue.royalholloway.ac.uk/about-us/news/children-help-create-a-magical-augmented-reality-family-trail-for-the-national-gallery); [National Gallery](https://nationalgallery.org.uk/whats-on/keeper-of-paintings/the-keeper-of-paintings-and-the-palette-of-perception)
- Children co-designed the trail with Royal Holloway and Brunel. — [Royal Holloway](https://venue.royalholloway.ac.uk/about-us/news/children-help-create-a-magical-augmented-reality-family-trail-for-the-national-gallery); [Brunel](https://www.brunel.ac.uk/news-and-events/news/articles/Keeper-of-the-Paintings-AR-trail-launches-at-The-National-Gallery)
- "The Mischievous Masterpieces" is a make-your-own-art app in which escaped painting fragments are lured back. Separate terms and conditions for adults signal a parent-gated design. — [National Gallery](https://nationalgallery.org.uk/whats-on/keeper-of-paintings/the-keeper-of-paintings-and-the-mischievous-masterpieces); [T&Cs for adults](https://www.nationalgallery.org.uk/whats-on/keeper-of-paintings/the-keeper-of-paintings-and-the-mischievous-masterpieces/terms-and-conditions-for-adults-keeper-of-paintings-and-the-mischievous-masterpieces-app)
- "The Keeper Council" on Roblox has players rise in rank from Apprentice to High Keeper through quests. There is also "Canvas Quest". — [National Gallery Roblox press release](https://nationalgallery.org.uk/about-us/press-and-media/press-releases/curate-your-own-art-collection-as-a-keeper-of-paintings-national-gallery-creates-immersive-experience-for-families-on-roblox); [Canvas Quest](https://nationalgallery.org.uk/whats-on/keeper-of-paintings/the-keeper-of-paintings-canvas-quest)

**SAAM, "The Temple of Invention" AR (2024–2025)**
- An AR experience styled as a Victorian paper theatre, in which players uncover inventors and the history of the Patent Office building. It ran on loan devices from 18 April to 16 May 2024, then moved into the Smartify guide, which also has a Family Tour. — [SAAM release](https://americanart.si.edu/node/67404); [Smartify case study](https://smartify.org/partners/case-studies/ar-game-smithsonian-american-art-museum)
- KPIs tracked were take-up rate, completion rate and NPS. Take-up and completion "surpassed initial goals" and NPS is "consistently high", but no figures were published. — [Smartify case study](https://smartify.org/partners/case-studies/ar-game-smithsonian-american-art-museum)
- Smithsonian also runs Adventure Lab location-based quests. — [Smithsonian Adventure Lab](https://www.si.edu/mobile/adventurelab)

**Roblox and Minecraft museum worlds**
- Museums with Roblox games:
  - National Gallery (Keeper Council). — [National Gallery](https://nationalgallery.org.uk/about-us/press-and-media/press-releases/curate-your-own-art-collection-as-a-keeper-of-paintings-national-gallery-creates-immersive-experience-for-families-on-roblox)
  - Museum of Science Boston (Museum of Science Tycoon). — [MOS](https://www.mos.org/game/museum-science-tycoon-press)
  - Franklin Institute (CurioCity). — [Technical.ly](https://technical.ly/civic-news/franklin-institute-roblox-metaverse)
  - Computer History Museum (TechQuest, grades 3–8). — [CHM](https://computerhistory.org/families-community-groups)
- YouTube's August 2025 Roblox museum included a scavenger hunt that rewards limited-edition avatar items. — [Tubefilter](https://www.tubefilter.com/2025/08/07/youtube-memorializes-robloxs-trillion-views-with-a-metaverse-y-museum/)
- Minecraft Education hosts virtual museum re-creations for students. — [Minecraft Education](https://education.minecraft.net/nb-no/blog/enter-vast-virtual-museums-in-minecraft)
- No museum-run Roblox or Minecraft world in this search published visitor or learning numbers.

**Collecting and stamp mechanics**
- Consumer "museum passport" apps such as MuPa (Washington DC) give a hand-drawn stamp for each of 50+ museums and carry no ads. — [App Store, MuPa](https://apps.apple.com/us/app/mupa/id6748591797)
- Escape-room apps: Mia (Minneapolis Institute of Art) released one aiming for "surprise and delight". The article date was not verified and is likely before 2024. — [Star Tribune](https://www.startribune.com/minneapolis-institute-of-art-aims-for-surprise-and-delight-with-new-escape-room-app/501581891)

### Inferences
- Alqami's relic hunt and family quests already fit the Dome Stars pattern. The cheap, proven additions are a "Help me" hint ladder, replacement puzzles for relics that are off display or behind a closed shrine, a clear first object that needs no staff, and simplifying the story after testing with real Karbala families.
- Alqami's collectible cards map onto the stars, gems and stamps reward that every leader uses. A fixed set (for example "collect the 12") gives a clear completion goal, unlike an open-ended XP system.
- A Roblox or Minecraft world of Karbala heritage would reach diaspora children but adds moderation and child-safety burdens. It is lower priority than on-site play.

### Gaps
- **Edo-Tokyo Museum card collecting, Korean museum stamp tours (스탬프 투어), MINT Museum AR cards:** the English searches returned nothing. Searches in Japanese or Korean are needed.
- **School-group tools** (teacher dashboards, class codes): not covered in this pass.
- **Photo challenges and "pose like the statue" precedents:** no source was found.
- **Pokémon GO-style museum hunts:** no specific 2024–2026 example was found.

## Q3. What is the evidence that these features work (completion, repeat visits, dwell time, learning)?

### Takeaway
The evidence is thin and mostly small or self-reported. Gamification reliably raises engagement and the reward feeling. Its effect on measured learning is weaker or mixed, and dwell-time evidence from physical museums is almost absent. Museums rarely publish completion data: SAAM and Louvre Abu Dhabi did not. For accessibility, small controlled studies support user-controlled audio, tangible interfaces and spatial audio navigation.

### Cited Findings
- A comparison of gamified and non-gamified mixed reality (Journal of Heritage Tourism, 2024, Wieng Yong House Museum, Thailand) found that gamification notably raised the reward dimension of engagement. Its effects on other motivation dimensions, overall engagement and learning outcomes were less pronounced. — [Tandfonline JHT 19(6)](https://www.tandfonline.com/doi/abs/10.1080/1743873X.2024.2351852)
- A companion study of a gamified VR digital twin at the same museum (Heritage, 2024) found that the effect on learning outcomes "may not be as profound". — [Heritage 7(4)](https://doi.org/10.3390/heritage7040089)
- Gamification in VR museums (Informatics, 2025) examined hedonic and eudaimonic outcomes in heritage learning. — [Informatics 12(1)](https://doi.org/10.3390/informatics12010027)
- A gamified virtual museum for tourists (TEM Journal, November 2024) reported higher engagement and more time spent interacting with exhibits. — [TEM Journal](https://www.temjournal.com/content/134/TEMJournalNovember2024_3359_3372.pdf)
- A 2026 study (Current Issues in Tourism / tandfonline) took an affordance perspective on gamification in digital museum experiences. A related 2026 survey of 252 visitors reported that immersion and gamification significantly improve perceived learning, which is self-reported. — [Tandfonline 2026](https://www.tandfonline.com/doi/full/10.1080/13683500.2026.2657925); [IJRISS 2026](https://rsisinternational.org/journals/ijriss/uploads/vol10-iss2-pg4771-4780-202603_pdf.pdf)
- SAAM and Smartify track take-up, completion and NPS on a live dashboard. Results "surpassed initial goals", but no figures were released. — [Smartify](https://smartify.org/partners/case-studies/ar-game-smithsonian-american-art-museum)
- Louvre Abu Dhabi's only published evidence is formative (19 families and 34 children). No usage metrics have been released. — [MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/)
- Accessibility evidence:
  - Spatial audio navigation was preferred and more effective (n=7 blind participants). — [IBM Research](https://research.ibm.com/publications/direct-or-immersive-comparing-smartphone-based-museum-guide-systems-for-blind-visitors)
  - Tangible interfaces with audio controls improved usability, independence and satisfaction. — [Haifa](https://cris.haifa.ac.il/en/publications/enhancing-museum-accessibility-for-blind-and-low-vision-visitors-/)
  - EMusA results are still pending. — [CEUR](https://ceur-ws.org/Vol-4206/PATCH-05.pdf)

### Inferences
- Alqami should set its own KPIs from day one, following SAAM's take-up, completion and NPS: quest completion rate, hint-button use per stage, and object-looking time against screen time. Large published benchmarks don't exist.
- Rewards alone raise engagement but not learning. Puzzles should make players look at the actual relic or inscription, as Dome Stars' visual puzzles do, rather than tapping through quiz screens.

### Gaps
- No 2024–2026 study with repeat-visit data for a museum game was found.
- No controlled study of museum-app leaderboards was found.
- No study of badge or XP effects in physical museums was found.
- No published CHI, W4A or IJHCI 2024–2026 paper specifically on museum gamification was surfaced. More targeted academic searching is needed.

## Q4. What should Alqami avoid (leaderboards, accounts, COPPA), and what design patterns follow?

### Takeaway
The leading family games deliberately avoid accounts and logins and store progress on the device. COPPA applies to the child-directed sections of a general-audience app, and third-party links, ads, social plug-ins and personal data from under-13s create obligations. No source found directly evaluates leaderboards in museum apps. The privacy and manipulative-design literature argues against public, social leaderboards for children.

### Cited Findings
- Dome Stars needs no download or login and stores progress locally on the device. — [MuseumNext](https://www.museumnext.com/article/museum-gaming-with-the-secret-of-the-dome-stars-at-louvre-abu-dhabi/)
- The Miraikan Assist listing says no data is collected. — [App Store](https://apps.apple.com/au/app/id6742645282)
- COPPA covers collecting personal information from under-13s. If a general-audience app has a section directed to children, COPPA applies to that section. — [FTC COPPA FAQ](https://ftc.gov/tips-advice/business-center/guidance/complying-coppa-frequently-asked-questions); [FTC six-step plan](https://www.ftc.gov/business-guidance/resources/childrens-online-privacy-protection-rule-six-step-compliance-plan-your-business)
- Checklists for children's apps flag links out of the app, social media integration and advertising, and third-party SDKs must be checked for compliance. — [ACT family app privacy checklist](https://actonline.org/family-app-privacy/)
- EPIC cites a study finding that 80% of apps used by 3–5-year-olds had manipulative design features. State laws (age-appropriate design codes) increasingly regulate design as well as data. — [EPIC](https://epic.org/issues/data-protection/childrens-privacy/)
- Age assurance is hard with shared family devices and multi-user profiles. — [ESRB Privacy Certified 2025](https://esrb.org/privacy-certified-blog/the-abcs-of-the-2025-privacy-playground-age-assurance-bots-and-coppa)
- The National Gallery publishes separate adult terms for its children's app. — [National Gallery T&Cs](https://www.nationalgallery.org.uk/whats-on/keeper-of-paintings/the-keeper-of-paintings-and-the-mischievous-masterpieces/terms-and-conditions-for-adults-keeper-of-paintings-and-the-mischievous-masterpieces-app)

### Inferences (design patterns for Alqami)
- Store all game progress on the device. Use no accounts and no analytics SDKs inside the family and child sections. Any sharing or export of cards goes through a parent gate.
- Replace leaderboards with family-internal or personal goals ("you found 9 of 12 relics") and cooperative quests. This avoids comparison with strangers, which is a social or manipulative feature regulators are targeting.
- Common winning patterns:
  - A single narrative guide character (Volpi the fox, Claws Monet the cat). Alqami could use a local animal or character.
  - A fixed collection target.
  - A "Help me" hint ladder.
  - Heads-up puzzles that need the real object.
  - Offline-capable after first load.
  - Arabic first, then English and others.
  - Co-design with local children.
- For accessibility, the patterns are:
  - Automatic linear text map under VoiceOver.
  - Sign-language video by Deaf community signers.
  - Externally validated Easy read.
  - Free geofenced remote visual interpreting (Aira-style, or Be My Eyes) covering the journey from parking to shrine.
  - Distance-readable markers for blind wayfinding.
  - User-controlled audio speed.
  - Sensory maps plus social-story "what to expect" content, including crowd and quiet-time guidance. This matters especially for Karbala pilgrimage peaks.

### Gaps
- There is no museum-specific study of leaderboard harms or benefits.
- Iraqi law on child data and accessibility was not researched. The applicable local regime is unknown.
- GDPR-K and UK Age-Appropriate Design Code specifics for museum apps were not retrieved in this pass.
