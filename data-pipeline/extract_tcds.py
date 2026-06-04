#!/usr/bin/env python3
"""
Extract EASA TCDS seed → JSONL.

PoC scope (Stage 1):
- Reads `tcds_seed.jsonl` (hand-curated EASA Type Certificate Data
  Sheets), validates each row, dedups by `tcds_number`, writes to
  `--out` (also JSONL).
- The real "fetch from EASA TCDS catalog" path is deferred; EASA's
  catalog is browsable but not behind a clean machine-readable feed.
  Hand-curation is the realistic source for Stage 1 — same approach
  as the US Aero Snap TCDS pipeline.

CI guard:
- Refuses to write duplicate `tcds_number` rows (raises on conflict).
- Refuses to write rows with empty required fields.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Iterable

REQUIRED_FIELDS = ("tcds_number", "category", "manufacturer", "models")


def load_seed(path: Path) -> Iterable[dict]:
    seen: set[str] = set()
    with path.open(encoding="utf-8") as fh:
        for lineno, raw in enumerate(fh, 1):
            raw = raw.strip()
            if not raw or raw.startswith("//"):
                continue
            try:
                row = json.loads(raw)
            except json.JSONDecodeError as e:
                raise SystemExit(f"{path}:{lineno}: invalid JSON — {e}") from e
            for f in REQUIRED_FIELDS:
                if not row.get(f):
                    raise SystemExit(f"{path}:{lineno}: missing required field {f!r}")
            tcds = row["tcds_number"]
            if tcds in seen:
                raise SystemExit(f"{path}:{lineno}: duplicate tcds_number {tcds!r}")
            seen.add(tcds)
            yield row


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    p.add_argument(
        "--seed",
        type=Path,
        default=Path(__file__).parent / "tcds_seed.jsonl",
        help="Input seed JSONL (default: ./tcds_seed.jsonl)",
    )
    p.add_argument("--out", type=Path, required=True, help="Output JSONL path")
    args = p.parse_args(argv)

    args.out.parent.mkdir(parents=True, exist_ok=True)
    n = 0
    with args.out.open("w", encoding="utf-8") as fh:
        for row in load_seed(args.seed):
            fh.write(json.dumps(row, ensure_ascii=False) + "\n")
            n += 1
    print(f"wrote {n} TCDS rows to {args.out}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
