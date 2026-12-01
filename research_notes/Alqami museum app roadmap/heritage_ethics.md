# Ethics and Standards for Alqami: AI Reconstruction, 3D Heritage, AI-Voiced Figures, Iraqi and Shia Heritage

Research date: 1 December 2026. Budget-limited pass (~15 tool calls). Many findings come from search snippets and secondary summaries. These are flagged where relevant.

## 1. Authenticity and transparency in 3D heritage (London Charter, Seville Principles, paradata, uncertainty)

### Takeaway
The London Charter (2006) and the Seville Principles (its archaeology-specific extension) are the reference frameworks. Their core demands are documented sources, documented methods (paradata), and a clear distinction between evidence and hypothesis. Uncertainty is usually shown with source-based false-colour scales, but no single standard scale exists. For Alqami, a single-photo AI reconstruction is the most hypothetical tier of 3D content. It must be labelled as such and never presented as equivalent to a scan.

### Cited Findings
- The London Charter sets out principles for the "technical and intellectual transparency" of 3D visualisation in heritage, and has shaped the field since 2006 — [London Charter intro](https://www.londoncharter.org/introduction.html)
- The Charter has six principles — [London Charter principles](https://www.londoncharter.org/principles.html):
  1. Implementation: the principles apply wherever computer visualisation is used in heritage.
  2. Aims and methods: use visualisation only where it is "the most appropriate available method for that purpose".
  3. Research sources: sources must be "identified and evaluated in a structured and documented way".
  4. Documentation: methods and outcomes must be "documented and disseminated" in enough detail for others to understand and assess them.
  5. Sustainability.
  6. Access.
- The Seville Principles (International Principles of Virtual Archaeology) adopt the London Charter as their theoretical framework. They add criteria for measuring the quality of virtual-archaeology projects. The principles include authenticity, historical rigour and scientific transparency — [CIPA, López-Menchero Grande, "The principles of the Seville Charter"](https://www.cipaheritagedocumentation.org/wp-content/uploads/2018/12/López-Menchero-Grande-The-principles-of-the-Seville-Charter.pdf); [Indiana VWHL Seville Principles page](https://vwhl.luddy.indiana.edu/sevillePrinciples/index.html) (returned 404 when fetched)
- Beacham (2011, Virtual Archaeology Review) argues that paradata, as defined by the London Charter, supports scholarly integrity in 3D reconstruction. It helps avoid unverified "media hype" that can discredit such work — [DOAJ, Virtual Archaeology Review](https://doaj.org/article/021099954c9949b9afe6885e61e81efe)
- A 2021 Open Archaeology paper reports two problems — [Leiden repository](https://scholarlypublications.universiteitleiden.nl/access/item%3A3634226/view) (via search snippet):
  - The charters have been inconsistently addressed and rarely implemented.
  - The London Charter can be restrictive to creative reconstructive practice.
- Uncertainty visualisation work by the Apollonio group at the University of Bologna:
  - A source-based false-colour shading method for hypothetical 3D models, applied at urban scale to Piazza delle Erbe, Verona (2024) — [Unibo PDF](https://cris.unibo.it/retrieve/aee52d4e-fbda-42b1-b20d-5e785f73afea/Verona%20heritage%20Piazza%20delle%20Erbe%20Case%20Study.pdf)
  - A seven-level source-based false-colour scale, with average-uncertainty coefficients (AU_V, AU_VR), released as an open-access plugin (2025) — [Apollonio et al. 2024, Quantifying Uncertainty](https://cris.unibo.it/retrieve/3dd63964-1196-4ebc-98c1-e20fa5cc13da/2024_ApollonioEtAl_QuantifyingUncertainty.pdf); [MDPI Heritage](https://mdpi.com/2571-9408/7/1/23)
- Many uncertainty scales have been proposed "without reaching a standard so far" — [Cazzaro, OAPEN](https://library.oapen.org/bitstream/20.500.12657/86671/1/997-1007_CAZZARO.pdf)

### Inferences
- Alqami should give every 3D model a provenance tier, shown as a persistent badge in the viewer and in AR:
  - (a) Photogrammetry or scan from the real object, with the source institution named
  - (b) Artist or scholar reconstruction from multiple sources
  - (c) AI-generated from a single photo
  - (d) Hypothetical or illustrative
- Single-photo AI models invent the unseen sides (back, base, interior). The app could offer a "certainty view" toggle that tints the inferred surfaces in a false-colour scale like Apollonio's, or simply states "back and sides AI-inferred".
- A paradata record per model would satisfy London Charter principles 3 and 4. It should include:
  - the source photo(s) and their photographer and licence
  - the model or tool used and its version
  - the date
  - any human edits
  - who reviewed it
  - known deviations
- Monuments rebuilt from imagination (for example, a shrine before a historical event) should state the evidence base. Examples are old photos, travellers' descriptions and archaeological plans.

### Gaps
- The Seville Principles full text was not retrieved; the Indiana page returned 404. Wording of principles 4 (authenticity) and 7 (scientific transparency) should be checked against sevilleprinciples.com.
- How leading projects label scans versus reconstructions in public apps was not researched. Candidate examples are the Smithsonian Voyager, British Museum Sketchfab and Factum Arte.

## 2. AI-generated content in museums, AI voices of historical figures, consent, EU AI Act

### Takeaway
Sector bodies are moving towards AI governance, but detailed, binding museum guidance on synthetic historical figures does not yet exist. The firmest hard-law reference is EU AI Act Article 50, in force from August 2026. It requires clear disclosure of deepfakes (synthetic audio, image or video resembling real persons) at first exposure. Even artistic and creative works must disclose, though in a lighter form. For recently deceased figures such as al-Jawahiri (d. 1997) and al-Waili (d. 2003), the consensus in the ethics literature is clear labelling, scripts grounded in their documented words, and consultation with families or estates. No settled legal norm was found.

### Cited Findings
- ICOM adopted a revised Code of Ethics for Museums on 25 June 2026 that explicitly addresses digital technologies. Implementation guidelines are still to come — [AVICOM Newsletter Aug 2026](https://avicom.mini.icom.museum/?p=5893) (secondary)
- The 40th ICOM General Assembly (Dubai, 2025) passed a resolution on an "Equitable, Ethical, and Sustainable Digital Future" — [ICOM](https://icom.museum/en/news/the-40th-icom-ordinary-general-assembly-adopts-six-resolutions-shaping-the-future-of-museums/). It recommends an ICOM Working Group on Digital Ethics and AI.
- The UNESCO–ICOM global survey covered 400+ museums in 90 countries — [UNRIC](https://unric.org/en/unesco-icom-global-survey-finds-museums-embracing-ai-but-governance-and-capacity-lag-behind/):
  - 57% already use AI, while 55% have no AI policy.
  - Accuracy, copyright and data protection are the top concerns.
  - The survey dates differ between sources.
- The UNESCO 2021 Recommendation on the Ethics of AI is the expected reference framework. It covers human rights and dignity, transparency, fairness, sustainability and human oversight — [AVICOM](https://avicom.mini.icom.museum/?p=5893)
- Example policies — [AVICOM](https://avicom.mini.icom.museum/?p=5893):
  - Logi Museums (Tampere) has Ethical AI Guidelines focused on authenticity and public trust.
  - Some museums ban generative AI for texts and images outright.
- AAM published "Beyond the IT Office: Solving for Ethical AI in Cultural Institutions" (May 2025) — [AAM](https://www.aam-us.org/2025/05/30/beyond-it-solving-for-ethical-ai/) (not fetched)
- **EU AI Act Article 50** (all points from law-firm analysis, [Orrick, Aug 2026](https://www.orrick.com/en/Insights/2026/08/EU-AI-Act-Transparency-Obligations-for-AI-Generated-Content-Article-50)):
  - Art. 50(4) requires deployers of deepfakes to disclose that content "has been artificially generated or manipulated". A deepfake is content resembling existing persons, places or events that "would falsely appear to a person to be authentic".
  - Disclosure must be clear, distinguishable, accessible and made no later than first exposure. End credits alone are insufficient.
  - For evidently artistic, creative or fictional works, disclosure is "limited to disclosure of the existence of such generated or manipulated content", made "in an appropriate manner that does not hamper the display or enjoyment of the work". "Ambiguous content does not qualify." Personality and data-protection rights must still be safeguarded.
  - AI-generated text published to inform the public on matters of public interest must be disclosed, unless a named person or entity has substantive human review or editorial responsibility.
  - Art. 50(1) requires providers of systems that interact directly with people, such as chatbots, to tell users they are talking to AI unless this is obvious. The Commission Guidelines (20 July 2026) say the "obvious" exception should be read restrictively.
  - **Code of Practice icons:** three optional EU icons, "AI GENERATED", "AI MODIFIED" and a basic "AI". The icons are optional, but the labelling duty is not.
  - **Code of Practice audio rule:** a short audible disclaimer at the start, repeated at intervals for long-form or live audio, plus a visual disclosure where a screen exists.
- Timeline — [Bundesnetzagentur](https://bundesnetzagentur.de/EN/Areas/Digitalisation/AI/04_Transparency/code_of_practice/start.html); [DLA Piper](https://www.dlapiper.com/en-at/insights/publications/2026/07/what-the-eus-new-code-of-practice-means); [EC](https://digital-strategy.ec.europa.eu/en/policies/code-practice-ai-generated-content):
  - Code of Practice published 10 June 2026.
  - Article 50 applies from 2 August 2026.
  - Generative systems already on the market have until 2 December 2026, a Digital Omnibus transitional period per secondary sources.
  - Interoperable detection target: 2 February 2027.
- Ethics literature on recreating the dead:
  - Consent is the central problem because the dead cannot give it. Estates and executors effectively "guess" — [CBC](https://www.cbc.ca/lite/story/1.6132738)
  - Synthetic voices must be labelled as recreations, and scripts should draw on words from historical records — [MyHeritage blog](https://articles.myheritage.com/blog/the-voice-from-the-past-unpacking-the-ethics-of-ai-generated-ancestor-audio) (industry source)
  - An AoIR 2025 paper describes co-designing a toolkit for museums and historic sites creating "AI afterlives" — [SPIR/AoIR](https://spir.aoir.org/ojs/index.php/spir/article/download/15186/12265/93875)
  - An ICCV 2025 workshop paper argues for consent, mandatory labelling and the principle that AI may "serve but never fabricate" artistic intent — [Zhang, ICCVW 2025](https://openaccess.thecvf.com/content/ICCV2025W/WCCA/papers/Zhang_Preservation_vs._Fabrication_An_Ethical_Framework_of_Consent_Transparency_and_ICCVW_2025_paper.pdf)
  - A study of 50 "AI resurrection" companies found meaningful consent is often absent, and decisions are left to families, firms or institutions — [IFLScience](https://www.iflscience.com/artificial-intelligence-resurrections-are-becoming-big-business-but-who-really-benefits-from-bringing-back-the-dead-85040)
  - LJMU paper "Digital Immortality in Palaeoanthropology and Archaeology: The Rise of the Postmortem Avatar" — [LJMU](https://researchonline.ljmu.ac.uk/id/eprint/25183/1/Digital%20Immortality%20in%20Palaeoanthropology%20and%20Archaeology%20The%20Rise%20of%20the%20Postmortem%20Avatar.pdf)
- Iraqi copyright: Law No. 3 of 1971, amended by CPA Order 83 (2004), protects economic rights for life plus 50 years — [WIPO Lex](https://www.wipo.int/wipolex/en/legislation/details/10345); [Wikimedia Commons Iraq](https://commons.wikimedia.org/wiki/Commons:Copyright_rules_by_territory/Iraq). The Kurdistan Region has had its own law since 2013 — [Al Tamimi](https://www.tamimi.com/law-update/december-2019-january-2020/articles/copyright-protection-in-iraqi-kurdistan/). Commons notes ambiguity about transitional terms.

### Inferences
- **Copyright exposure by figure** (under life plus 50):
  - al-Jawahiri (d. 1997): his poems remain under copyright in Iraq until about 2047.
  - al-Waili (d. 2003): his works, including published sermons and poetry, remain under copyright until about 2053.
  - al-Mutanabbi (d. 965): public domain.
  - Having an AI voice recite or paraphrase al-Jawahiri or al-Waili texts likely needs estate or heir permission. This is separate from the ethical case for consent.
- **Al-Waili is also a religious figure** (a khatib, or religious orator). Synthesising his voice delivering religious content is more sensitive than a poet persona. Recommended practice is to:
  - get the family's written consent
  - have religious authorities review any scripts
  - not let the persona answer religious-ruling (fiqh) questions or generate new sermons
  - prefer authentic archival recordings where they exist
- **Persona design rules:**
  - Speak first-person only from verified, cited texts; label paraphrase and improvisation.
  - Give an audible and visual "AI recreation" disclosure at the start of each session, with a persistent badge. This matches the EU Code of Practice audio rule even though Iraq is outside EU jurisdiction.
  - Don't put opinions on contemporary politics or religion in their mouths.
  - Include a "what is real" panel listing the sources.
- **Jurisdiction:** EU Article 50 binds only if the app is offered in the EU. App Store distribution to the EU likely triggers it. It is still a useful best-practice benchmark for Iraq.
- **Gemini Live and floating characters:** an interactive AI character falls under the Art. 50(1) chatbot disclosure (a provider duty) and the 50(4) deepfake voice disclosure (a deployer duty).

### Gaps
- The Museums Association (UK) and AAM AI guidance were not fetched, so their specific wording is not captured.
- The text of the UNESCO Recommendation was not fetched.
- I found no Iraqi law on personality or post-mortem image rights, and no Iraqi AI regulation.
- I found no information on the estates or heirs of al-Jawahiri or al-Waili, or whether they have objected to AI uses.
- No Article 50 penalty figures were captured (the source omitted them).

## 3. Religious and cultural sensitivity: Shia shrine collections, Qur'an, holy figures, working with Al-Abbas Holy Shrine / Al-Kafeel Museum

### Takeaway
Al-Kafeel Museum (opened 2009) belongs to the al-Abbas Holy Shrine. It is part of a large shrine heritage apparatus that runs its own manuscript restoration and imaging centres, so digitising or depicting its objects needs the shrine's permission and review. Leading Shia maraji discourage or forbid depicting the Imams. Sistani's office says such images should be avoided as far as possible and replaced with the Imams' sayings. An app should therefore never generate faces or voices of the Imams or of al-Abbas.

### Cited Findings
- Al-Kafeel Museum:
  - It opened in 2009 and is among the first museums at Iraq's holy shrines — [Imam Hussain Shrine news](https://imamhussain.org/english/51511)
  - It holds tens of thousands of artefacts, many from the Qajar era, including metalwork — [IASJ study 2026](https://iasj.rdd.edu.iq/journals/uploads/2026/04/12/822ce7d4be54b7c9da9ab881bb486f3b.pdf)
  - It also holds antique weapons and carpets — [Shafaqna weapons](https://en.shafaqna.com/147905/photos-al-kafeel-museum-displays-thousands-of-antique-weapons/); [Shafaqna carpets](https://en.shafaqna.com/103890/modern-methods-for-storing-carpets-in-the-al-kafeel-museum/)
- The shrine's manuscript work:
  - The shrine runs a manuscript restoration centre that has restored historic Qur'ans — [Shafaqna](https://en.shafaqna.com/116406/a-historical-quran-related-to-more-than-200-years-ago-restorated-by-the-center-for-the-restoration-and-conservation-of-manuscripts-photos/)
  - It runs a Centre for Manuscripts' Imaging and Archive — [alkafeel.net](https://alkafeel.net/library/news/view.php?id=166)
  - It hosts an International Al-Kafeel Conference for Museums — [alarbaeen.ir](https://www.alarbaeen.ir/en/news/6216/completion-of-preparations-for-the-second-international-al-kafeel-conference-for-museums)
  - It exhibited rare manuscripts in Cairo — [alarbaeen.ir](https://alarbaeen.ir/en/news/7634/the-al-abbass-p-holy-shrine-holds-an-exhibition-of-rare-documents-and-manuscripts-for-the-first-time-at-the-level-of-the-holy-shrines-in-cairo)
  - It holds parts of al-Abbas's dome damaged by the former regime — [alarbaeen.ir](https://alarbaeen.ir/en/news/8017/parts-of-the-dome-of-aba-al-fadl-al-abbas-peace-be-upon-him-which-was-attacked-by-the-former-regime)
  - It has a documentary archive of 900+ Iraqi historical newspapers — [alarbaeen.ir](https://alarbaeen.ir/en/news/7687/the-al-abbasas-holy-shrine-develops-its-documentary-archive-with-more-than-900-iraqi-historical-newspapers)
  - It has a Library and House of Manuscripts — [Wikipedia](https://en.wikipedia.com/wiki/Library_of_Al-Abbas_Holy_Shrine)
- Rulings on depicting the Imams (Wikipedia-derived, not checked against the primary Sistani Q&A) — [Wikipedia: Shi'ite iconography](https://en.wikipedia.org/wiki/Shi%27ite_iconography); [Sistani Q&A](https://www.sistani.org/english/qa/01292/); [Islamquest](https://www.islamquest.net/en/archive/fa694):
  - Sistani is reported as saying images of the Imams "should be prevented in the best possible manner". He is also reported as saying they should be "replaced with their wise words and noble sayings".
  - Wahid Khorasani is listed as forbidding depictions in any medium.
  - Makarem Shirazi is listed as not permitting pictures ascribed to the Prophet or Imams, while saying existing ones should not be disrespected.
- Sistani's Code of Practice for Muslims in the West allows drawing non-sculpted figures, and says sculpting living beings should be avoided as a precaution — [sistani.org](https://sistani.org/english/book/46/2075). This bears on 3D figurative models.
- Sistani's office has rejected use of his own image on banners — [Iraqi News, Nov 2026](https://www.iraqinews.com/iraq/ayatollah-sistani-office-rejects-use-of-image-on-banners/). This suggests sensitivity even about living religious authorities.

### Inferences
- **Hard rules for Alqami:**
  - No AI-generated faces, bodies or voices of the Prophet, Imams, al-Abbas or Ahl al-Bayt.
  - Use calligraphy, their documented sayings, or architecture instead.
  - Avoid AR "floating characters" that resemble holy figures.
  - Use honorifics in text: (ع) / "peace be upon him" for al-Abbas and the Imams, and ﷺ for the Prophet.
- **Sculptural 3D:** Sistani's precaution on sculpting living beings suggests extra care with 3D figurative models (human or animal figurines). Ancient Mesopotamian figurines are widely shown in Iraqi museums, but an advisory from shrine scholars would be prudent.
- **Qur'an manuscripts:**
  - Show them only with shrine permission.
  - Don't place them in playful AR contexts (on the floor, with game mechanics or with music).
  - Don't AI-"complete" missing Qur'anic text, which would risk generating erroneous scripture.
  - Use authentic recitation rather than AI-synthesised recitation, unless religious authorities approve.
- **Working with the Al-Abbas Holy Shrine:**
  - Seek a written agreement covering imaging rights, which objects may be reconstructed, review and approval of descriptive text in Arabic and English, credit lines, and takedown.
  - The shrine's own imaging centre may supply authoritative photos, which is better than AI-from-single-photo.
- **Language:** follow the shrine's own descriptive terminology, and avoid sectarian framing.

### Gaps
- I found no published Al-Kafeel Museum or shrine policy on photography, 3D scanning, digital reproduction or licensing. It is necessary to contact the shrine directly. The official sites (alkafeel.net) were only partially seen.
- The primary Sistani Q&A text on images of the Imams was not retrieved in full.
- I found no fatwa specifically on AI voice synthesis of religious scholars or Qur'an recitation. This needs consultation with the shrine or marja' offices.
- Guidance on displaying Qur'an manuscripts in digital or AR form was not found from an authoritative source.

## 4. Provenance and repatriation context for Iraqi antiquities

### Takeaway
Iraq has an active, well-publicised repatriation programme. Reported recoveries since 2003 are 27,000 to 40,000+ objects, depending on the source. Major Western museums, including the Met, have returned looted Mesopotamian objects as recently as 2025 after criminal investigations. An app that shows Iraqi antiquities held abroad should present ownership history honestly, including gaps and disputed or repatriated status.

### Cited Findings
- **The Met's May 2025 repatriation** of three Mesopotamian objects, collectively valued at $500,000 — [The Art Newspaper](https://www.theartnewspaper.com/2025/05/22/metropolitan-museum-repatriates-three-mesopotamian-antiquities-iraq):
  - The objects were a votive terracotta male head (c. 2000–1600 BC), a terracotta female head, and an alabaster ram-supported vessel (c. 2600–2500 BC).
  - The male head was looted from Isin in the 1960s, reached Robin Symes in 1971 and was sold to the Met in 1972.
  - The vessel was offered by trafficker Nicolas Koutoulakis in 1956.
  - The returns came through the Manhattan DA's investigation of Symes.
  - Since 2017 the DA has seized at least 130 allegedly looted artefacts from the Met.
  - The Met created a head of provenance research post in May 2024 and expanded that team from 6 to 11.
- The Met also returned a roughly 4,500-year-old ibex statue to Iraq in October 2025 — [The National](https://www.thenationalnews.com/news/mena/2025/10/01/new-yorks-met-museum-sends-4500-year-old-statue-of-ibex-home-to-iraq) (headline only)
- Iraq's Ministry of Culture reported 40,000+ stolen artefacts retrieved since 2003 (Oct 2025) — [The New Arab](https://www.newarab.com/news/iraq-recovers-over-40000-stolen-artefacts-taken-2003)
- Another report gives 27,000 relics returned to the National Museum of Iraq — [Rudaw](https://www.rudaw.net/english/middleeast/iraq/110320252). The figures conflict.
- Other 2025 returns: from Japan and Switzerland (Feb 2025) — [Africanews](https://www.africanews.com/2025/02/11/iraq-recovers-ancient-artifacts-from-japan-and-switzerland/); six clay tablets from Turkey (2025) — [Shafaq](https://shafaq.com/en/society/Iraq-reclaims-Mesopotamian-artifacts-in-Turkish-handover)
- The US is reported to have returned 17,000 artefacts looted after the invasion — [Asharq Al-Awsat](https://english.aawsat.com/home/article/3112946/iraq-says-us-return-17000-artifacts-looted-after-invasion)
- Iraq has exhibited artefacts returned by the US and other countries — [Arab News](https://www.arabnews.pk/node/2545706)

### Inferences
- **Provenance panel for each object:**
  - current holder
  - findspot or excavation, if known
  - chain of ownership with dates
  - export date relative to Iraqi law and the 1970 UNESCO Convention
  - flags such as "provenance gap", "repatriated to Iraq (year)" and "subject of claim"
- Use the holding museum's published provenance text verbatim with attribution, rather than AI-summarised versions, which could introduce errors.
- **Open-access objects:** for Met ANE objects, check the current status before building models. Repatriated items may remain in Open Access image sets but are no longer held by the Met.
- **Framing:** describe the 2003 Iraq Museum looting and ISIS-era destruction factually. Credit the Iraq Museum and the State Board of Antiquities and Heritage (SBAH) where objects are in Iraqi custody.
- **Reconstructions:** reconstructing objects that were looted or destroyed is sensitive. Label them clearly, and avoid implying the object is safe or present.

### Gaps
- The text of Iraq's Antiquities and Heritage Law No. 55 of 2002 was not found. Its rules on photographing or reproducing antiquities, and SBAH permission requirements for digital reproduction, are unknown.
- The 2003 Iraq Museum looting figures (commonly ~15,000 objects) were not sourced in this pass.
- No 2026 repatriation news was confirmed.

## 5. Open licensing, crediting, and privacy for camera, face and hand tracking

### Takeaway
CC0 3D heritage is plentiful through Smithsonian Open Access and Sketchfab's cultural-heritage public domain programme. Credit is courteous even when CC0 does not legally require it. For CC-BY models, attribution of the creator, title, source and licence is mandatory. On iOS, Apple forbids using ARKit and other face- or depth-mapping data for advertising or data mining. Any camera frames sent to a third-party AI (for example Gemini Live) must be disclosed and consented to.

### Cited Findings
- **Smithsonian Open Access** launched 25 Feb 2020 with 2.8M 2D and 3D assets under CC0, downloadable in glTF — [Smithsonian Open Access](https://www.si.edu/openaccess); [Smithsonian Magazine](https://www.smithsonianmag.com/smart-news/you-can-now-download-1700-free-3-d-models-cultural-heritage-artifacts-180974308/)
- **Sketchfab's public-domain (CC0) dedication** for 3D cultural heritage launched with 27 organisations from 13 countries, including the Smithsonian — [Sketchfab blog](https://sketchfab.com/blogs/community/sketchfab-launches-public-domain-dedication-for-3d-cultural-heritage); [Hyperallergic](https://hyperallergic.com/1700-3d-models-of-cultural-heritage-objects-now-available-in-public-domain)
- **Apple App Store rules:**
  - Data from depth or facial-mapping tools (ARKit, Camera APIs, Photo APIs) may not be used for advertising or use-based data mining, including by third parties — [ifun.de report on guideline update](https://www.ifun.de/neue-app-store-richtlinien-gesichtserkennung-nicht-fuer-werbezwecke-113029/); [pxlnv summary](https://pxlnv.com/linklog/app-review-face-id-arkit/)
  - Developer-forum quotes of 5.1.1(i) and 5.1.2(i) indicate apps must disclose data sent to third parties, including third-party AI services, name the recipient and obtain permission — [Apple Developer Forums](https://developer.apple.com/forums/thread/815109) (forum quotes, not official text)
  - Privacy "nutrition labels" are required — [Apple App privacy details](https://developer.apple.com/support/app-privacy-on-the-app-store)
- The UNESCO–ICOM survey identifies copyright and data protection as leading museum AI concerns — [UNRIC](https://unric.org/en/unesco-icom-global-survey-finds-museums-embracing-ai-but-governance-and-capacity-lag-behind/)

### Inferences
- **Credits:** keep a credits and licence manifest per model (source URL, creator, licence, modifications), and show it in the artifact page. For AI-generated models from a photo, credit the photographer and the photo's licence. The derived model can't be more open than its source.
- **Licence choice:** Wikimedia Commons photos are often CC BY-SA. A model derived from them may be considered a derivative that must carry BY-SA. This is uncertain legally and not verified here.
- **Shrine objects:** don't release Al-Kafeel object models under open licences without the shrine's explicit agreement. Treat them as "all rights reserved, used with permission".
- **On-device processing:** keep hand and face tracking on-device, and don't store or upload frames. If camera frames go to Gemini Live or another cloud AI, show explicit consent, an in-session indicator and privacy-policy disclosure. Avoid capturing bystanders' faces in shrine or museum spaces, and consider blurring.
- **EU users:** camera images that identify people are personal data under GDPR. Biometric processing for identification is special-category data, so avoid it entirely.

### Gaps
- The current official text of App Store Guideline 5.1.2, and any Apple rule specific to hand tracking or Vision hand pose, was not retrieved.
- Sketchfab or Smithsonian attribution expectations for CC0 (courtesy credit wording) were not confirmed.
- No Iraqi data protection law was researched. Iraq is not known to have a comprehensive data protection law, but this was not verified.
- Wikimedia Commons' position on 3D derivatives of photos was not researched.
