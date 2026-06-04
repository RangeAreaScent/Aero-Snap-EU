# Aero Snap (EU) — data-pipeline

Python ETL that turns EASA public-domain reference material into the
bundled SQLite shipped inside the iOS app
(`AeroSnapEU/Resources/aero_snap_eu_v1.sqlite`).

> **Stage 2 — real EASA fetch landed (2026-06-03).** The
> Continuing Airworthiness publication is downloaded from EASA's
> Document Library, cached locally, parsed via `lxml` against the
> `er:topic` semantic markup, classified by `TypeOfContent` into
> IR/AMC/GM, and grouped by section_id. 504 IR topics → 329 unique
> sections across 8 Parts. Part-21 (Initial Airworthiness) is a
> separate publication and is on the Stage 2.5 list. The synthetic
> two-section fixture is preserved (`--source fixture`) as a
> parser smoke test that runs offline.

## What's bundled

Per `../AeroSnapEU/Resources/aero_snap_eu_v1.sqlite`, built from
`schema.sql` (current build: `v1-real-continuing-airworthiness-2025-09`,
3.5 MB):

| Entity | Source | Stage 2 (current) | Stage 2.5+ target |
|---|---|---|---|
| EASA Easy Access Rules sections | EASA Document Library — Continuing Airworthiness XML | **329** sections across Part-M / 145 / 66 / 147 / CAMO / CAO / ML / T | + Part-21 (Initial Airworthiness, separate publication) |
| AMC inline with sections | same XML, `TypeOfContent="AMC to IR"` | 188 sections carry AMC | full coverage as EASA publishes |
| GM inline with sections | same XML, `TypeOfContent="GM to IR"` | 100 sections carry GM | full coverage as EASA publishes |
| EASA TCDS metadata | EASA TCDS catalog (hand-curated seed) | 3 (A320 / ATR 72 / CFM56) | ~200 commodity types |
| Certification Specifications (CS-XX) | EASA Document Library | — | CS-25, CS-23, CS-E, CS-P metadata |
| Part-66 categories + modules | Annex III of EU 1321/2014 | — | All categories + 17 modules |
| Topic index | Hand-curated (workflow shortcuts) | — | ~20 entries |

## Why XML, not PDF, for Easy Access Rules

EASA publishes the consolidated Easy Access Rules in XML as well as
PDF. The XML is the only stable parse target across revisions — PDF
layouts drift between Major Revisions. License is Commission Decision
2011/833/EU (free reuse of European Commission documents).

## Why hand-curated seed for TCDS

EASA's TCDS catalog is browsable but does not expose a clean
machine-readable feed. Hand-curating a ~200-entry seed (most-cited
commodity GA + transport + engine types) matches the US Aero Snap
TCDS pattern and is realistic Stage 1 work. CI validates seed
structure (no dup tcds_number, required fields present).

## Why AD (Airworthiness Directives) are NOT bundled

EASA AD issuance cadence is bi-weekly. A quarterly app-bundle refresh
would lag by up to 90 days — enough that a missed AD could suspend a
Part-66 licence or Part-145 organisation approval. AD compliance must
go through ad.easa.europa.eu and the user's national aviation
authority's alert channel. This is documented in `../SPEC.md` §1.6
and surfaced in the app's onboarding + About → Disclaimer copy.

This is the **central divergence** from the US/FAA sibling, which
*does* bundle FAA ADs (quarterly cadence works for that corpus).

## End-to-end run

```bash
cd data-pipeline
pip install -r requirements.txt          # first time only

# Real EASA fetch (~30 s first time, then cached under cache/):
python3 extract_easa_rules.py --out data/easa_rules.jsonl
python3 extract_tcds.py        --out data/tcds.jsonl
python3 build_db.py \
    --rules data/easa_rules.jsonl \
    --tcds  data/tcds.jsonl \
    --out   data/aero_snap_eu_v1.sqlite \
    --dataset-version v1-real-continuing-airworthiness-2025-09
cp data/aero_snap_eu_v1.sqlite ../AeroSnapEU/Resources/

# Force re-download (after EASA publishes a new revision):
python3 extract_easa_rules.py --refresh --out data/easa_rules.jsonl

# Offline parser smoke test (synthetic fixture, no network needed):
python3 extract_easa_rules.py --source fixture --out /tmp/easa_fixture.jsonl
```

Smoke-test the SQLite:

```bash
sqlite3 data/aero_snap_eu_v1.sqlite \
    "SELECT section_id, heading FROM easa_regulations
     WHERE id IN (SELECT id FROM regulation_fts WHERE regulation_fts MATCH 'certificate release service') LIMIT 3;"
# Expected: 145.A.10|Scope · 145.A.30|Personnel requirements · 145.A.50|Certification of maintenance
```

## Files

- **`schema.sql`** — Authoritative DDL for `aero_snap_eu_v1.sqlite`.
  Tables: `easa_regulations`, `type_certificates`,
  `certification_specs`, `part66_categories`, `part66_modules`,
  `aviation_topics`, `meta`. Plus FTS5 mirrors with sync triggers.
- **`extract_easa_rules.py`** — Parses Easy Access Rules XML
  (fixture in PoC; real EASA endpoint in Stage 2). Outputs JSONL.
- **`extract_tcds.py`** — Loads + validates `tcds_seed.jsonl`,
  emits JSONL with dedup + required-field guard.
- **`build_db.py`** — JSONL → SQLite + FTS5 + meta. Stamps build
  date, dataset version, license, row counts.
- **`fixtures/sample_part145.xml`** — Synthetic two-section fixture
  for PoC. **NOT** the real EASA document; replace in Stage 2.
- **`tcds_seed.jsonl`** — Hand-curated EASA TCDS (3 entries to seed
  Stage 1; grow to ~200 in Stage 2).
- **`requirements.txt`** — `requests`, `beautifulsoup4`, `lxml`,
  `pypdf`, `tenacity` (pre-pinned for the Stage 2 real-fetch work).

## Stage 2 work-list

- [x] **Real `extract_easa_rules.py`** — fetches + caches EASA Easy
      Access Rules XML for the Continuing Airworthiness publication
      (8 Parts: M / 145 / 66 / 147 / CAMO / CAO / ML / T). Landed
      2026-06-03.
- [x] **AMC + GM extraction from same XML stream** — same script,
      classifies by `TypeOfContent`, joins back to sections by
      section_id parsed from `source-title`. 188 sections carry
      AMC, 100 carry GM in the current build.
- [ ] **Part-21 (Initial Airworthiness)** — separate EASA publication,
      Stage 2.5. Extend `extract_easa_rules.py` to ingest a second zip.
- [ ] `extract_cs.py` — CS-XX metadata scrape.
- [ ] Part-66 seed (`part66_seed.jsonl`) — categories + modules from
      Annex III of EU 1321/2014.
- [ ] Topic index seed (`topics_seed.jsonl`).
- [ ] TCDS seed growth: 3 → ~200.
- [ ] CI hook (`.github/workflows/ci.yml`) — py_compile + TCDS seed
      structural validation (mirrors US Aero Snap pattern).
