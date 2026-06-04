-- Aero Snap (EU) — bundled SQLite schema
-- Authority: G04_EASA_Aviation_Snap_Spec.md §3
-- Build: data-pipeline/build_db.py

PRAGMA foreign_keys = ON;

-- ============================================================
-- EASA Easy Access Rules
-- ============================================================
-- Part-M / Part-145 / Part-66 / Part-147 / Part-CAMO / Part-CAO /
-- Part-ML / Part-T / Part-21 (Initial Airworthiness).
-- Each section's body, AMC, and GM live together on one row so the
-- detail view can render them inline (EASA Easy Access Rules style).
CREATE TABLE IF NOT EXISTS easa_regulations (
    id                  TEXT PRIMARY KEY,    -- "part-145-145-a-50"
    regulation_root     TEXT NOT NULL,       -- "EU 1321/2014"
    part_code           TEXT NOT NULL,       -- "Part-M", "Part-145", "Part-66"
    subpart             TEXT,                -- "A", "B", "F"
    section_id          TEXT NOT NULL,       -- "145.A.50"
    heading             TEXT NOT NULL,
    body                TEXT NOT NULL,
    citation            TEXT NOT NULL,       -- "Part-145 point 145.A.50"
    amc_text            TEXT,                -- Acceptable Means of Compliance
    gm_text             TEXT,                -- Guidance Material
    last_amended        TEXT,
    amendment_version   TEXT,
    pdf_url             TEXT
);
CREATE INDEX IF NOT EXISTS idx_easa_part ON easa_regulations(part_code);
CREATE INDEX IF NOT EXISTS idx_easa_section ON easa_regulations(section_id);

-- ============================================================
-- EASA Type Certificate Data Sheets (metadata only)
-- ============================================================
-- Full PDFs are external (links retained); a single row stores the
-- metadata + a JSON blob of headline specs (MTOW, engine options, …).
CREATE TABLE IF NOT EXISTS type_certificates (
    tcds_number         TEXT PRIMARY KEY,    -- "EASA.A.064"
    category            TEXT NOT NULL,       -- "Aircraft" | "Engine" | "Propeller"
    manufacturer        TEXT NOT NULL,
    models              TEXT NOT NULL,       -- "A320-211, A320-212, ..." (CSV)
    issue_date          TEXT,
    last_revision       TEXT,
    revision_number     TEXT,
    certification_basis TEXT,                -- "CS-25" etc.
    specifications      TEXT,                -- JSON blob — engine, MTOW, …
    pdf_url             TEXT
);

-- ============================================================
-- Certification Specifications (CS-XX)
-- ============================================================
-- Metadata only — bodies open via the EASA Document Library link
-- because the PDFs are too large to bundle.
CREATE TABLE IF NOT EXISTS certification_specs (
    cs_code             TEXT PRIMARY KEY,    -- "CS-25", "CS-23", "CS-E", "CS-P"
    cs_name             TEXT NOT NULL,       -- "Large Aeroplanes"
    description         TEXT,
    current_amendment   TEXT,                -- "Amendment 28"
    issue_date          TEXT,
    pdf_url             TEXT
);

-- ============================================================
-- Part-66 license — categories + modules
-- ============================================================
-- Mechanic-licence quick reference: which modules each category
-- requires, plus the privileges granted.
CREATE TABLE IF NOT EXISTS part66_categories (
    category_code       TEXT PRIMARY KEY,    -- "A1", "B1.1", "B1.2", "B1.3", "B1.4", "B2", "B3", "C", "L"
    category_name       TEXT NOT NULL,       -- "B1.1 Aeroplanes Turbine"
    privileges          TEXT,
    basic_experience    TEXT,
    related_modules     TEXT                 -- "1,2,3,4,5,6,7A,8,9A,10,11A,15,17A" (CSV)
);

CREATE TABLE IF NOT EXISTS part66_modules (
    module_number       TEXT PRIMARY KEY,    -- "1", "7A", "7B" (string so subdivisions fit)
    module_name         TEXT NOT NULL,
    description         TEXT,
    required_for        TEXT                 -- "A,B1,B2" (CSV of category families)
);

-- ============================================================
-- Topic index — shortcut to common cross-Part lookups
-- ============================================================
CREATE TABLE IF NOT EXISTS aviation_topics (
    topic_slug          TEXT PRIMARY KEY,    -- "release-to-service"
    topic_name          TEXT NOT NULL,
    description         TEXT,
    related_parts       TEXT                 -- "Part-145 145.A.50, Part-M M.A.801" (CSV)
);

-- ============================================================
-- Meta (build provenance)
-- ============================================================
CREATE TABLE IF NOT EXISTS meta (
    key                 TEXT PRIMARY KEY,
    value               TEXT NOT NULL
);

-- ============================================================
-- FTS5 indices
-- ============================================================
-- One per searchable entity; content='…' + content_rowid='rowid'
-- mirrors the base tables so they stay in sync via triggers below.
CREATE VIRTUAL TABLE IF NOT EXISTS regulation_fts USING fts5(
    id, part_code, section_id, citation, heading, body, amc_text, gm_text,
    content='easa_regulations', content_rowid='rowid'
);
CREATE VIRTUAL TABLE IF NOT EXISTS tcds_fts USING fts5(
    tcds_number, manufacturer, models, certification_basis,
    content='type_certificates', content_rowid='rowid'
);

-- ============================================================
-- FTS5 sync triggers (regulations)
-- ============================================================
CREATE TRIGGER IF NOT EXISTS easa_regulations_ai
AFTER INSERT ON easa_regulations BEGIN
    INSERT INTO regulation_fts(rowid, id, part_code, section_id, citation, heading, body, amc_text, gm_text)
    VALUES (new.rowid, new.id, new.part_code, new.section_id, new.citation, new.heading, new.body, new.amc_text, new.gm_text);
END;
CREATE TRIGGER IF NOT EXISTS easa_regulations_ad
AFTER DELETE ON easa_regulations BEGIN
    INSERT INTO regulation_fts(regulation_fts, rowid, id, part_code, section_id, citation, heading, body, amc_text, gm_text)
    VALUES ('delete', old.rowid, old.id, old.part_code, old.section_id, old.citation, old.heading, old.body, old.amc_text, old.gm_text);
END;
CREATE TRIGGER IF NOT EXISTS easa_regulations_au
AFTER UPDATE ON easa_regulations BEGIN
    INSERT INTO regulation_fts(regulation_fts, rowid, id, part_code, section_id, citation, heading, body, amc_text, gm_text)
    VALUES ('delete', old.rowid, old.id, old.part_code, old.section_id, old.citation, old.heading, old.body, old.amc_text, old.gm_text);
    INSERT INTO regulation_fts(rowid, id, part_code, section_id, citation, heading, body, amc_text, gm_text)
    VALUES (new.rowid, new.id, new.part_code, new.section_id, new.citation, new.heading, new.body, new.amc_text, new.gm_text);
END;

-- ============================================================
-- FTS5 sync triggers (TCDS)
-- ============================================================
CREATE TRIGGER IF NOT EXISTS type_certificates_ai
AFTER INSERT ON type_certificates BEGIN
    INSERT INTO tcds_fts(rowid, tcds_number, manufacturer, models, certification_basis)
    VALUES (new.rowid, new.tcds_number, new.manufacturer, new.models, new.certification_basis);
END;
CREATE TRIGGER IF NOT EXISTS type_certificates_ad
AFTER DELETE ON type_certificates BEGIN
    INSERT INTO tcds_fts(tcds_fts, rowid, tcds_number, manufacturer, models, certification_basis)
    VALUES ('delete', old.rowid, old.tcds_number, old.manufacturer, old.models, old.certification_basis);
END;
CREATE TRIGGER IF NOT EXISTS type_certificates_au
AFTER UPDATE ON type_certificates BEGIN
    INSERT INTO tcds_fts(tcds_fts, rowid, tcds_number, manufacturer, models, certification_basis)
    VALUES ('delete', old.rowid, old.tcds_number, old.manufacturer, old.models, old.certification_basis);
    INSERT INTO tcds_fts(rowid, tcds_number, manufacturer, models, certification_basis)
    VALUES (new.rowid, new.tcds_number, new.manufacturer, new.models, new.certification_basis);
END;
