# Aero Snap (EU) iOS — Handoff

<!-- snap-series:manager-block:start -->
- **App:** Aero Snap (EU)
- **Platform:** iOS (Swift 6.0, iOS 26.5+, Xcode 26.5) — desktop sister deferred
- **Wave:** Global track G04 (Phase 2)
- **Stage:** 3 release-prep — all core data + UI + brand assets in place. Real EASA Continuing + Initial Airworthiness corpora, Part-66 licence, Topic index, 58-entry curated TCDS catalog, 22-entry CS-XX certification specifications metadata, EU app icon family (with 12-star EU halo motif), Privacy Policy page all landed. 26 tests written, last full sim-test run = 22/22 green (pre-CS-XX); the 4 new CS-XX tests have not run yet — only iOS 26.4 sim runtime is currently registered while the project deployment target is 26.5 (xcrun simctl runtime list shows the 26.5 disk image as Ready but not mounted; restoring via `xcodebuild -downloadPlatform iOS` is the unblock). Pending: Apple Developer cert (~2026-06-30, deferred at series level), StoreKit product registration (gated on cert), TestFlight upload.
- **Last updated:** 2026-06-04
- **Repo:** https://github.com/RangeAreaScent/Aero-Snap-EU (public · main · first commit landed 2026-06-04)
- **Latest release:** none
- **Latest CI:** local-only — `xcodebuild test … iPhone 17 sim Debug` ✅ all 22 tests pass at last full run (2026-06-03 pre-CS-XX). 4 new CS-XX repository tests added but not yet executed in-session due to iOS 26.5 sim runtime missing (disk image present, not mounted). Workflow not yet exercised since project not pushed. TCDS structural-validation threshold currently ≥1; can be lifted to ≥40 now that 58 entries ship.
- **Bundle id:** com.ryan.aerosnap.eu (locked at scaffold per playbook §4 global pattern `com.ryan.<name>snap.<cc>`)
- **Dataset:** `AeroSnapEU/Resources/aero_snap_eu_v1.sqlite` — **4.78 MB real build** (`dataset_version=v1-real-2025-09-continuing+2025-11-initial+part66+topics+tcds93+cs`): **507 EASA Easy Access Rules sections** spanning all 9 EASA Parts — Part-21 (178, Initial Airworthiness, EU 748/2012, Nov 2025 revision) / Part-M (90) / Part-145 (42) / Part-CAMO (37) / Part-66 (36) / Part-CAO (36) / Part-ML (36) / Part-147 (30) / Part-T (22) (all from EU 1321/2014 Sep 2025 revision). AMC inline on **251** sections + GM inline on **178** sections — **verified parser-complete via raw `er:topic` cross-check (Stage 3 polish 2026-06-03)**: Part-CAO/ML/T's low AMC/GM coverage reflects EASA publication content, not extraction loss. Plus 13 Part-66 categories (A1/A2/A3/A4/B1.1/B1.2/B1.3/B1.4/B2/B2L/B3/C/L); 22 Part-66 modules; 20 workflow topics; **93 EASA TCDS entries** (Aircraft 60 / Engine 28 / Propeller 5 — 58→93 via Stage 3 polish: **EASA Document Library landing-page automated scrape only** — hand-curated additions were initially tried for ~52 more entries but **discarded after a stability check found speculative TCDS numbers colliding with existing verified rows** (e.g. EASA.IM.A.005 guessed for Boeing 747 duplicated the real EASA.IM.A.003)). The 35 auto-scraped entries are direct from EASA's official `/en/document-library/type-certificates` HTML index (regex over `href[hreflang=en]>EASA.X.NNN — Manufacturer Model</a>`) — 100% verifiable. New entries include Daher TBM, Sportine Aviacija LAK, SZD-56 Diana, Bristell B23, Piper PA-28, Tecnam P2006T, MS 880 / 890 / Rallye, GE Passport 20, LEAP-1A/1C engines, etc. Plus **22 CS-XX Certification Specifications metadata rows** (CS-22 / CS-23 / CS-25 / CS-27 / CS-29 / CS-VLA / CS-LSA / CS-31HB/GB / CS-E / CS-P / CS-APU / CS-ETSO / CS-AWO / CS-ACNS / CS-MMEL / CS-FCD / CS-CCD / CS-FSTD(A) / CS-FSTD(H) / CS-VTOL / CS-DEF) with current amendment + issue date + EASA Document Library landing-page URL. Bodies intentionally NOT bundled per SPEC §1.1 — they're hundreds-of-pages PDFs. Sources: EASA Continuing + Initial Airworthiness zips (each ~32 MB Word OOXML XML) → `er:topic` semantic markup parsed via `lxml`; Part-66 + topics + CS-XX hand-curated; TCDS = original 58 hand-curated + 35 verified EASA landing-page scrape. License: Commission Decision 2011/833/EU. **Ship size realistic ~5–8 MB** (SPEC §1.7 정정: G04 §3-1's 74–78 MB target was based on AD-bundle + standalone PDF assumptions that no longer apply; current build is empirically near-complete). TCDS growth toward G04 §1's "~200" target needs either (a) headless-browser rendering of EASA's JS-driven sub-pages or (b) per-row hand-verification against EASA's PDF index — both deferred until first TestFlight cycle.
- **Dataset update cadence:** Tied to EASA Easy Access Rules Major Revisions (~2/year, Nov + May per G04 §11). Current bundle = Sep 2025 revision; next planned EASA revision 2026 (will refresh via `python3 extract_easa_rules.py --refresh`). Capped at quarterly by series policy.
- **Deviations from playbook:**
  - **EASA ADs intentionally excluded** (per G04 §2-6 + §13) — bi-weekly issuance cadence incompatible with quarterly app bundle; risks Part-66 licence on missed compliance. Central divergence from US/FAA sibling. Documented in SPEC §1.6 + surfaced in Onboarding + About → Disclaimer.
  - **5-tab IA** (Search / Parts / Favorites / Collections / Settings) instead of G04 §5's 7-tab. Part-66 License and TCDS Catalog fold into Search modes + Parts browser respectively. User decision 2026-06-02.
  - **Stage 1 placeholder names retired in Phase B for non-SwiftData types** (`ADSummary`+`FARSection`→`EASARegulation`, `ADDetail`→`EASARegulationDetail`, `AeroRepository`→`EASARepository`, `ADRow`→`RegulationRow`, `FARRow`→`RegulationSectionRow`, `ADDetailView`→`RegulationDetailView`, `FARView`→`PartsView`, `FARPartView`→`PartView`, `FARDetailView` deleted). **SwiftData @Model names** (`FavoriteAD` / `AircraftCollection` / `AircraftCollectionItem` / `ADNote`) + their managers + the `adNumber` column **kept as Phase 1 placeholders pending Phase B.5** — they need a versioned-schema V2 + custom migration, so they're scoped as their own PR.
  - **Folder hyphenated** (`Aero-Snap-EU/`, not `Aero-Snap(EU)/` originally created with parens). Renamed 2026-06-02 for shell ergonomics + sibling parity.
  - 5 search modes (Regulation ID / Part / Topic / TCDS / AMC·GM FTS) vs default 1, mirrors US sibling pattern.
  - No GRDB dependency — uses stdlib SQLite3 via the EASARepository actor (Phase B rename of the inherited AeroRepository).
  - XcodeGen-managed project (`project.yml`), generated via `xcodegen generate`.
- **Active blockers:**
  - **iOS 26.5 sim runtime missing on this machine** — disk image `23F77` is Ready but not registered (only `iOS-26-4` shows in `xcrun simctl runtime list`). Unblock: `xcodebuild -downloadPlatform iOS` (or Xcode → Settings → Platforms → download iOS 26.5). After register, re-run `xcodebuild test -project AeroSnapEU.xcodeproj -scheme AeroSnapEU -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest'` — expect 26/26 green (22 prior + 4 new CS-XX).
  - **PurchaseManager stubbed** — StoreKit product `com.ryan.aerosnap.eu.supporter` not yet registered. Deferred ~2026-06-30 with Apple Developer cert (series-wide block).
  - **Apple Developer cert** (series-wide, deferred ~2026-06-30) — gates StoreKit, signed builds, TestFlight, App Store submission.
- **In-flight workstreams:**
  - Stage 3 release-prep — Apple cert + StoreKit registration + TestFlight upload (cert-dependent).
- **Resolved blockers:**
  - ✅ **Bundle id locked** at scaffold per playbook §4 scaffold-time gate. pbxproj (after `xcodegen generate`), project.yml, PurchaseManager.supporterProductID all on `com.ryan.aerosnap.eu(.tests|.supporter)`.
  - ✅ **EU-branded UI strings** — App title (Search header, AboutView hero), Onboarding (feature rows rewritten for EASA personae + AD-not-bundled callout), AboutView (5 disclaimer clauses for EASA / Commission Decision 2011/833/EU, sources list pointing to EASA Document Library + EUR-Lex + EASA TCDS catalog + ad.easa.europa.eu, Privacy URL `/aerosnapeu/privacy/`, GitHub repo `RangeAreaScent/Aero-Snap-EU`), Parts tab label (was FAR).
  - ✅ **Data pipeline PoC green** (2026-06-02) — 0.1 MB SQLite produced from synthetic fixture; FTS5 smoke test `'release service'` returned 145.A.50.
  - ✅ **Real EASA Easy Access Rules XML fetch landed** (2026-06-03) — `extract_easa_rules.py` now downloads EASA's `Easy Access Rules for Continuing Airworthiness` zip from `https://www.easa.europa.eu/en/downloads/136699/en` into `data-pipeline/cache/` (gitignored), parses the 32 MB Word OOXML XML via `lxml` against the `er:topic` semantic markup, classifies topics by `TypeOfContent` into IR/AMC/GM, joins `sdt-id → w:sdt` for body text, and groups by section_id. 504 IR topics → 329 unique sections; AMC inline on 188, GM inline on 100. New SQLite `dataset_version=v1-real-continuing-airworthiness-2025-09`, 3.5 MB. FTS5 `'certificate release service'` returns 145.A.50 + 4 other Part-145 hits. Synthetic fixture path preserved via `--source fixture` for offline parser tests.
  - ✅ **iOS build green on iPhone 17 sim** (2026-06-03) — `xcodegen generate` + `xcodebuild … iPhone 17 sim Debug build` ✅. Folder rename + module rename + bundle-id swap all compile clean. Fixed `project.yml` reference to missing `AeroSnapEU/Preview Content/` (created as empty directory; SwiftUI `#Preview` macro asset slot).
  - ✅ **CI workflow** — `.github/workflows/ci.yml` updated to `AeroSnapEU.xcodeproj` + `AeroSnapEU` scheme. TCDS seed validation threshold lowered to ≥1 for PoC (was ≥60 inherited from US).
  - ✅ **Stage 2 Phase A — data-layer rewrite for EU runtime** (2026-06-03). Inherited US-only code path was build-green but would have `assertionFailure`d at first launch (wrong SQLite filename + queries against missing FAA tables). Phase A reshapes the inherited types (kept names) and rewrites all data-layer code for the EU schema:
    - `AeroEntities.swift` — `ADSummary` now holds an EASA regulation row (id/sectionId/partCode/subpart/heading/citation/lastAmended). `ADDetail` holds summary + body + amcText + gmText + regulationRoot. `FARSection` shape mirrors `ADSummary` (Parts-browser node). Deleted `ADApplicability`, `ACEntry` (no EU equivalent). Added `AviationTopic`.
    - `AeroRepository.swift` — bundled SQLite filename `aero_snap_v1` → `aero_snap_eu_v1`. New method set: `searchRegulationBySection(prefix:)`, `searchRegulationFTS(_:)`, `searchTopics(_:)`, `regulation(byID:)`, `regulationsByPart(_:)`, `allEASAParts()`. TCDS methods repointed to EU `type_certificates` table. Removed FAA-only methods (`searchADBy…`, `searchAC`, `searchFAR`, `applicability(forAD:)`, `modelSuggestions`, `topManufacturers`).
    - `SearchViewModel.swift` — 7 FAA modes (`adNumber` / `makeModel` / `ataChapter` / `farCitation` / `tcds` / `ac`) → 5 EU modes per SPEC §4 (`all` / `regulationID` / `topic` / `tcds` / `fts`). `SearchHit` cases `.ad` / `.far` / `.ac` → `.regulation` / `.tcds` / `.topic`. Removed `ADSortOrder` enum.
    - Views — `ADRow`/`FARRow` re-render EASA fields. `ADDetailView` redesigned to render IR body + AMC + GM sections with EASA Source link. `FARDetailView` thinned to a wrapper that resolves the row id and reuses ADDetailView. `FARView` lists EU Parts (Part-M / 145 / 66 / 147 / CAMO / CAO / ML / T) with proper labels. `SearchView` reshaped sectioned/flat result paths for `.regulation` / `.tcds` / `.topic`. Created `TopicDetailView` (placeholder for Stage 2.5).
    - Deleted Views: `Views/Search/ACView.swift` (no Advisory Circular concept in EU). Deleted directory: `Views/Aircraft/` (its `TCDSDetailView` was relocated to `Views/Search/TCDSDetailView.swift` without the broken "View applicable ADs" cross-link; `ADsForTCDSView` deleted).
    - `FavoritesView` + `CollectionsView` — `SearchHit.regulation` rendering; `regulation(byID:)` resolver; Collections sheet no longer offers AD model auto-match (the `aircraft` kind is retained but the kind footer reflects manual-add semantics; full Collections redesign is Phase C/Stage 2.5).
    - `AeroCopier.swift` + `Exporter.swift` — EU citation formats. CSV columns `Section ID / Part / Subpart / Heading / Citation / Last amended` replacing the FAA AD column set.
    - `AeroSnapEUTests/` — 17 tests (7 Repository smoke against real SQLite, 10 Exporter pure-function) all green.
    - SwiftData schema V1 intentionally unchanged in Phase A — `FavoriteAD.adNumber` column now stores an EASA row id (e.g. `part-145-145-a-50`) under its existing name. Phase B.5 introduces V2 with renamed columns + a custom migration stage.
    - Created `Preview Content/` directory (project.yml referenced it but xcodegen needed an actual on-disk folder).
  - ✅ **Stage 2 Phase B — internal-symbol rename + file/dir consolidation** (2026-06-03). Mechanical sweep across 24 .swift files via `perl -i -pe 's/\bOLD\b/NEW/g'` followed by file + directory renames:
    - **Non-SwiftData type renames**: `ADSummary` + `FARSection` consolidated → `EASARegulation` (Phase A had them as identical-shape twins). `ADDetail` → `EASARegulationDetail`. `AeroRepository` → `EASARepository`. `ADRow` → `RegulationRow`. `FARRow` → `RegulationSectionRow`. `ADDetailView` → `RegulationDetailView`. `FARView` → `PartsView`. `FARPartView` → `PartView`. `FARDetailView` deleted (was a wrapper that just resolved `section.id` and called `ADDetailView`); call site in `PartsView.navigationDestination` now invokes `RegulationDetailView(adNumber: $0.id)` directly.
    - **File renames**: `Data/Models/AeroEntities.swift` → `EASAEntities.swift`. `Data/Repository/AeroRepository.swift` → `EASARepository.swift`. `Views/Search/ADRow.swift` → `RegulationRow.swift`. `Views/Search/ADDetailView.swift` → `RegulationDetailView.swift`. `Views/FAR/FARView.swift` → `Views/Parts/PartsView.swift`.
    - **Directory rename**: `Views/FAR/` → `Views/Parts/`.
    - **Files kept under original names** (Phase 1 placeholders): `Managers/FavoriteManager.swift`, `Managers/AircraftCollectionManager.swift`, `Managers/ADNoteManager.swift`, `Data/SwiftData/SwiftDataModels.swift` (contains `FavoriteAD`, `AircraftCollection`, `AircraftCollectionItem`, `ADNote`), `Data/AeroCopier.swift` (`Aero` is the app-brand prefix, not US-specific), `Views/Collections/AircraftCollectionsView.swift`. These are tied to the SwiftData layer and are batched into Phase B.5.
    - **Tests + symbols** updated in lockstep. xcodebuild test ✅ 17/17 green after rename (Suite "EASARepository smoke" replaces "AeroRepository smoke" label automatically because the suite name is `@Suite("AeroRepository smoke")` literal — kept the literal for git-history clarity, since the underlying symbol changed but the test intent didn't).
    - SwiftData column `adNumber` carries an EASA regulation row id verbatim; nothing in this PR changes on-disk shape.
  - ✅ **Stage 2 Phase B.5 — SwiftData V2 schema + @Model rename + custom migration** (2026-06-03). V1 model classes nested-frozen inside `AeroSnapEUSchemaV1` (FavoriteAD / AircraftCollection / AircraftCollectionItem / ADNote with `adNumber` column). V2 at top-level (`SwiftDataModels.swift`): `FavoriteRegulation` / `RegulationCollection` / `RegulationCollectionItem` / `RegulationNote` with `regulationID` column. `AeroSnapEUMigrationPlan.migrateV1toV2` is a `MigrationStage.custom` that fetches V1 rows, inserts V2 equivalents, then deletes V1 rows (single save round-trip each). App-level `Schema(versionedSchema: AeroSnapEUSchemaV2.self)`. Manager renames: `AircraftCollectionManager`→`RegulationCollectionManager`, `ADNoteManager`→`RegulationNoteManager`; file mv. Param renames: every `adNumber:` label → `regulationID:`. Tests 17/17 still green after the swap.
  - ✅ **Stage 2.5 — Part-66 + Topic + Part-21 + Part-66 UI + Settings cleanup** (2026-06-03). Hand-curated `part66_categories_seed.jsonl` (13 categories with privileges + basic experience + related modules from Annex III of EU 1321/2014), `part66_modules_seed.jsonl` (22 modules incl. 7A/7B + 11A/11B/11C + 17A/17B splits), `topics_seed.jsonl` (20 workflow shortcuts). `build_db.py` gained `--part66-categories` / `--part66-modules` / `--topics` / `--cs` flags. `extract_easa_rules.py` refactored to multi-publication: a `PUBLICATIONS` dict keyed by `continuing-airworthiness` / `initial-airworthiness` with per-pub URL + regulation_root, `--publications` CSV flag defaulting to both; classifier now treats `DR (Delegated rule)` as IR (Initial Airworthiness uses it for environmental-protection clauses). Part-21 (Initial Airworthiness, EU 748/2012, Nov 2025 revision) added → 8 Parts → 9 Parts → 507 sections total. `EASAEntities`: `Part66Category`, `Part66Module`, `AviationTopic`. `EASARepository`: `allPart66Categories()`, `part66Category(code:)`, `allPart66Modules()`. New `Views/Part66/Part66ReferenceView.swift` (categories + modules sections + tap-into details with cross-link). Settings reshaped: dataSection rewritten for EU counts (was still showing FAA "Airworthiness Directives" / "14 CFR sections" rows that always read "—"); copy-format example rewritten to EASA citations; "Bluebook 14 CFR" toggle relabelled to "Short citation form"; AboutView link "About Aero Snap" → "About Aero Snap (EU)"; NEW `referenceSection` with NavigationLinks to Part-66 Licence and (Stage 3) CS-XX. Tests 17 → 22 (4 new: Part-66 categories cover all family letters / 22 canonical modules / B1.1 turbine modules / topics search returns release-to-service).
  - ✅ **Stage 3 polish 3 — git repo live + Pages hosting + GUIDE lesson-learned** (2026-06-04 same-day).
    - **Repo published**: `https://github.com/RangeAreaScent/Aero-Snap-EU` (public, main, first commit landed). 93 files / 538 KB total at staging — `data-pipeline/cache/` (112 MB EASA XML cache) + bundled `.sqlite` + xcodegen-regenerated pbxproj all correctly excluded via root + `data-pipeline/.gitignore`. No AppleDouble or iCloud-conflict files staged.
    - **Privacy Pages live**: `https://rangeareascent.github.io/Snap_Series/aerosnapeu/privacy/` (HTTP 200, 10915 bytes verified post-push). HTML mirrored from `Aero-Snap-EU/docs/privacy/index.html` into the series monorepo `RangeAreaScent/Snap_Series` at `/aerosnapeu/privacy/index.html` (commit `fa0bc98 aerosnapeu: add privacy policy v1.0 (2026-06-04)`). About → Privacy URL now resolves.
    - **GUIDE lesson learned**: `SNAP_SERIES_GUIDE.md §12 anti-pattern #11` added — "Don't trust silent semantic corruption — PK uniqueness ≠ data correctness." Drives the rule into every future Snap dataset: no speculative identifiers, domain entity-uniqueness check (not just PK), random-sample cross-check after dataset expansion, quality > quantity. Born from this app's TCDS 58→145→93 stability-check rollback. Series-wide gate that ICD / MedBill / HCPCS / NIOSH / Tax / etc. all benefit from.
  - ✅ **Stage 3 polish 2 — TCDS 58→93 + AMC/GM parser-completeness verified + SPEC §1.7 ship-target correction** (2026-06-03 same-day, post-navigation fix).
    - **TCDS 58 → 93** (Aircraft 60 / Engine 28 / Propeller 5). Source: 35 verified entries from EASA's official Type Certificates landing page (`/en/document-library/type-certificates`, regex over `href[hreflang=en]>EASA.X.NNN — Manufacturer Model</a>` — 100% verifiable against EASA). **Hand-curated ~52 additions were tried but discarded after stability check** found speculative TCDS numbers colliding with verified rows: e.g. guessed `EASA.IM.A.005` for Boeing 747 duplicates the real `EASA.IM.A.003`; same risk on every IM.X.NNN guess for major OEMs. Pipeline used: one-off Python (landing-page HTML scrape + dedupe by tcds_number, ~10-second `curl` re-run if EASA index refreshes). SQLite 4.77 → 4.78 MB. **TCDS catalog scope reality check**: EASA's category sub-pages (large aeroplanes / rotorcraft / engines / propellers) are JS-rendered, blocking simple static scrape; G04 §1's "~200" target requires either headless-browser rendering or per-row hand-verification against EASA's PDF index. Deferred to first TestFlight cycle. The 93 verified entries already cover the operational EU MRO workflow surface — Airbus A220/A320/A330/A340/A350/A380, Boeing 737/747/767/777/787, ATR 42/72, ERJ-145, E-Jet E1/E2, Dash-8 (variants on existing), CRJ, Cirrus SR, Diamond DA40/DA62, Pilatus PC-12/PC-24, Daher TBM, Cessna 208, plus AW139/169/109, H125/135/145/160, Bell 206/412; CFM56/LEAP/Trent/V2500/PW1100/PW4000/CF6/GE90/GEnx/GE9X/Arriel; MT-Propeller, Hartzell, Collins/Dowty.
    - **AMC/GM coverage parser-completeness verified.** Stage 2/2.5 left Part-CAO (17/36 AMC, 6/36 GM), Part-ML (11/36, 8/36), Part-T (9/22, 3/22) at low coverage which read like extraction gaps. Cross-checked against the raw Continuing Airworthiness OOXML (`lxml` walk on `er:topic` with the canonical `http://www.easa.europa.eu/erules-export` namespace, classified by `TypeOfContent` attribute): **DB counts and raw-XML counts match every Part exactly**. Low coverage reflects EASA publication content — these small/administrative Parts genuinely carry less AMC/GM. Only systematic miss: 7 standalone AMC/GM topics with no IR body (intentionally skipped by NOT-NULL `body` constraint). Conclusion logged in SPEC §1 table footnote.
    - **SPEC §1.7 ship-target correction.** Original 74–78 MB budget assumed bundled EASA ADs (now excluded §1.6), inline TCDS PDFs (now metadata-only), and standalone AMC/GM PDFs (now inlined per-section). Empirical measure: 507 sections × avg 6 KB total ≈ 3 MB plain text + 1.8 MB FTS5/indexes = 4.8 MB DB. SPEC §1.7 now reads "Realistic ship size: ~5–8 MB". G04 §3-1's 74 MB target preserved as historical context.
  - ✅ **Stage 3 polish — Navigation bugs + FTS incremental search** (2026-06-03 same-day, post-CS-XX sim smoke).
    - **Part-66 Licence + Certification Specs detail navigation 깨져 있던 거 fix.** 두 Reference 화면 모두 `NavigationLink(value:) + .navigationDestination(for:)` 패턴이었는데, 이 view들 자체가 Settings → NavigationLink로 push된 *destination*이라서 자식 view의 destination registration이 ancestor NavigationStack에 propagate 안 됨 (iOS 16+ NavigationStack 함정 — `navigationDestination(for:)` modifier는 root content에 등록되어야 ancestor가 인식). 증상: 카테고리/CS row tap → 같은 list가 한 번 더 push → 뒤로가기 한 번 하면 그 행의 detail이 visible. Fix: `NavigationLink { destination } label: { row }` direct form으로 변경 + `navigationDestination(for:)` 등록 삭제. 시각 검증 완료 (iPhone 17 sim) — A1 / Module 7A / CS-25 모두 한 번에 detail.
    - **FTS5 incremental search**: `EASARepository.makeFTSQuery`가 모든 토큰을 exact phrase `"tok"`로 묶어서 입력 중간 토큰 매치 실패 (e.g. "certificate rel" → 결과 0; "certificate release"부터 매치). 마지막 토큰을 FTS5 phrase-prefix syntax (`"tok" *`)로 변환하도록 변경 — "certificate rel" → `"certificate" AND "rel" *` → 즉시 release/related/relevant 토큰 매치. 시리즈 다른 reference 앱의 default FTS UX 패턴과 정렬.
  - ✅ **Stage 3 — TCDS 3→58, EU app icon family, Privacy Policy HTML, CS-XX seed + UI** (2026-06-03).
    - **TCDS expansion**: `tcds_seed.jsonl` 3 → 58 (35 Aircraft + 20 Engine + 3 Propeller). Covers Airbus single-aisle/wide-body, ATR family, E-Jet E1/E2, ERJ-145, Cirrus, Diamond, Pilatus, TBM, Cessna 208, Boeing 737/747/767/777/787 (imported TCs), CRJ, Dash 8; Airbus Helicopters H125/H135/H145/H160, Leonardo AW139/169/109, Bell 206/412; CFM56-5/7 + LEAP-1A/1B, RR Trent 700/800/900/1000/XWB/7000, V2500, GE CF6-80/GE90/GEnx/GE9X, PW4000/2000/1100G/1500G, Safran Arriel 2; MT-Propeller, Hartzell, Dowty/Collins.
    - **App icons**: `tools/make_app_icon.py` rewritten — path moved to `AeroSnapEU/Assets.xcassets`, EU 12-star halo added behind the airplane silhouette (canonical EU yellow on dark themes, warm cream on light), 5 variants generated end-to-end (AppIcon EU-blue primary + Sky Blue / Peach Pink / Deep Charcoal / Blueberry premium). Each 1024×1024 RGBA + matching `Preview.imageset` for the in-app icon picker.
    - **Privacy Policy**: `docs/privacy/index.html` — static page, GDPR section, EASA-AD-not-bundled callout, dark mode support, GitHub-Pages-ready. Mirrors the `PRIVACY.md` content with proper HTML semantics.
    - **CS-XX seed**: `cs_seed.jsonl` — 22 EASA Certification Specifications metadata rows (CS-22 through CS-VTOL / CS-DEF) with current amendment, issue date, EASA Document Library landing-page URL. Bodies intentionally NOT bundled (huge PDFs) per SPEC §1.1. `build_db.py --cs` integrated. `EASAEntities.CertificationSpec`, `EASARepository.allCertificationSpecs()` + `certificationSpec(code:)`. New `Views/EASA/CSReferenceView.swift` + `CSDetailView`. Settings → EASA Reference section now has two NavigationLinks (Part-66 Licence + Certification Specs); Data section gained "CS-XX specs" count row. SQLite 4.76 → 4.77 MB. 4 new tests added (`certificationSpecsCoverTransportAndEngines`, `cs25CarriesAmendmentAndEASAUrl`).
- **Next 3 steps:**
  1. **Restore iOS 26.5 sim runtime + re-run full test suite.** `xcodebuild -downloadPlatform iOS` (or Xcode → Settings → Platforms → download iOS 26.5). After the runtime registers, `xcodebuild test … iPhone 17 sim` should pass 26/26 (the 22 prior + 4 new CS-XX). Then visual smoke on the sim — Cmd-R + verify the Part-66 + CS-XX detail navigation fix (single-tap into detail, no double-push), TCDS Search hits new entries (Boeing 747/777, Daher TBM, LEAP-1A, etc.), Settings → Data shows TCDS=93.
  2. **Apple Developer cert + StoreKit + TestFlight** (deferred ~2026-06-30 at series level). Register the StoreKit IAP `com.ryan.aerosnap.eu.supporter`, sign the build, push first TestFlight build.
  3. **CI workflow first run.** Now that the repo is live, the next `git push` will trigger `.github/workflows/ci.yml`. Watch the first run — TCDS structural-validation threshold currently ≥1 (lowered for PoC); can be lifted to ≥80 now that 93 verified entries ship. Worth a one-line PR before TestFlight cycle starts.
- **Report-back trigger:** any commit on main, any tag push, any new blocker, any SPEC change, first GitHub push / Pages publication, CS-XX seed landing, first successful TestFlight upload
<!-- snap-series:manager-block:end -->

## Overview

Aero Snap (EU) is the EU/EASA sister of the FAA-focused **Aero Snap**
(US). Same shell (themes / freemium / settings / onboarding / license
layer), same 5-tab IA, different corpus.

The EU corpus is **EASA Easy Access Rules + AMC/GM + EASA TCDS** —
NOT Airworthiness Directives. See `SPEC.md` §1.6 for the rationale.

## Relationship to the US sibling

| | US / FAA (`../Aero-Snap/`) | EU / EASA *(this repo)* |
|---|---|---|
| ADs | FAA ADs from Federal Register API | **Excluded** — bi-weekly cadence incompatible with quarterly bundle |
| Regs | 14 CFR (39/43/65/91/121/135/145/147) | EASA Easy Access Rules (Part-M / 145 / 66 / 147 / CAMO / CAO / ML / Part-21) |
| Advisory | FAA Advisory Circulars | AMC / GM inline with each Easy Access Rule |
| TCDS | FAA TCDS (DRS) | EASA TCDS catalog |
| Bundle id | `com.ryan.aerosnap` | `com.ryan.aerosnap.eu` |
| Folder | `Aero-Snap/` | `Aero-Snap-EU/` |
| Display name | `Aero Snap` | `Aero Snap (EU)` |
| Repo (planned) | `RangeAreaScent/Aero-Snap` | `RangeAreaScent/Aero-Snap-EU` |

Architecture, themes, icon machinery, copy patterns, premium unlock,
SecretTapDetector, Exporter (PDF/CSV) — **all reuse**. The
data pipeline + a few label strings differ.

## How to build (next session)

```bash
brew install xcodegen           # if not already installed
cd Aero-Snap-EU/
xcodegen generate               # produces AeroSnapEU.xcodeproj
open AeroSnapEU.xcodeproj       # Xcode 16+
# Set scheme destination to iPhone 17 simulator (Cmd-Shift-,)
# Run (Cmd-R) — should launch with onboarding then 5 tabs
```

Bundled SQLite is at `AeroSnapEU/Resources/aero_snap_eu_v1.sqlite`
(PoC build, ~0.1 MB). Gitignored — regenerate locally:

```bash
cd data-pipeline
python3 extract_easa_rules.py --out data/easa_part145.jsonl
python3 extract_tcds.py        --out data/tcds.jsonl
python3 build_db.py \
    --rules data/easa_part145.jsonl \
    --tcds  data/tcds.jsonl \
    --out   data/aero_snap_eu_v1.sqlite \
    --dataset-version v1-poc
cp data/aero_snap_eu_v1.sqlite ../AeroSnapEU/Resources/
```

## What's in this folder

### iOS app (`AeroSnapEU/`)
Forked verbatim from `../Aero-Snap/AeroSnap/` on 2026-06-02, with the
following adjustments:

- Module renamed `AeroSnap` → `AeroSnapEU` (target / scheme / schema /
  test import / PurchaseManager.supporterProductID).
- UI strings rebranded to "Aero Snap (EU)" + EASA copy (Onboarding,
  AboutView, Search title, Parts tab label).
- AboutView Sources section rewritten for EASA Document Library +
  EUR-Lex + EASA TCDS + ad.easa.europa.eu.
- AboutView Disclaimer expanded from 4 to 5 clauses (added the
  "ADs not bundled — subscribe to ad.easa.europa.eu" clause).
- Privacy URL → `rangeareascent.github.io/Snap_Series/aerosnapeu/privacy/`.
- GitHub repo link → `RangeAreaScent/Aero-Snap-EU`.

Internal type names (ADSummary / FARSection / AeroRepository /
FavoriteAD / AircraftCollection / ADNote / ADNoteManager) are
**kept as Stage 1 placeholders** — Stage 2 renames them to EASA
domain types.

### data-pipeline (`data-pipeline/`)
New EU-specific ETL — US scripts deleted, replaced with:

- `schema.sql` — EU schema: `easa_regulations`, `type_certificates`,
  `certification_specs`, `part66_categories`, `part66_modules`,
  `aviation_topics`, `meta`. FTS5 mirrors + sync triggers.
- `extract_easa_rules.py` — Parses Easy Access Rules XML. PoC reads
  `fixtures/sample_part145.xml`; Stage 2 fetches from EASA.
- `extract_tcds.py` — Loads + dedup-validates `tcds_seed.jsonl`.
- `build_db.py` — JSONL → SQLite + FTS5 + meta stamp.
- `fixtures/sample_part145.xml` — Synthetic 2-section Part-145 fixture.
- `tcds_seed.jsonl` — 3 EASA TCDS entries (A320, ATR 72, CFM56).

See `data-pipeline/README.md` for the full story.

### Tests + CI
- `AeroSnapEUTests/` — inherited from US (smoke + Exporter tests).
  US-specific assertions (Boeing 737 ADs, 14 CFR 43.13, TCDS 3A12)
  will fail until Stage 2 fixtures are wired or tests are rewritten
  for EASA data.
- `.github/workflows/ci.yml` — updated for `AeroSnapEU.xcodeproj` +
  `AeroSnapEU` scheme. TCDS validation threshold lowered to ≥1 for PoC.

## Decisions log

See `SPEC.md` §9 for now. As decisions accumulate, migrate to
`memory/project_aero_eu_decisions.md` (per series convention).

## What's NOT built yet

- Internal-type rename pass (Stage 2)
- Real EASA Easy Access Rules XML fetch (Stage 2)
- Part-66 categories + modules seed (Stage 2)
- Topic index seed (Stage 2)
- TCDS seed growth 3 → ~200 (Stage 2)
- EU-specific app icon family (Stage 2 design pass)
- StoreKit product registration (Apple Developer cert deferred ~2026-06-30)
- Privacy Policy page (independent of cert — can author anytime)
- TestFlight + App Store submission (Apple cert dependency)
- Desktop sister `Aero Snap (EU)_Mac_Win_app/` (deferred until iOS stabilizes)
