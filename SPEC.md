# Aero Snap (EU) — Domain Spec

> As-built spec for the iOS app. Derived from
> `../SNAP Series Plan/Snap series spec global/G04_EASA_Aviation_Snap_Spec.md`
> (the global track ideation spec) and the US/FAA sibling at
> `../Aero-Snap/SPEC.md`. This file diverges from G04 where the
> sibling's lessons-learned argued for a different shape; G04 wins on
> domain decisions, the US Aero structure wins on app shape.
>
> Last updated 2026-06-03 (Stage 2 data landed: real EASA fetch for
> the Continuing Airworthiness publication — 329 Easy Access Rules
> sections across 8 Parts, AMC inline on 188 / GM inline on 100;
> 3.5 MB bundled SQLite; iPhone 17 sim build green).

## 0. Position in the Snap series

- **Series ID:** G04 (Global track, Phase 2)
- **Sister of:** Aero Snap (US/FAA) — same shell, EU corpus
- **Bundle ID:** `com.ryan.aerosnap.eu` (per playbook §4 global
  pattern `com.ryan.<name>snap.<cc>`)
- **Display name:** `Aero Snap (EU)` — parens-CC suffix per
  playbook §4 (codified 2026-05-31).
- **Folder names:** `Aero-Snap-EU/` (iOS) + `Aero Snap (EU)_Mac_Win_app/`
  (desktop — Stage 2+, deferred).

## 1. The dataset

| Source | Coverage | License | Stage 2 (current) | Ship target |
|---|---|---|---|---|
| **EASA Easy Access Rules — Continuing Airworthiness** (Part-M / 145 / 66 / 147 / CAMO / CAO / ML / T) | All sections + AMC + GM inline | Commission Decision 2011/833/EU | **329 sections** (real EASA Sep-2025 revision); AMC inline on 188, GM inline on 100 — **verified parser-complete vs raw `er:topic` XML** (Stage 3 polish 2026-06-03). Parts with low AMC/GM coverage (CAO 17/36 + 6/36; ML 11/36 + 8/36; T 9/22 + 3/22) reflect EASA publication content, not extraction gaps. | Same publication, refreshed each EASA Major Revision |
| **EASA Easy Access Rules — Initial Airworthiness** (Part-21) | All sections + AMC + GM | Commission Decision 2011/833/EU | **178 sections** (real EASA Nov-2025 revision) | Add via Stage 2.5 (separate publication) — ✅ landed Stage 2.5 |
| **EASA TCDS** metadata | EU-certified aircraft / engines / propellers | EU public sector reuse | **93 entries** (Aircraft 60 / Engine 28 / Propeller 5) — 58→93 via verified EASA landing-page automated scrape only; hand-curated guesses were discarded after a stability check found TCDS-number collisions with verified rows | ~200 commodity types (gated on EASA's JS-rendered sub-pages — headless-browser rendering or hand-verification cycle required) |
| **Certification Specifications (CS-XX)** | CS-25 / CS-23 / CS-E / CS-P metadata | EU public sector reuse | **22 entries** (CS-22 ~ CS-VTOL/CS-DEF — full EASA-published set) ✅ landed Stage 3 | Metadata + EASA Document Library links (PDFs external) |
| **Part-66 license reference** | Categories (A / B1.x / B2 / B3 / C / L) + 17 modules | Annex III of EU 1321/2014 | **13 categories + 22 modules** (incl. 7A/7B + 11A/11B/11C + 17A/17B splits) ✅ landed Stage 2.5 | Full Part-66 module mapping |
| **Topic index** | Workflow shortcuts (Release to Service, Component Maintenance, Type Rating …) | Hand-curated | **20 entries** ✅ landed Stage 2.5 | ~20 entries |

### 1.6 ★ Excluded by design — Airworthiness Directives

**EASA ADs are NOT bundled.** This is the central divergence from the
US/FAA sibling and is non-negotiable per G04 spec §2-6 + §13:

- EASA AD issuance cadence is **bi-weekly**. Aero Snap (US) gets
  away with quarterly bundles because FAA AD cadence is similar to
  Easy Access Rules — but EASA AD lag would put a Part-66 licence
  at risk.
- Up to **90 days** of lag between an EASA AD's effective date and
  the next app bundle = unacceptable miss-compliance risk.
- Surfaced clearly: onboarding feature row + About → Disclaimer +
  Database section all repeat the message and direct users to
  ad.easa.europa.eu for real-time alerts.

**Also excluded** (per G04 §2-6): Safety Information Bulletins,
Proposed ADs, aircraft registration data, AOC lists, airport/airspace
data.

### 1.7 Storage

Bundled SQLite at `AeroSnapEU/Resources/aero_snap_eu_v1.sqlite`,
schema in `data-pipeline/schema.sql`. **Realistic ship size: ~5–8 MB**
(2026-06-03 measured: 4.77 MB → ~5 MB once TCDS 145→200 lands; plus
~1 MB headroom for future EASA revision growth).

**Note on G04 §3-1's 74–78 MB target.** The original G04 spec budgeted
74–78 MB on assumptions that no longer hold:
- ★ EASA ADs would be bundled (§1.6 now excludes them — ADs alone
  account for most of the original budget).
- ★ Full TCDS catalog ~200 with multi-MB PDFs inline. Current design
  ships TCDS as metadata-only with EASA Document Library links
  (sibling pattern to CS-XX in §1.1).
- ★ AMC/GM bundled separately from IRs as standalone PDFs. Current
  parser inlines AMC + GM into the same `easa_regulations` row, which
  is more storage-efficient.

Measured content: 507 sections × avg 6 KB total (body + AMC + GM) ≈
3.0 MB plain text; +1.8 MB FTS5 index + indexes + metadata = 4.77 MB
DB. Empirically full extraction is already in place — there is no
hidden corpus left to land that would push toward 74 MB.

Current build = `v1-real-2025-09-continuing+2025-11-initial+part66+
topics+tcds+cs` (507 regulations + 145 TCDS + 22 CS-XX + 13 Part-66
categories + 22 modules + 20 topics).

### 1.8 Update cadence

Per G04 §11: bundle refresh tied to EASA Easy Access Rules **Major
Revisions** (typically 1–2 per year, e.g. Nov + May). Quarterly
SNAP_SERIES_STATUS cadence policy applies as ceiling.

## 2. The item shape

Six top-level entities — see `data-pipeline/schema.sql` for the
authoritative DDL. FTS5 shadow tables for `easa_regulations` and
`type_certificates`.

| Entity | PK | Searchable on | Detail-screen fields |
|---|---|---|---|
| `easa_regulations` | `id` (e.g. `part-145-145-a-50`) | section_id, citation, heading, body, AMC, GM | + part_code, subpart, regulation_root, last_amended, pdf_url |
| `type_certificates` | `tcds_number` (e.g. `EASA.A.064`) | tcds_number, manufacturer, models, certification_basis | + category, issue_date, last_revision, specifications JSON, pdf_url |
| `certification_specs` | `cs_code` | cs_code, cs_name | + description, current_amendment, pdf_url |
| `part66_categories` | `category_code` | category_code, category_name | + privileges, basic_experience, related_modules |
| `part66_modules` | `module_number` | module_number, module_name | + description, required_for |
| `aviation_topics` | `topic_slug` | topic_name, description | + related_parts |

## 3. Identity

- **Display name:** Aero Snap (EU)
- **Tagline:** "Every EASA Part, AMC/GM, and TCDS — offline, on the
  hangar floor."
- **Target persona:** Part-66 certifying staff (Cat A / B1.x / B2 /
  B3 / C / L), Part-145 organisation Quality Managers, Part-CAMO
  airworthiness reviewers, Part-147 maintenance training instructors,
  MROs (Lufthansa Technik, Air France Industries, ITP Aero, etc.).
- **Bundle id:** `com.ryan.aerosnap.eu`
- **Geography:** EU 27 + Iceland / Norway / Switzerland / Liechtenstein.
  UK CAA is a separate future app (Brexit).
- **Folder naming:** `Aero-Snap-EU/` (iOS) per playbook §4 hyphenated
  pattern. Workspace folder originally `Aero-Snap(EU)/` (with
  parens); renamed to hyphenated form 2026-06-02 for shell + CLI
  ergonomics + sibling parity with `Aero-Snap/`.

## 4. App shape — mirrors US Aero Snap (5 tabs)

Per user decision 2026-06-02: keep the US sibling's 5-tab shell
verbatim, swap the FAR tab label for `Parts` (the EASA Easy Access
Rules Parts browser).

```
ContentView
└── TabView (5)
    ├── 🔍 Search    — 5 modes: Regulation ID / Part / Topic / TCDS / AMC·GM FTS
    ├── 📜 Parts     — Part-M / 145 / 66 / 147 / CAMO / CAO / ML / Part-21 tree
    ├── ⭐ Favorites
    ├── 📁 Collections
    └── ⚙️ Settings
```

(G04 §5 proposes 7 tabs including separate "Part-66 License" + "TCDS
Catalog" tabs. Folded into Search modes + Parts browser to keep the
5-tab IA. Will revisit if user testing shows the fold-in hurts
discoverability.)

### Search modes (mirrors US sibling's 5-mode picker)

1. **Regulation ID** — direct lookup ("145.A.50", "M.A.301", "66.A.20")
2. **Part** — browse tree (Part-M / 145 / 66 / 147 / CAMO / CAO / ML / Part-21)
3. **Topic** — workflow shortcut ("Release to Service" → joined cross-Part hits)
4. **TCDS** — type certificate lookup ("A320", "CF6-80C2")
5. **AMC / GM FTS** — full-text across regulation body + AMC + GM

## 5. Premium model

Defaults inherited from US Aero Snap — to revisit before submission.

- iOS premium: 4 standard themes (Sky Blue / Peach Pink / Deep Charcoal /
  Blueberry) + alternate icons
- One-time price: TBD (Wave 3 / Phase 2 pricing under review)
- iOS StoreKit product ID: `com.ryan.aerosnap.eu.supporter`

## 6. Per-platform deviations from the shared shell

Domain extensions (per playbook §7 + §12 #2 — shell stays, workflow
surface allowed to grow):

- **`Parts` tab** (5th tab) — EASA Easy Access Rules Parts browser
  (sibling tab to US Aero's `FAR`, same shape).
- **5 search modes** vs the default 1.
- **AD-not-bundled banner** — onboarding + About + (eventually) home
  search screen footer carry the "subscribe to ad.easa.europa.eu"
  message.

Each will be logged in HANDOFF.md manager-block `Deviations` as
features land.

## 7. What's explicitly NOT in v1

- **EASA Airworthiness Directives** (see §1.6)
- iCloud sync (Pro-only on a future version)
- Multi-language UI (English only — EU aviation runs on ICAO English)
- Widgets / shortcuts
- Aircraft Registration lookup (member-state registries change daily, won't bundle)
- AOC list (varies, won't bundle)
- Airport / airspace data (separate domain)
- N-Number / G-Reg / D-Reg direct lookup
- Service Bulletins (manufacturer-issued, not EASA)
- UK CAA equivalents (Brexit → separate future app)

## 8. Build status (2026-06-03)

- ✅ Folder + project rename (`Aero-Snap(EU)/` → `Aero-Snap-EU/`)
- ✅ Bundle id `com.ryan.aerosnap.eu` locked at scaffold (playbook §4)
- ✅ Module rename `AeroSnap` → `AeroSnapEU` (target, scheme, schema,
  test import, PurchaseManager `supporterProductID`)
- ✅ UI strings — App title, Onboarding, About (5 disclaimer clauses,
  EASA sources, Privacy URL `/aerosnapeu/privacy/`, GitHub repo link),
  Search title, Parts tab label
- ✅ CI workflow updated (project + scheme name)
- ✅ Data pipeline real EASA fetch — `extract_easa_rules.py` downloads
  EASA's Continuing Airworthiness publication (`/en/downloads/136699/en`),
  caches under `data-pipeline/cache/`, parses 32 MB Word OOXML via
  `lxml` against `er:topic` semantic markup, joins `sdt-id → w:sdt`
  for body text, classifies by `TypeOfContent` into IR/AMC/GM, groups
  by section_id. **329 sections** across Part-M/145/66/147/CAMO/CAO/ML/T
  (AMC inline on 188, GM inline on 100). `build_db.py` produces a
  self-contained 3.5 MB SQLite (WAL folded back at finalise).
  FTS5 `'certificate release service'` returns 145.A.50 ✓
- ✅ iOS build green on iPhone 17 sim (Xcode 26.5) against the real
  3.5 MB SQLite — `xcodegen generate` + `xcodebuild build` ✓
- ✅ **Data-layer rewrite for EU runtime (Phase A, 2026-06-03)** —
  `AeroRepository` SQLite filename + every query repointed to EU
  schema; `SearchMode` 7 FAA modes → 5 EU modes (SPEC §4); `SearchHit`
  cases now `.regulation`/`.tcds`/`.topic`; Views (`ADRow`/`FARRow`/
  `ADDetailView`/`FARView`/`SearchView`/`FavoritesView`/`CollectionsView`/
  `TCDSDetailView`/`TopicDetailView`) all rewritten for EU shape;
  `AeroCopier`/`Exporter` columns rewritten for EASA citations;
  deleted `Views/Search/ACView.swift` and `Views/Aircraft/` (no
  EU equivalents). 17 EU smoke tests pass on iPhone 17 sim.
- ⏸️ Visual UX smoke (user opens in Xcode + Cmd-R — final pass before Phase B)
- ⏸️ Part-21 (Initial Airworthiness) — separate EASA publication,
  Stage 2.5
- ⏸️ Part-66 category + module seed (Stage 2.5)
- ⏸️ Topic index seed (Stage 2.5)
- ⏸️ CS-XX metadata seed (Stage 2.5)
- ⏸️ TCDS seed growth: 3 → ~200 (Stage 2.5)
- ✅ **Phase B internal-symbol rename** (2026-06-03) — non-SwiftData
  types consolidated and renamed: `ADSummary`+`FARSection`→
  `EASARegulation`, `ADDetail`→`EASARegulationDetail`,
  `AeroRepository`→`EASARepository`, `ADRow`→`RegulationRow`,
  `FARRow`→`RegulationSectionRow`, `ADDetailView`→
  `RegulationDetailView`, `FARView`→`PartsView`, `FARPartView`→
  `PartView`, `FARDetailView` deleted; `Views/FAR/`→`Views/Parts/`.
  17/17 tests still green.
- ⏸️ **Phase B.5 — SwiftData @Model rename + V2 migration**.
  `FavoriteAD`/`AircraftCollection`/`AircraftCollectionItem`/
  `ADNote` + their managers + the `adNumber` column. Scoped as its
  own PR because @Model class renames need a versioned schema +
  custom migration stage.
- ⏸️ App icon family — currently inherits US Aero artwork; needs an
  EU-specific primary + 4 premium variants (Stage 2 design pass).
- ⏸️ Desktop sister (`Aero Snap (EU)_Mac_Win_app/`) — deferred until
  iOS reaches feature parity.

## 9. Decisions log

See `memory/` (Stage 2 — none yet). Decisions worth carrying forward
from this session:

- **2026-06-02 — Folder rename `(EU)` → `-EU`.** Hyphenated form per
  playbook §4. Parens cause shell-quoting friction; sibling
  `Aero-Snap/` is hyphenated so they read consistently in `ls`.
- **2026-06-02 — Excluding EASA ADs (G04 §2-6 confirmed).** Resolves
  the inherited US-sibling HANDOFF assumption that EASA ADs would be
  bundled.
- **2026-06-02 — 5-tab IA, not G04's 7-tab.** Part-66 License and
  TCDS Catalog fold into Search modes + the Parts browser respectively.
- **2026-06-02 — Stage 1 keeps US sibling's internal type names**
  (`ADSummary`, `FARSection`, `AeroRepository`, `FavoriteAD`,
  `AircraftCollection`, `ADNote`, `ADNoteManager`) as placeholder
  containers for EASA-domain entities. Full domain rename is Stage 2
  (~50 file edit + tests). Rationale: getting the EU-branded shell
  compiling and the data pipeline producing real EASA data is more
  valuable now than the internal cosmetics.
- **2026-06-03 — Continuing Airworthiness publication bundles 8 Parts;
  Part-21 deferred to Stage 2.5.** EASA ships
  Part-M/145/66/147/CAMO/CAO/ML/T as one XML zip (Regulation EU
  1321/2014). Part-21 (Initial Airworthiness, Regulation EU 748/2012)
  is a separate publication. The Continuing Airworthiness bundle is
  the day-to-day maintainer corpus (90%+ of workflow value); Part-21
  is more relevant to design/production approval staff. Shipping
  Continuing Airworthiness first is the right slice.
- **2026-06-03 — `extract_easa_rules.py` parsing strategy.** EASA's
  XML is a Word Open XML (OOXML) flat-package with semantic `er:topic`
  metadata wrappers (21 attributes each: Domain, RegulatorySource,
  TypeOfContent, Keywords, ApplicabilityDate, AircraftCategory,
  RegulatedEntity, ParentIR, …). Topics are metadata-only; body text
  lives in `w:sdt` (Word structured-document-tag) blocks joined via
  `sdt-id`. The parser builds an `sdt-id → w:sdt` index, classifies
  topics by `TypeOfContent` (IR / AMC / GM), parses section_id from
  `source-title` via a regex over the known Part prefixes, and emits
  one `easa_regulations` row per section_id with body + amc_text +
  gm_text inline. **Pitfall caught during impl:** "AMC to IR
  (Acceptable means of compliance to implementing rule);" contains
  the substring "implementing rule" — naive IR-first classification
  flipped all AMCs into IR bodies. Classifier now checks AMC/GM
  first.
- **2026-06-03 — `build_db.py` self-contained SQLite finalise.**
  Bundle resources can't ship `.sqlite-wal` / `.sqlite-shm` sidecars,
  so the build script now calls `PRAGMA wal_checkpoint(TRUNCATE)`
  followed by `PRAGMA journal_mode = DELETE` before close, and
  sweeps any stale sidecars from the output directory.
- **2026-06-03 — Stage 2 Phase A: data layer rewritten, Stage 1
  placeholder type names retained.** The Stage 1 wrap-up under-described
  the runtime risk: the inherited US data-layer code was build-green
  but would have `assertionFailure`d on first sim launch (wrong SQLite
  filename + queries against missing FAA tables `airworthiness_directives`/
  `far_sections`/`advisory_circulars`). Phase A reshapes the inherited
  types (kept the names — `ADSummary` now holds an EASA regulation
  row) and rewrites the entire data layer end-to-end. Phase B handles
  the cosmetic symbol rename across ~24 files and a SwiftData V2
  migration for the `adNumber` → `regulationID` column rename. Going
  Phase A → B (data-layer correctness before symbol cleanup) gave a
  faster cycle: tests prove the data path, then Phase B is mechanical
  s/// with the safety net of a green test suite.
- **2026-06-03 — Phase A search mode redesign (SPEC §4 implemented).**
  Six modes (`all`, `regulationID`, `topic`, `tcds`, `fts`) with EASA-
  shaped placeholders ("e.g. 145.A.50, M.A.301", "Release to Service",
  etc.) replace the seven FAA modes. The `topic` mode currently
  returns empty (Stage 2.5 seeds `aviation_topics`). The TCDS sub-
  filter chip strip survives (Aircraft / Engine / Propeller).
- **2026-06-03 — TCDSDetailView "View applicable ADs" cross-link
  removed; deferred to Stage 2.5.** The US sibling's "find ADs for
  this aircraft" had no EU equivalent (EASA AD is excluded; even if
  it were bundled the EASA TCDS catalog doesn't carry a manufacturer/
  serial-range matrix the way FAA TCDS does). Future: "Easy Access
  Rules referencing this type" once Part-21 (Initial Airworthiness)
  data lands.
- **2026-06-03 — Phase B symbol rename split into B (non-SwiftData)
  + B.5 (SwiftData @Model).** Mechanical `perl -i -pe` sweep across
  24 .swift files landed all non-SwiftData renames in one shot
  (ADSummary+FARSection consolidated into EASARegulation since they
  were identical shape; AeroRepository→EASARepository; view types
  + file/dir renames). SwiftData @Model class renames
  (FavoriteAD/AircraftCollection/AircraftCollectionItem/ADNote)
  carved off into Phase B.5 because they require an
  `AeroSnapEUSchemaV2` definition + custom migration stage with
  willMigrate/didMigrate to copy V1 rows → V2 and rename `adNumber`
  column → `regulationID`. Higher-risk surface, distinct PR.
- **2026-06-03 — `AeroCopier.swift` keeps its name.** "Aero" is the
  app brand prefix (Aero Snap), not a US-specific token like AD or
  FAR. Same logic kept `AeroSnapEU` as the module name, `AeroSnapEUApp`
  as the App struct, etc.
