# Aero Snap (EU)

> Every EASA Part, AMC/GM, and TCDS — offline, on the hangar floor.

iOS reference app for EASA Easy Access Rules (Part-M / Part-145 /
Part-66 / Part-147 / Part-CAMO / Part-CAO / Part-ML / Part-21), AMC &
GM, EASA Type Certificate Data Sheets, and Part-66 licence reference.
Designed for Part-66 certifying staff, Part-145 organisation Quality
Managers, Part-CAMO airworthiness reviewers, and Part-147
maintenance-training instructors who need fast, offline access to
authoritative source material — without ads, accounts, or telemetry.

EU sister of [Aero Snap](../Aero-Snap/) (US/FAA). Same shell, EASA
corpus.

## ⚠️ Airworthiness Directives are NOT bundled

EASA ADs are issued bi-weekly. A quarterly app-bundle refresh would
lag by up to 90 days — long enough that a missed AD could suspend a
Part-66 licence or Part-145 organisation approval. AD compliance must
go through the **EASA Safety Publications Tool**
(<https://ad.easa.europa.eu/>) and the user's national aviation
authority's alert channel. This is non-negotiable per
[`SPEC.md`](SPEC.md) §1.6 and surfaced clearly in the app's
onboarding + About → Disclaimer.

## What's in the bundle (Stage 2 — Sep 2025 EASA revision)

- **329 EASA Easy Access Rules sections** from the official
  *Easy Access Rules for Continuing Airworthiness* publication
  (Regulation (EU) No 1321/2014, Sep-2025 revision):
  Part-M (90) · Part-145 (42) · Part-CAMO (37) · Part-66 (36) ·
  Part-CAO (36) · Part-ML (36) · Part-147 (30) · Part-T (22).
- **AMC + GM rendered inline** on each section (188 sections carry
  AMC text, 100 carry GM text), so the detail view mirrors EASA's
  own "rule + AMC + GM on one page" layout.
- **3 EASA TCDS entries** (Airbus A320 family, ATR 72 family, CFM56)
  — hand-curated seed; growing to ~200 in Stage 2.5.
- Schema is also built out for Certification Specifications (CS-XX),
  Part-66 categories + modules, and a Topic index — those seeds
  land in Stage 2.5. **Part-21 (Initial Airworthiness)** is a
  separate EASA publication and is on the Stage 2.5 list too.

Total bundle today: **3.5 MB**. Ship target ~74–78 MB (per
[G04 spec](../SNAP%20Series%20Plan/Snap%20series%20spec%20global/G04_EASA_Aviation_Snap_Spec.md)
§3-1) once Part-21 + CS-XX + larger TCDS catalog land.

## Features (inherited from US sibling)

- **Five search modes** — Regulation ID / Part browse / Topic / TCDS /
  AMC·GM full-text (FTS5)
- **Collections** — per-registration folders for compliance tracking
- **Favorites + Notes** — star regulations, attach free-text notes
- **PDF/CSV export** — favorites and collections, sharable via system share sheet
- **7 themes** — System / Light / Dark free, plus 4 premium (Sky Blue,
  Peach Pink, Deep Charcoal, Blueberry) unlocked by the optional
  supporter purchase
- **Fully offline** — no network calls outside of the optional in-app
  purchase and user-tapped "Open on EASA" links

## Repository layout

```
Aero-Snap-EU/
├── AeroSnapEU/                # SwiftUI iOS app (Swift 6.0, iOS 26.5+)
│   ├── Data/
│   │   ├── Models/            # ADSummary, FARSection, TCDSummary, etc. (Stage 1 placeholders — Stage 2 renames to EASA domain)
│   │   ├── Repository/        # actor wrapping stdlib SQLite3
│   │   └── SwiftData/         # VersionedSchema + MigrationPlan
│   ├── Views/                 # 5-tab structure (Search / Parts / Favorites / Collections / Settings)
│   ├── ViewModels/            # SearchViewModel with debounce
│   ├── Managers/              # Favorites, AircraftCollections, ADNotes, Theme, Purchase
│   ├── Export/                # CSV + PDF builders
│   └── Resources/             # bundled SQLite (gitignored — regenerate via pipeline)
├── AeroSnapEUTests/           # Swift Testing smoke suite (inherited from US, partly needs rewrite for EASA fixtures)
├── data-pipeline/             # Python ETL — EASA Easy Access Rules + TCDS seed
└── tools/                     # helper scripts (e.g. make_app_icon.py)
```

## Build

Requires Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen),
and Python 3.11+ for the data pipeline.

```bash
brew install xcodegen           # if not already installed

# Generate the SQLite bundle (real EASA fetch — ~30 s first run, cached after):
cd data-pipeline
pip install -r requirements.txt
python3 extract_easa_rules.py --out data/easa_rules.jsonl   # caches the zip
python3 extract_tcds.py        --out data/tcds.jsonl
python3 build_db.py \
    --rules data/easa_rules.jsonl \
    --tcds  data/tcds.jsonl \
    --out   data/aero_snap_eu_v1.sqlite \
    --dataset-version v1-real-continuing-airworthiness-2025-09
cp data/aero_snap_eu_v1.sqlite ../AeroSnapEU/Resources/

# When EASA publishes a new revision, force a re-download:
python3 extract_easa_rules.py --refresh --out data/easa_rules.jsonl

# Build the iOS app:
cd ..
xcodegen generate
open AeroSnapEU.xcodeproj       # Xcode 16+
# Set scheme destination to iPhone 17 simulator (Cmd-Shift-,) → Run (Cmd-R)
```

Headless run:

```bash
xcodebuild test -project AeroSnapEU.xcodeproj -scheme AeroSnapEU \
    -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest'
```

## Data sources

All bundled EASA and EUR-Lex documents are reused under **Commission
Decision 2011/833/EU** (free reuse of European Commission documents).

| Dataset | Source | Pipeline |
|---------|--------|----------|
| EASA Easy Access Rules | EASA Document Library (XML) | `data-pipeline/extract_easa_rules.py` |
| EU Regulations (Basic + Initial + Continuing Airworthiness) | EUR-Lex | (referenced from each Easy Access Rules section) |
| Type Certificate Data Sheets | EASA TCDS catalog (hand-curated seed) | `data-pipeline/extract_tcds.py` + `tcds_seed.jsonl` |
| Airworthiness Directives | **NOT BUNDLED** — live link only | <https://ad.easa.europa.eu/> |
| Certification Specifications (CS-XX) | EASA Document Library (Stage 2) | — |

## Sister project

The US/FAA sibling lives at [`../Aero-Snap`](../Aero-Snap/). Same
shell + 5-tab IA; the central difference is the dataset and the
AD-not-bundled decision. See [`SPEC.md`](SPEC.md) §0 for the relationship.

## Privacy

[Full Privacy Policy](PRIVACY.md) — TL;DR: Aero Snap (EU) does not
collect, transmit, or store any personal information. No analytics,
no ads, no tracking, no account required.

The same policy will be mirrored at
<https://rangeareascent.github.io/Snap_Series/aerosnapeu/privacy/>
once authored (Stage 2).

## License

App source: project-internal — see project repository for licensing
terms. Bundled EASA and EUR-Lex documents are reused under Commission
Decision 2011/833/EU.

## Acknowledgments

- EASA and the Publications Office of the European Union for keeping
  the Easy Access Rules corpus freely accessible in XML form.
- The Part-66 / Part-145 / Part-CAMO community whose audit checklists
  and AMC walk-throughs shaped the search-mode design.
- Sibling Snap apps (Aero Snap, ICD Snap, DOT Snap, LOINC Snap, etc.)
  for the shared theme system and UX patterns.
