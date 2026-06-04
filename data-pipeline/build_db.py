#!/usr/bin/env python3
"""
Build the bundled SQLite from JSONL extracts.

PoC scope (Stage 1):
- Reads `--rules` (EASA Easy Access Rules sections JSONL) and `--tcds`
  (EASA TCDS metadata JSONL).
- Applies `schema.sql` to a fresh SQLite at `--out`.
- Inserts all rows; FTS5 indices auto-populate via the triggers in
  `schema.sql`.
- Stamps the `meta` table with build date, dataset version, license,
  and per-table row counts (mirrored in the iOS About screen).

The final SQLite is then dropped into
`AeroSnapEU/Resources/aero_snap_eu_v1.sqlite` so the app bundle picks
it up at compile time.
"""
from __future__ import annotations

import argparse
import json
import sqlite3
import sys
from datetime import datetime, timezone
from pathlib import Path

SCHEMA_PATH = Path(__file__).parent / "schema.sql"


def apply_schema(conn: sqlite3.Connection) -> None:
    conn.executescript(SCHEMA_PATH.read_text(encoding="utf-8"))


def load_jsonl(path: Path):
    with path.open(encoding="utf-8") as fh:
        for raw in fh:
            raw = raw.strip()
            if raw:
                yield json.loads(raw)


def insert_regulations(conn: sqlite3.Connection, path: Path) -> int:
    cols = (
        "id", "regulation_root", "part_code", "subpart", "section_id",
        "heading", "body", "citation", "amc_text", "gm_text",
        "last_amended", "amendment_version", "pdf_url",
    )
    placeholders = ", ".join(["?"] * len(cols))
    sql = f"INSERT OR REPLACE INTO easa_regulations ({', '.join(cols)}) VALUES ({placeholders})"
    n = 0
    for row in load_jsonl(path):
        conn.execute(sql, tuple(row.get(c) for c in cols))
        n += 1
    return n


def insert_tcds(conn: sqlite3.Connection, path: Path) -> int:
    cols = (
        "tcds_number", "category", "manufacturer", "models",
        "issue_date", "last_revision", "revision_number",
        "certification_basis", "specifications", "pdf_url",
    )
    placeholders = ", ".join(["?"] * len(cols))
    sql = f"INSERT OR REPLACE INTO type_certificates ({', '.join(cols)}) VALUES ({placeholders})"
    n = 0
    for row in load_jsonl(path):
        conn.execute(sql, tuple(row.get(c) for c in cols))
        n += 1
    return n


def insert_part66_categories(conn: sqlite3.Connection, path: Path) -> int:
    cols = ("category_code", "category_name", "privileges",
            "basic_experience", "related_modules")
    placeholders = ", ".join(["?"] * len(cols))
    sql = f"INSERT OR REPLACE INTO part66_categories ({', '.join(cols)}) VALUES ({placeholders})"
    n = 0
    for row in load_jsonl(path):
        conn.execute(sql, tuple(row.get(c) for c in cols))
        n += 1
    return n


def insert_part66_modules(conn: sqlite3.Connection, path: Path) -> int:
    cols = ("module_number", "module_name", "description", "required_for")
    placeholders = ", ".join(["?"] * len(cols))
    sql = f"INSERT OR REPLACE INTO part66_modules ({', '.join(cols)}) VALUES ({placeholders})"
    n = 0
    for row in load_jsonl(path):
        conn.execute(sql, tuple(row.get(c) for c in cols))
        n += 1
    return n


def insert_topics(conn: sqlite3.Connection, path: Path) -> int:
    cols = ("topic_slug", "topic_name", "description", "related_parts")
    placeholders = ", ".join(["?"] * len(cols))
    sql = f"INSERT OR REPLACE INTO aviation_topics ({', '.join(cols)}) VALUES ({placeholders})"
    n = 0
    for row in load_jsonl(path):
        conn.execute(sql, tuple(row.get(c) for c in cols))
        n += 1
    return n


def insert_certification_specs(conn: sqlite3.Connection, path: Path) -> int:
    cols = ("cs_code", "cs_name", "description",
            "current_amendment", "issue_date", "pdf_url")
    placeholders = ", ".join(["?"] * len(cols))
    sql = f"INSERT OR REPLACE INTO certification_specs ({', '.join(cols)}) VALUES ({placeholders})"
    n = 0
    for row in load_jsonl(path):
        conn.execute(sql, tuple(row.get(c) for c in cols))
        n += 1
    return n


def stamp_meta(conn: sqlite3.Connection, dataset_version: str, row_counts: dict[str, int]) -> None:
    conn.execute("DELETE FROM meta")
    payload = {
        "build_date": datetime.now(timezone.utc).strftime("%Y-%m-%d"),
        "dataset_version": dataset_version,
        "schema_version": "1",
        "license": "Commission Decision 2011/833/EU (free reuse of European Commission documents)",
        "source_primary": "EASA Document Library — Easy Access Rules + TCDS",
    } | {f"count_{k}": str(v) for k, v in row_counts.items()}
    conn.executemany(
        "INSERT INTO meta (key, value) VALUES (?, ?)",
        list(payload.items()),
    )


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    p.add_argument("--rules", type=Path, required=False, help="Easy Access Rules JSONL")
    p.add_argument("--tcds", type=Path, required=False, help="TCDS JSONL")
    p.add_argument("--part66-categories", type=Path, required=False,
                   dest="part66_categories", help="Part-66 categories seed JSONL")
    p.add_argument("--part66-modules", type=Path, required=False,
                   dest="part66_modules", help="Part-66 modules seed JSONL")
    p.add_argument("--topics", type=Path, required=False, help="Topic index seed JSONL")
    p.add_argument("--cs", type=Path, required=False,
                   help="Certification Specifications (CS-XX) seed JSONL")
    p.add_argument("--out", type=Path, required=True, help="Output SQLite path")
    p.add_argument("--dataset-version", default="v1-poc", help="Stamped into meta")
    args = p.parse_args(argv)

    if args.out.exists():
        args.out.unlink()
    args.out.parent.mkdir(parents=True, exist_ok=True)

    counts: dict[str, int] = {}
    with sqlite3.connect(args.out) as conn:
        conn.execute("PRAGMA journal_mode = WAL")
        apply_schema(conn)
        if args.rules:
            counts["easa_regulations"] = insert_regulations(conn, args.rules)
        if args.tcds:
            counts["type_certificates"] = insert_tcds(conn, args.tcds)
        if args.part66_categories:
            counts["part66_categories"] = insert_part66_categories(conn, args.part66_categories)
        if args.part66_modules:
            counts["part66_modules"] = insert_part66_modules(conn, args.part66_modules)
        if args.topics:
            counts["aviation_topics"] = insert_topics(conn, args.topics)
        if args.cs:
            counts["certification_specs"] = insert_certification_specs(conn, args.cs)
        stamp_meta(conn, args.dataset_version, counts)
        conn.commit()
        # Fold WAL contents back into the main file and drop WAL mode
        # so the shipped SQLite is one self-contained file — iOS bundle
        # resources cannot include the .sqlite-wal/.sqlite-shm sidecars.
        conn.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        conn.execute("PRAGMA journal_mode = DELETE")
        conn.commit()

    # Sweep any stale WAL/SHM sidecars from earlier runs.
    for suffix in ("-wal", "-shm"):
        sidecar = args.out.with_name(args.out.name + suffix)
        if sidecar.exists():
            sidecar.unlink()

    size_mb = args.out.stat().st_size / (1024 * 1024)
    summary = " · ".join(f"{k}={v}" for k, v in counts.items())
    print(f"wrote {args.out} ({size_mb:.2f} MB) — {summary}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
