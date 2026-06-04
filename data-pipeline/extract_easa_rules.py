#!/usr/bin/env python3
"""
Extract EASA Easy Access Rules sections → JSONL.

Real fetch (Stage 2):
- Downloads EASA's `Easy Access Rules for Continuing Airworthiness`
  publication, which is a single Word OOXML flat-package XML bundled
  inside a zip. One file holds all 8 Parts (M / 145 / 66 / 147 / CAMO /
  CAO / ML / T).
- Caches the zip under `cache/` so repeated runs don't hit EASA.
- Parses the `er:topic` semantic markup (EASA eRules schema 1.0.0).
  Each topic is metadata-only; the body text lives in a Word
  `w:sdt` block joined via the `sdt-id` attribute.
- Classifies topics by `TypeOfContent` into IR (regulation body),
  AMC, or GM, then groups by section_id (e.g. `145.A.50`,
  `M.A.301`, `66.A.20`) so one JSONL row carries body + AMC + GM
  inline — matching the `easa_regulations` schema.

PoC fallback:
- `--source fixture` still reads `fixtures/sample_part145.xml`
  (synthetic — kept for parser tests and offline CI).

Authoritative source:
- EASA Document Library — Easy Access Rules
  https://www.easa.europa.eu/en/document-library/easy-access-rules
- License: Commission Decision 2011/833/EU (free reuse with attribution).

Usage:
    # Real EASA fetch (8 Parts, ~500 IR + 566 AMC + 219 GM):
    python3 extract_easa_rules.py --out data/easa_rules.jsonl

    # Force re-download (bypass cache):
    python3 extract_easa_rules.py --refresh --out data/easa_rules.jsonl

    # Parser smoke test on synthetic fixture:
    python3 extract_easa_rules.py --source fixture --out data/easa_fixture.jsonl
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import zipfile
from collections import defaultdict
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Iterable

from lxml import etree
import requests
from tenacity import retry, stop_after_attempt, wait_exponential


# EASA publications we ingest. Each yields a zip containing one Word
# OOXML XML file with the same `er:topic` semantic markup. Adding a
# new publication is a matter of dropping another entry here.
PUBLICATIONS = {
    "continuing-airworthiness": {
        "url": "https://www.easa.europa.eu/en/downloads/136699/en",
        "cache_name": "continuing-airworthiness.zip",
        "regulation_root": "EU 1321/2014",
    },
    "initial-airworthiness": {
        "url": "https://www.easa.europa.eu/en/downloads/136660/en",
        "cache_name": "initial-airworthiness.zip",
        "regulation_root": "EU 748/2012",
    },
}

NS = {
    "er": "http://www.easa.europa.eu/erules-export",
    "w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
    "pkg": "http://schemas.microsoft.com/office/2006/xmlPackage",
}

# Recognised section-id prefixes across all bundled publications. Adding
# a new EASA Part is a matter of dropping another entry here.
PART_PREFIX_MAP = {
    # Continuing Airworthiness (EU 1321/2014)
    "M": "Part-M",
    "ML": "Part-ML",
    "T": "Part-T",
    "145": "Part-145",
    "147": "Part-147",
    "66": "Part-66",
    "CAMO": "Part-CAMO",
    "CAO": "Part-CAO",
    # Initial Airworthiness (EU 748/2012)
    "21": "Part-21",
}

# Section-id pattern: M.A.301, 145.A.50, 66.A.20, CAMO.A.115 …
_PART_TOKEN = "|".join(re.escape(p) for p in sorted(PART_PREFIX_MAP.keys(), key=len, reverse=True))
SECTION_ID_RE = re.compile(rf"\b({_PART_TOKEN})\.([A-Z])\.(\d+)\b")


@dataclass
class EasaRegulationRow:
    """Mirrors easa_regulations columns in schema.sql."""

    id: str
    regulation_root: str
    part_code: str
    subpart: str | None
    section_id: str
    heading: str
    body: str
    citation: str
    amc_text: str | None
    gm_text: str | None
    last_amended: str | None
    amendment_version: str | None
    pdf_url: str | None


@dataclass
class _TopicTexts:
    heading: str = ""
    body: str = ""
    amc_parts: list[str] = field(default_factory=list)
    gm_parts: list[str] = field(default_factory=list)


def _slugify(s: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")


@retry(stop=stop_after_attempt(3), wait=wait_exponential(min=1, max=15))
def _download(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    print(f"  downloading {url} …", file=sys.stderr)
    r = requests.get(url, timeout=120, stream=True)
    r.raise_for_status()
    with dest.open("wb") as fh:
        for chunk in r.iter_content(chunk_size=64 * 1024):
            fh.write(chunk)


def _ensure_publication_xml(pub_key: str, cache_dir: Path, refresh: bool) -> Path:
    """Return the path to the unzipped Easy Access Rules XML for a given
    publication (`continuing-airworthiness` or `initial-airworthiness`).

    Downloads the zip if missing (or if --refresh), extracts to
    `cache/extracted/<pub_key>/`, returns the single .xml inside.
    """
    if pub_key not in PUBLICATIONS:
        raise ValueError(f"unknown publication: {pub_key}")
    pub = PUBLICATIONS[pub_key]
    zip_path = cache_dir / pub["cache_name"]
    extracted_dir = cache_dir / "extracted" / pub_key

    if refresh and zip_path.exists():
        zip_path.unlink()
    if not zip_path.exists():
        _download(pub["url"], zip_path)
    else:
        print(f"  using cached {zip_path}", file=sys.stderr)

    extracted_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path) as zf:
        zf.extractall(extracted_dir)

    xmls = sorted(extracted_dir.glob("*.xml"))
    if not xmls:
        raise RuntimeError(f"no .xml found in {zip_path}")
    if len(xmls) > 1:
        print(f"  warning: multiple XMLs in zip, using {xmls[0].name}", file=sys.stderr)
    return xmls[0]


def _text_for_sdt(sdt_elem) -> str:
    """Join all w:t runs inside a w:sdt block, preserving paragraph breaks."""
    paragraphs: list[str] = []
    for p in sdt_elem.iter(f"{{{NS['w']}}}p"):
        runs = p.findall(f".//{{{NS['w']}}}t")
        if runs:
            paragraphs.append("".join(t.text or "" for t in runs).strip())
    text = "\n".join(p for p in paragraphs if p)
    return re.sub(r"[ \t]+", " ", text).strip()


def _build_sdt_index(root) -> dict[str, object]:
    """Map sdt-id (string) → the w:sdt element that holds its content."""
    index: dict[str, object] = {}
    for sdt in root.iter(f"{{{NS['w']}}}sdt"):
        # w:sdtPr/w:id/@w:val
        id_el = sdt.find(f".//{{{NS['w']}}}sdtPr/{{{NS['w']}}}id")
        if id_el is None:
            continue
        sid = id_el.get(f"{{{NS['w']}}}val")
        if sid:
            index[sid] = sdt
    return index


def _classify(type_of_content: str) -> str:
    """Map EASA TypeOfContent attribute to IR / AMC / GM / OTHER.

    Check AMC/GM before IR — EASA uses values like
    "AMC to IR (Acceptable means of compliance to implementing rule);"
    which contain the substring "implementing rule" and would otherwise
    be misclassified as IR. The Initial Airworthiness publication also
    uses "DR (Delegated rule)" which we treat as IR (it's regulatory
    text setting environmental protection requirements alongside the
    Part-21 IR clauses).
    """
    t = (type_of_content or "").lower()
    if "amc" in t or "acceptable means" in t:
        return "AMC"
    if "gm" in t or "guidance material" in t:
        return "GM"
    if "implementing rule" in t or t.startswith("ir "):
        return "IR"
    if "delegated rule" in t or t.startswith("dr "):
        return "IR"
    return "OTHER"


def _parse_section_id(title: str) -> tuple[str, str] | None:
    """Return (section_id, part_code) parsed from a topic title, or None."""
    if not title:
        return None
    m = SECTION_ID_RE.search(title)
    if not m:
        return None
    prefix, _subpart_letter, _section_num = m.groups()
    return m.group(0), PART_PREFIX_MAP[prefix]


def _strip_section_id_from_heading(title: str, section_id: str) -> str:
    """For IR titles like '145.A.50 Certification of maintenance', drop the
    leading section_id so the stored heading is just the descriptive text."""
    title = title.strip()
    # Some IRs prefix the AMC/GM marker (e.g. 'AMC 145.A.50 ...'). For an
    # IR title the section_id sits at the front; strip just that token.
    stripped = re.sub(rf"^{re.escape(section_id)}\s*", "", title).strip()
    return stripped or title


# ----------------------------------------------------------------------
# Real EASA parser
# ----------------------------------------------------------------------


def parse_easa_publication(xml_path: Path,
                            regulation_root: str) -> Iterable[EasaRegulationRow]:
    """Parse an EASA Easy Access Rules XML (works for both the
    Continuing Airworthiness and Initial Airworthiness publications —
    same `er:topic` semantic markup, only the `regulation_root` stamp
    differs).

    Strategy:
      1. Build sdt-id → w:sdt element index for body lookup.
      2. Walk er:topic elements; for each one with a parseable section_id,
         join the matching sdt's text into the right bucket
         (body / amc_parts / gm_parts) based on TypeOfContent.
      3. Emit one EasaRegulationRow per section_id that ended up with
         an IR (regulation body). Sections that only have AMC/GM
         without an IR are skipped — they can't satisfy the
         body NOT NULL schema constraint and are usually orphans.
    """
    tree = etree.parse(str(xml_path))
    root = tree.getroot()
    sdt_index = _build_sdt_index(root)

    # Pull document-level metadata
    doc = root.find(f".//{{{NS['er']}}}document")
    pub_time = doc.get("pub-time") if doc is not None else None
    last_amended = pub_time.split("T")[0] if pub_time else None

    sections: dict[str, _TopicTexts] = defaultdict(_TopicTexts)
    section_part: dict[str, str] = {}

    skipped_no_match = 0
    skipped_no_sdt = 0

    for topic in root.iter(f"{{{NS['er']}}}topic"):
        title = topic.get("source-title", "") or ""
        toc = _classify(topic.get("TypeOfContent", ""))
        if toc == "OTHER":
            continue
        parsed = _parse_section_id(title)
        if parsed is None:
            skipped_no_match += 1
            continue
        section_id, part_code = parsed

        sid_key = topic.get("sdt-id")
        sdt = sdt_index.get(sid_key) if sid_key else None
        if sdt is None:
            skipped_no_sdt += 1
            continue
        text = _text_for_sdt(sdt)
        if not text:
            continue

        bucket = sections[section_id]
        section_part[section_id] = part_code

        if toc == "IR":
            # Multiple IR topics per section_id are rare but possible
            # (e.g. consolidated paragraphs). Concatenate.
            bucket.heading = bucket.heading or _strip_section_id_from_heading(title, section_id)
            bucket.body = (bucket.body + "\n\n" + text).strip() if bucket.body else text
        elif toc == "AMC":
            bucket.amc_parts.append(f"{title}\n{text}".strip())
        elif toc == "GM":
            bucket.gm_parts.append(f"{title}\n{text}".strip())

    if skipped_no_match:
        print(f"  skipped {skipped_no_match} topics with no parseable section_id", file=sys.stderr)
    if skipped_no_sdt:
        print(f"  skipped {skipped_no_sdt} topics whose sdt-id didn't match any w:sdt", file=sys.stderr)

    emitted = 0
    skipped_no_ir = 0
    for section_id, bucket in sorted(sections.items()):
        if not bucket.body:
            skipped_no_ir += 1
            continue
        part_code = section_part[section_id]
        # subpart: the middle letter of the section_id (M.A.301 → "A")
        m = SECTION_ID_RE.search(section_id)
        subpart = m.group(2) if m else None
        row_id = f"{_slugify(part_code)}-{_slugify(section_id)}"
        yield EasaRegulationRow(
            id=row_id,
            regulation_root=regulation_root,
            part_code=part_code,
            subpart=subpart,
            section_id=section_id,
            heading=bucket.heading or section_id,
            body=bucket.body,
            citation=f"{part_code} point {section_id}",
            amc_text="\n\n".join(bucket.amc_parts) or None,
            gm_text="\n\n".join(bucket.gm_parts) or None,
            last_amended=last_amended,
            amendment_version=None,
            pdf_url=None,
        )
        emitted += 1

    if skipped_no_ir:
        print(f"  skipped {skipped_no_ir} sections with AMC/GM but no IR body", file=sys.stderr)
    print(f"  emitted {emitted} sections", file=sys.stderr)


# ----------------------------------------------------------------------
# Synthetic-fixture parser (preserved for offline tests)
# ----------------------------------------------------------------------


def parse_fixture(xml_path: Path) -> Iterable[EasaRegulationRow]:
    """Parse the hand-rolled synthetic fixture (Stage 1 PoC)."""
    tree = etree.parse(str(xml_path))
    root = tree.getroot()
    regulation_root = root.attrib.get("regulation_root", "")
    part_code = root.attrib.get("part_code", "")
    amendment_version = root.attrib.get("amendment_version")
    last_amended = root.attrib.get("last_amended")
    pdf_url = root.attrib.get("pdf_url")

    for section in root.findall("section"):
        section_id = section.attrib["section_id"]
        subpart = section.attrib.get("subpart") or None
        heading = (section.findtext("heading") or "").strip()
        body = (section.findtext("body") or "").strip()
        amc = (section.findtext("amc") or "").strip() or None
        gm = (section.findtext("gm") or "").strip() or None
        row_id = f"{_slugify(part_code)}-{_slugify(section_id)}"
        yield EasaRegulationRow(
            id=row_id,
            regulation_root=regulation_root,
            part_code=part_code,
            subpart=subpart,
            section_id=section_id,
            heading=heading,
            body=body,
            citation=f"{part_code} point {section_id}",
            amc_text=amc,
            gm_text=gm,
            last_amended=last_amended,
            amendment_version=amendment_version,
            pdf_url=pdf_url,
        )


# ----------------------------------------------------------------------
# CLI
# ----------------------------------------------------------------------


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    p.add_argument(
        "--source",
        choices=("easa", "fixture"),
        default="easa",
        help="easa: fetch + parse EASA Easy Access Rules publications (default). "
        "fixture: read synthetic fixtures/sample_part145.xml (parser smoke test).",
    )
    p.add_argument(
        "--publications",
        default="continuing-airworthiness,initial-airworthiness",
        help="Comma-separated EASA publications to ingest. Choices: "
        + ", ".join(PUBLICATIONS.keys())
        + ". Defaults to all publications.",
    )
    p.add_argument("--xml", type=Path, help="Override input XML path (bypasses fetch). "
                   "When set, regulation_root is taken from the first --publications entry.")
    p.add_argument("--cache-dir", type=Path, default=Path(__file__).parent / "cache",
                   help="Where to cache downloaded EASA zips (default: data-pipeline/cache)")
    p.add_argument("--refresh", action="store_true",
                   help="Force re-download even if cache exists")
    p.add_argument("--out", type=Path, required=True, help="Output JSONL path")
    args = p.parse_args(argv)

    args.out.parent.mkdir(parents=True, exist_ok=True)
    total = 0

    if args.xml is not None:
        pub_keys = [k.strip() for k in args.publications.split(",") if k.strip()]
        first_pub = pub_keys[0] if pub_keys else "continuing-airworthiness"
        regulation_root = PUBLICATIONS.get(first_pub, {}).get(
            "regulation_root", "EU public sector"
        )
        print(f"parsing {args.xml.name}  (regulation_root={regulation_root})", file=sys.stderr)
        with args.out.open("w", encoding="utf-8") as fh:
            for row in parse_easa_publication(args.xml, regulation_root):
                fh.write(json.dumps(asdict(row), ensure_ascii=False) + "\n")
                total += 1
    elif args.source == "fixture":
        source_path = Path(__file__).parent / "fixtures" / "sample_part145.xml"
        print(f"parsing fixture {source_path.name}", file=sys.stderr)
        with args.out.open("w", encoding="utf-8") as fh:
            for row in parse_fixture(source_path):
                fh.write(json.dumps(asdict(row), ensure_ascii=False) + "\n")
                total += 1
    else:
        pub_keys = [k.strip() for k in args.publications.split(",") if k.strip()]
        unknown = [k for k in pub_keys if k not in PUBLICATIONS]
        if unknown:
            print(f"error: unknown publication(s): {unknown}", file=sys.stderr)
            return 2
        with args.out.open("w", encoding="utf-8") as fh:
            for pub_key in pub_keys:
                xml_path = _ensure_publication_xml(pub_key, args.cache_dir, args.refresh)
                regulation_root = PUBLICATIONS[pub_key]["regulation_root"]
                print(f"parsing {xml_path.name}  (regulation_root={regulation_root})",
                      file=sys.stderr)
                count = 0
                for row in parse_easa_publication(xml_path, regulation_root):
                    fh.write(json.dumps(asdict(row), ensure_ascii=False) + "\n")
                    count += 1
                    total += 1
                print(f"  → {count} rows from {pub_key}", file=sys.stderr)

    print(f"wrote {total} EASA Regulation sections to {args.out}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
