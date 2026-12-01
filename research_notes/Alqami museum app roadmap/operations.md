# Museum App Operations: Indoor Positioning, Monetization/Sustainability, Curator Back-Office

Context: a native iOS AR app for the Al-Kafeel Museum (Al-Abbas Holy Shrine, Karbala, Iraq) and remote visitors. Research date: 2026-12-01. About 20 tool calls were used. Several vendor pricing pages could not be read (Immersal, Multiset numbers), and those gaps are flagged below.

## Indoor positioning and proximity-triggered content: which approach, at what accuracy and cost?

### Takeaway
Pick by job. Coarse "which room / which case am I near" works with BLE beacons (cheap, but known to be fragile to maintain). "Pin AR content precisely onto this object" needs a visual positioning approach: ARKit world maps and object/image anchors (free, on-device, no network needed), or a commercial VPS such as Niantic Spatial or Multiset. Apple Indoor Maps (IMDF) costs nothing, but there is no evidence that Iraq is a supported country. UWB and Wi-Fi RTT are not practical for a museum fleet of visitor iPhones. For a museum that already has an AR app, the lowest-cost, offline, private approach is on-device visual recognition plus optional BLE room hints.

### Cited Findings
**BLE beacons (iBeacon)**
- The Philadelphia Museum of Art installed 280 iBeacons throughout the building, all broadcasting continuously, to guide visitors and flag objects with extra content (c. 2015–2017; current status unknown) — [National Arts Program](https://nationalartsprogram.org/news/how-philadelphia-museum-art-changing-way-people-interact-art)
- Brooklyn Museum ASK app lessons:
  - beacons kept falling off walls and were lost to visitors, guards and cleaning crews
  - there was no reliable central management tool, so identifying a beacon meant scanning it for its major/minor values
  - the app detected individual beacons inconsistently, so the developers added logic that weighs every beacon a visitor encounters
  - the app unlocked fully only inside the museum

  — [Brooklyn Museum tech blog: "The Realities of Installing iBeacon to Scale"](https://techblog.brooklynmuseum.org/index.html@p=7275.html); [HappyFunCorp case study](https://happyfuncorp.com/work/brooklyn-museum-expanding-a-beacon-aware-mobile-messaging-platform)
- A 2025 study placed 93 BLE beacons in a real museum, mostly beside artwork labels, for cross-platform smartphone positioning, and released the resulting RSS dataset — [arXiv 2507.01469](https://arxiv.org/pdf/2507.01469)
- A 2025 Sensors paper on cost-efficient RSSI proximity positioning in large museum spaces says BLE can reach meter or sub-meter accuracy, but suffers from multipath fading and non-line-of-sight errors — [PMC12074463](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12074463/)
- At Trowulan Museum (Indonesia), about 25 beacons with trilateration and a Kalman filter were used to build visitor heat maps — [TELKOMNIKA](https://telkomnika.uad.ac.id/index.php/TELKOMNIKA/article/view/14886)
- An Android smart-museum app (Spachos & Plataniotis, 2020) estimated location from BLE RSSI with an on-phone Kalman filter — [arXiv 2001.07686](https://arxiv.org/abs/2001.07686)
- At Foz Côa, camera-based on-device object detection was combined with BLE localization for path guidance (camera recognises the object, BLE supplies position) — summarised in search results for [arXiv 2507.01469 / related](https://arxiv.org/pdf/2507.01469). Attribution is uncertain; verify.

**Apple Indoor Maps Program / IMDF**
- The program targets owners or operators of large public or private venues. Apple charges no fees for registration, for IMDF, or for the indoor positioning service. Venues go through review, and only publicly accessible areas are shown — [Apple Indoor Maps Program](https://register.apple.com/resources/indoor/program/indoor_maps); [FAQ](https://register.apple.com/resources/indoor/program/faq)
- Taking part can enable the indoor "blue dot". Showing the venue in Apple Maps is optional. IMDF is GeoJSON/JSON, and MapKit and MapKit JS can render it as overlays. Apple provides the IMDF Sandbox for checking data before upload — [Apple Indoor Maps and Positioning](https://register.apple.com/resources/indoor/program); [IMDF](https://register.apple.com/resources/imdf/); [OGC IMDF Community Standard](https://docs.ogc.org/cs/20-094/)
- Workflow (per Esri): register, create a venue tied to the building's address, get approval, then upload IMDF — [Esri ArcGIS blog](https://www.esri.com/arcgis-blog/products/arcgis-indoors/indoor-gis/1948632-2)

**ARKit world maps (on-device, free)**
- Apple: relocalizing to an ARWorldMap "strongly depends on the real-world environment". It succeeds easily indoors under consistent artificial lighting and is less likely to succeed after lighting or features change — [Apple: Managing session life cycle and tracking quality](https://developer.apple.com/documentation/arkit/managing-session-life-cycle-and-tracking-quality.md)
- Developer reports: large world maps load but relocalize slowly or not at all. Splitting the space into several maps helps, but each map then needs its own relocalization — [Apple Developer Forums: ARWorldMap size limits](https://developer.apple.com/forums/thread/723947). Even on LiDAR devices, environment lighting still matters (forum comment, not official) — [Apple Developer Forums](https://developer.apple.com/forums/thread/679047)

**Commercial VPS**
- Niantic Spatial pricing (credits shared with asset generation; 12 credits per VPS localization):

  | Plan | Price | Credits/month | VPS queries/month (approx.) | Seats |
  |---|---|---|---|---|
  | Free | $0 | 20,000 | 1,500 | 5 |
  | Plus | $20/mo or $200/yr | 40,000 | 3,000 | 10 |
  | Pro | $50/mo or $500/yr | 105,000 | 9,000 | 25 |
  | Enterprise | Custom | Custom | Custom | Custom |

  Top-ups run about $1 per 1,800–2,100 credits, which works out to roughly $0.006 per query (this agent's calculation). Niantic says reconstruction works "from a single room to city-scale" — [Niantic Spatial pricing](https://www.nianticspatial.com/pricing)
- Multiset:
  - pricing depends on map storage and size, VPS API calls and device count, with no seat fees
  - the free plan includes 1,000 API calls and needs no card
  - production pricing scales by maps, cumulative area and calls
  - you can scan with the MultiSet app on any ARKit iPhone or iPad, with or without LiDAR, or upload a third-party scan; the Swift SDK targets iOS 16+
  - on-device localization is available "for air-gapped sites"
  - dedicated cloud, private cloud and on-prem deployments are Enterprise-only

  — [Multiset pricing](https://www.multiset.ai/pricing1); [Multiset AR SDKs](https://www.multiset.ai/arsdks); [Multiset FAQ](https://docs.multiset.ai/quick-access/faq)
- Immersal is a "spatial mapping & visual positioning system". Its SDK is downloaded from developers.immersal.com, and sales contact is sdk@immersal.com. Its pricing page was not found — [Magic Leap docs: Immersal SDK](https://developer-docs.magicleap.cloud/docs/guides/third-party/immersal/immersal-sdk/)
- Other options seen with pricing pages: IndoorAtlas (magnetic/hybrid positioning plus AR), Vuforia (Premium and Enterprise are "contact for pricing"), Onirix — [IndoorAtlas pricing](https://www.indooratlas.com/pricing); [Vuforia Engine pricing](https://www.ptc.com/en/products/vuforia/vuforia-engine/pricing); [Onirix pricing](https://www.onirix.com/pricing)

**UWB (Nearby Interaction)**
- iOS 15+ devices can range with third-party accessories built to Apple's Nearby Interaction Accessory Protocol. Accessories must use an approved UWB-interoperable chipset, and the technology is the same one behind AirTag Precision Finding — [Apple Nearby Interaction](https://developer.apple.com/nearby-interaction); [WWDC21 10165](https://developer.apple.com/videos/play/wwdc2021/10165); [Accessory Protocol Spec R4](https://developer.apple.com/download/files/Nearby-Interaction-Accessory-Protocol-Specification-R4.pdf)

### Inferences
- **Recommended stack for Al-Kafeel (inference):**
  1. Primary: on-device object/image recognition plus ARKit anchors per display case or room. Zero recurring cost, works offline, and keeps camera frames on the phone, which is good for privacy in a shrine setting.
  2. Optional: a handful of BLE beacons per gallery as a coarse "which room" hint that narrows the recognition model or world map to load, with mounting and battery-audit procedures based on Brooklyn's lessons.
  3. Use a commercial VPS (Multiset on-device or Niantic) only if precise persistent AR across large halls is needed. Multiset's on-device or air-gapped mode suits patchy Iraqi connectivity, and avoids cloud calls that may raise data-sovereignty questions for a religious endowment.
- Several smaller ARWorldMaps (one per room or case cluster) are likely to work better than one building map, given the size limits reported by developers. Keep museum lighting consistent, and re-scan after any exhibition re-layout.
- Proximity UX should be pull-based: "objects near you" lists, not push notifications. iOS iBeacon region monitoring needs location permission. If processing stays on the device and no location trail is uploaded, the privacy story is simple. Any heat-map analytics, as at Trowulan, should be aggregated, anonymous and opt-in, and disclosed in Apple's App Privacy "nutrition label" (inference from standard iOS practice; Apple's privacy-label rules were not fetched).
- UWB needs an accessory per object, uses uncommon hardware, and requires a recent iPhone. It is impractical for museum-wide coverage, but could be a novelty for a single flagship exhibit.
- Wi-Fi RTT: iOS does not expose a public Wi-Fi RTT API to third-party apps (from the agent's background knowledge; not verified this session). Treat it as unavailable for a native iOS app.

### Gaps
- No Apple source was found listing the countries where Indoor Maps / indoor positioning is supported, so Iraq support is unconfirmed. The FAQ mentions a country list that was not retrieved.
- No public dollar pricing was found for Immersal or Multiset production tiers.
- No 2022–2026 case studies were found for the Louvre, British Museum or Smithsonian indoor positioning, and the current status of the Philadelphia beacon system is unknown.
- No source gave centimetre accuracy figures for third-party UWB accessories, or ARGeoAnchor (Geospatial) coverage in Karbala. ARGeoAnchor is outdoor-only and city-limited in any case.
- The 8th Wall shutdown status was not confirmed by the Niantic pricing page.

## Monetization and sustainability: what models fit, and what works in Iraq?

### Takeaway
Apple's rules are clear. Donations inside the app require Apple-approved nonprofit status plus Apple Pay. Otherwise the app must stay free and send donors to Safari or SMS. Premium digital tours must use in-app purchase. Physical tickets and shop goods must not use in-app purchase. Apple Pay is not live in Iraq (talks only, as of late 2026), and card acceptance outside Baghdad and the Kurdistan Region is minimal. The app is unlikely to be a revenue engine: average museum-app adoption is only about 2–5% of visitors. Sustainability should therefore rest on waqf/shrine funding plus heritage grants (ALIPH emergency and action plans, the British Council CPF 2026 round, Gerda Henkel Patrimonies), with optional international donations via an external web page.

### Cited Findings
**Apple App Store Review Guidelines (current text fetched from Apple)**
- **3.2.1(vi):** "Approved nonprofits may fundraise directly within their own apps or third-party apps, provided those fundraising campaigns adhere to all App Review Guidelines and offer Apple Pay support." The guideline also requires disclosing how funds are used, following local laws and providing tax receipts — [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **3.2.2(iv):** Apps that are not approved nonprofits and still raise money for such causes "must be free on the App Store and may only collect funds outside of the app, such as via Safari or SMS" — [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **3.1.1:** In-app purchase is required to unlock "access to premium content", and apps may not unlock content via "license keys, augmented reality markers, QR codes". In-app purchase "tips" to the developer are allowed — [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **3.1.3(e):** Physical goods and services consumed outside the app (tickets, shop items) "must use purchase methods other than in-app purchase", such as Apple Pay or card entry — [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **3.1.3(d):** Real-time one-to-one services, such as a live guide, may use non-IAP payment. One-to-few and one-to-many live services must use IAP — [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **Anti-steering:** Outside the US storefront, apps may not include buttons or links that steer users to non-IAP purchasing (3.1.1(a), 3.1.3) — [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- Developer forum threads report frequent rejections of donation apps without nonprofit approval, and say platforms listing multiple charities need each one approved — [Apple Developer Forums 688607](https://developer.apple.com/forums/thread/688607); [799549 (SFSafariViewController donations)](https://developer.apple.com/forums/thread/799549); Apple nonprofit program: [developer.apple.com/apple-pay/nonprofits](https://developer.apple.com/apple-pay/nonprofits/)

**Iraq payments context**
- Apple Pay is not launched in Iraq. The Communications and Media Commission is in talks with Apple and accredited Apple as a trusted digital platform in August, but has not authorised Apple Pay. No launch date or participating banks have been announced — [bne IntelliNews](https://www.intellinews.com/iraq-holds-talks-with-apple-over-potential-apple-pay-launch-480974); [Iraqi News](https://iraqinews.com/iraq/iraq-in-discussions-with-apple-to-activate-apple-pay)
- Electronic payments reached 25.4 trillion IQD ($16.71B) in the first seven months of 2026, but cash still dominates — [Shafaq News](https://shafaq.com/en/Economy/Iraq-s-digital-payments-reach-16-7B-in-2026)
- Qi Card is the largest fintech. It started in 2007 for public-sector salaries and pensions, and reported temporary disruptions to international and online payments in September — [Wikipedia: Qi Card](https://en.wikipedia.org/wiki/Qi_Card); [The National (Oct 2025)](https://www.thenationalnews.com/business/banking/2025/10/01/iraqs-cashless-push-gaining-pace-but-much-more-needs-to-be-done-fintech-boss-says/)
- Payment orchestrators claim one integration covers ZainCash, FIB, FastPay, QiCard, AsiaPay and Visa/Mastercard (vendor claim). One source says card acceptance is minimal outside Baghdad and the Kurdistan Region — [Orchestra Pay: Iraq](https://www.orchestrapay.com/coverage/middle-east/iraq); [Creative4All Iraq](https://iraq.creative4all.com/en/blog/payment-gateway-iraq/)
- The Central Bank of Iraq said all government payments move to electronic channels by July 2026, as part of a plan that includes a national instant-payment platform — [The National](https://www.thenationalnews.com/business/banking/2025/10/01/iraqs-cashless-push-gaining-pace-but-much-more-needs-to-be-done-fintech-boss-says/)

**App adoption reality**
- A Nubart study (2025) of 175 museum apps estimated an average adoption of 2.47% of visitors. The method compares Google Play downloads with visitor numbers, so it is a rough estimate — [AAM Open Forum](https://community.aam-us.org/discussion/museum-app-adoption-rate-study-insights-from-nubart)
- A Yale Peabody manager reported about 5% engagement. A Wolfsonian-FIU respondent said usage rose once a web-app version let visitors skip the download — [AAM Open Forum](https://community.aam-us.org/question/mobileweb-based-app-usage)
- Brooklyn's biggest barrier was reluctance to download an app. Free devices increased downloads but not use — [Brooklyn Museum tech blog](https://techblog.brooklynmuseum.org/index.html@p=7649.html)
- Smartify reports data from 42 million museum visitors in 2025 and positions visitor data as a "growth engine" — [Smartify](https://smartify.org/partners/articles/museum-digital-engagement-2025); [Smartify: growth engine](https://smartify.org/partners/articles/from-digital-guide-to-growth-engine-how-visitor-data-can-drive-audiences)

**Grants**
- **ALIPH:**
  - Iraq is ALIPH's "raison d'être", and the foundation has supported more than 40 Iraqi projects since 2018 (Mosul and others).
  - Emergency relief requests are accepted year-round, with a ceiling of USD 75,000 and a decision in about one to two months.
  - Action Plans are USD 1–5M envelopes for specific crises; current plans cover the Middle East, Ukraine, Morocco, Gaza and Syria. Apply by email to grants@aliph-foundation.org.
  - No general Call for Projects is open as of this fetch; the last was Central Asia, due 31 July 2025.
  - The page does not say whether digital or museum-app projects are eligible.

  — [ALIPH: Our grants](https://aliph-foundation.org/en/our-grants); [ALIPH Annual Report 2024](https://issuu.com/aliphfoundation/docs/aliph_annual_report_2024_en); [Art Newspaper](https://www.theartnewspaper.com/news/global-fund-to-protect-cultural-heritage-with-board-led-by-us-billionaire-thomas-kaplan-announces-its-first-projects-in-iraq-and-mali)
- **British Council Cultural Protection Fund:**
  - The 2026 funding round offers 20 awards of under £100,000 each.
  - Past Iraq awards include Amedi (WMF Britain, £100,000), "An Ark for Iraq" (£99,246), Garmian (Glasgow, £301,178), and EAMENA digital documentation (£1M; partners include Iraq).

  — [CPF 2026 funding round](https://cultural-protection-fund.britishcouncil.org/2026-funding-round); [British Council Iraq: CPF](https://iraq.britishcouncil.org/en/programmes/arts/cultural-protection-fund); [CPF 2025–26 funded projects](https://cultural-protection-fund.britishcouncil.org/sites/default/files/cultural_protection_fund_2025-2026_funded_projects.pdf); [Durham: EAMENA digital heritage](https://durham.ac.uk/research/institutes-and-centres/durham-centre-for-cultural-heritage/about-us/news/mitigating-conflict-and-climate-change-risks-through-digital-heritage)
- **Gerda Henkel Foundation, Patrimonies:**
  - The initiative funds preservation of cultural heritage in crisis regions.
  - There is no formal application procedure; projects are developed jointly with the Foundation, and local partners are crucial.
  - Past examples include museums in Iran (Tehran and Yazd, 2017–2022) and the Syrian Heritage Archive.

  — [Stiftungen.org](https://www.stiftungen.org/en/home/news/preserving-the-historical-heritage.html); [SMB: Iran museums](https://www.smb.museum/en/museums-institutions/museum-fuer-islamische-kunst/collection-research/research-cooperation/iran-provincial-museum-yazd-national-museum-teheran/); [Culture in Crisis](https://cultureincrisis.org/organisations/gerda-henkel-stiftung)
- **Al-Kafeel Museum background:** Al-Kafeel Museum of Treasures and Manuscripts opened in 2009, one of the first museums at Iraq's holy shrines. It runs restoration units and a lab, hosts an international "Al-Kafeel Conference for Museums" (second edition, Dec 2025), and had strong Eid al-Adha 2026 turnout. The shrine also runs a Digital Information Center for library resources — [Shafaqna](https://en.shafaqna.com/147905/photos-al-kafeel-museum-displays-thousands-of-antique-weapons/); [imamhussain.org](https://imamhussain.org/english/51511); [alarbaeen.ir](https://www.alarbaeen.ir/en/news/6216/completion-of-preparations-for-the-second-international-al-kafeel-conference-for-museums); [Wikipedia: Digital Information Center](https://wikipedia.com/wiki/Digital_Information_Center)

### Inferences
- **Recommended model (inference):** a free app with no paywall in the core experience, funded by the shrine's endowment (waqf) budget. Pilgrim-facing religious content behind a paywall is likely to be culturally unacceptable, and revenue would be small given 2–5% adoption.
- **Donations:**
  - Unless the shrine's charitable entity completes Apple's nonprofit approval, and that program's country coverage for Iraq is unverified, use an external Safari/SFSafariViewController donation page under 3.2.2(iv). The page could run on the shrine's existing payment channels (Qi Card, ZainCash or FIB via an Iraqi gateway), plus an international card processor for the diaspora.
  - Outside the US storefront, the app cannot show "buy" buttons that link out for digital content, but charity fundraising via Safari is explicitly allowed for non-approved organisations.
- **Tickets and shop:** these are physical services or goods, so they must not use IAP. Al-Kafeel entry may be free, which would make ticketing moot (verify).
- **Remote visitors:** premium virtual tours or 3D packs sold in-app must use IAP. Apple handles payment for international users, which avoids Iraqi card-acceptance problems but brings Apple's commission.
- **Grants:** these fit the digitisation and 3D-scanning side best, not app maintenance. Possible routes are ALIPH emergency or Middle East Action Plan funding (if a threat or crisis framing applies), CPF 2026 (under £100k, with a UK partner usually needed), and a Gerda Henkel partnership via a German academic partner.
- **3D model licensing:** possible to scholars and media, but no market data was found.

### Gaps
- No source confirmed whether Apple's nonprofit / Apple Pay donation program accepts organisations based in Iraq.
- Whether Iraqi or regional sanctions affect App Store payouts to an Iraqi developer account was not researched (no source found). Iraq is not under comprehensive US sanctions, but individual-entity screening applies (background knowledge, unverified).
- UNESCO, Getty, and EU funding pages were not fetched (tool budget); add them if needed: UNESCO Heritage Emergency Fund, Getty Foundation "Connecting Art Histories", EU Creative Europe / NDICI.
- No data was found on sponsorship or membership revenue from museum apps, or on a museum app's waqf funding.
- Al-Kafeel admission pricing and visitor numbers were not found.

## Curator tools / CMS: how to manage content, 3D, translations and over-the-air updates

### Takeaway
The common modern pattern has three layers:
1. A collection system of record (TMS, Axiell, CollectiveAccess, or a simple database) holds object data.
2. IIIF serves images, and Linked Art (CIDOC-CRM-based JSON-LD) serves interoperable metadata.
3. A headless CMS sits between them for storytelling, translations and app layout. The app fetches JSON and assets at runtime, so content changes ship without App Store releases.

Getty is the best documented reference implementation (Linked Art API plus IIIF plus ActivityStreams change feed, feeding the GettyGuide app).

### Cited Findings
- Linked Art is "a collaborative effort to develop a standard data model and API" for describing cultural heritage, intended to make cross-collection research easier — [Dublin Core MSI: Linked Art](https://msi.dublincore.org/standards/linked-art); [Linked Art GitHub](https://www.github.com/linked-art)
- Getty's REST API is based on Linked Art, uses ActivityStreams to track changes and IIIF for images, and offers a SPARQL endpoint. Its IIIF Presentation API carries "just enough structure & description data to drive a viewer" — [Getty API docs](https://data.getty.edu/museum/collection/docs/); [Getty Open Data & APIs](https://www.getty.edu/projects/open-data-apis)
- The GettyGuide audio app is one of several Getty platforms that use IIIF to extend the reach of collection images — [Getty Open Data & APIs](https://www.getty.edu/projects/open-data-apis)
- The V&A's experience: editors should not handle IIIF directly. The CMS should generate IIIF image URLs from the collection object the editor picks — [V&A: IIIF at the V&A](https://www.vam.ac.uk/blog/digital/iiif-at-the-va)
- A headless CMS "makes no assumptions" about storage or presentation and provides a generic admin over a REST or GraphQL API — [Royal Pavilion & Museums / Mnemoscene](https://medium.com/mnemoscene/making-royal-pavilion-and-museums-digital-collections-more-accessible-with-the-universal-viewer-d8d5ab66a238)
- The Met notes that app and web builds were historically separate efforts, which its open collection API is meant to address. The Art Institute of Chicago publishes its public API for the same reason — [Met Collection API](https://www.metmuseum.org/it/perspectives/met-collection-api); [Art Institute of Chicago](https://artic.edu/articles/902/public-access-to-our-public-presence-sharing-our-api)
- Harvard Art Museums document their IIIF image service usage — [Harvard Art Museums API: IIIF](https://github.com/harvardartmuseums/api-docs/blob/master/sections/iiif.md)
- A PhD thesis on LOUD (Linked Open Usable Data: IIIF plus Linked Art) for cultural heritage gives the theoretical framing — [Raemy, Univ. Basel](https://edoc.unibas.ch/96807/1/LOUDforCulturalHeritage-PhD-raemy.pdf)
- Axiell (a collections-management vendor) promotes QR codes as a low-tech link from labels to digital content — [Axiell blog: QR codes](https://www.axiell.com/blog-post/qr-codes/)

### Inferences
- **Recommended architecture for Al-Kafeel (inference):**
  - **(a) System of record:** most likely the shrine's existing inventory, or CollectiveAccess (open source, self-hosted, no licence fees; from background knowledge). Commercial TMS or Axiell would likely be costly and need vendor support in Iraq.
  - **(b) Headless CMS:** self-hosted Strapi or Directus (open source; can run on shrine or regional servers for data sovereignty and Arabic RTL admin) holding stories, tours, AR scene configs, and Arabic, English, Persian and Urdu translations. Contentful is an option if a SaaS is acceptable, but it costs more at scale and hosting is outside Iraq.
  - **(c) Images:** a IIIF image server (e.g., Cantaloupe or IIPImage) behind a CDN for deep-zoom manuscripts.
  - **(d) App layer:** the app pulls a versioned content manifest (JSON) plus asset bundles (USDZ models, audio, recognition models, ARWorldMaps) and caches them for offline use. Publishing becomes "CMS publish leads to a new manifest version", with no App Store release.
- **3D workflow (inference):**
  1. Scan (photogrammetry or LiDAR).
  2. Clean or decimate in Blender, or with Reality Composer Pro / Reality Converter.
  3. Export USDZ (iOS) plus glTF (web).
  4. Upload to the CMS with a metadata record linked to the object ID, LOD variants, and a rights or licence field.
  5. A curator approves, then the asset is published to the CDN.
- **Translations:** use CMS-native locales, plus an optional machine-translation draft reviewed by staff, especially for religious terminology.
- **Analytics:** prefer privacy-preserving, self-hosted tools (e.g., Matomo, PostHog, or Apple's App Analytics in App Store Connect) with aggregated object-dwell metrics.
- **Metadata:** adopting Linked Art and IIIF now makes later sharing with Europeana-style aggregators and academic partners (often a grant expectation) much cheaper. BIBFRAME is relevant only if the shrine library's manuscripts are catalogued by the library rather than the museum.
- **Quick wins:** QR codes on labels as a fallback to AR recognition (per Axiell), and a web or App Clip version to address download reluctance.

### Gaps
- No pricing or self-hosting comparison for Strapi, Contentful or Directus was fetched (tool budget). Facts here about licensing or open-source status come from background knowledge.
- No 2022–2026 Museums and the Web or MuseumNext paper was found that documents a full CMS-to-mobile-app pipeline with 3D asset workflows end to end. The architecture above is a synthesis.
- No information was found on what collection management system, if any, Al-Kafeel currently uses.
- Hosting, CDN and connectivity conditions in Karbala, and whether CDNs such as Cloudflare have Iraqi points of presence, were not researched.
