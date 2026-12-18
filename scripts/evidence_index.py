#!/usr/bin/env python3
"""Generate docs/evidence-index.md (K6) from docs/requirements-matrix.md and evidence/.

For every met (✅) and partial (🔵) row: the files in evidence/<ROW>/ plus every evidence file the row's text cites.
Re-run after every matrix change:  python3 scripts/evidence_index.py
"""
import re
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MATRIX = ROOT / "docs" / "requirements-matrix.md"
OUT = ROOT / "docs" / "evidence-index.md"

rows = []
for line in MATRIX.read_text(encoding="utf-8").splitlines():
    m = re.match(r"^\| ([A-Z]\d+[a-z]?) \| ([^|]+?) \|(.*)\| (✅|🔵) \|$", line)
    if not m:
        continue
    rid, name, body, status = m.groups()
    files = set()
    d = ROOT / "evidence" / rid
    if d.is_dir():
        files |= {p for p in d.iterdir() if p.is_file()}
    for ref in re.findall(r"`(evidence/[^`\s]+)`", body):
        files |= {p for p in ROOT.glob(ref) if p.is_file()}
    rows.append((rid, name.strip(), status, sorted(p.relative_to(ROOT).as_posix() for p in files)))

met = [r for r in rows if r[2] == "✅"]
repo_only = [r[0] for r in met if not r[3]]
out = [
    "# Evidence index (K6)",
    "",
    f"Every met (✅) and partial (🔵) requirement with the evidence files behind it. Generated {date.today()} from "
    "`docs/requirements-matrix.md` and `evidence/` by `scripts/evidence_index.py`. Do not edit by hand.",
    "",
    f"Met rows: {len(met)}. With a runtime evidence file: {len(met) - len(repo_only)}. Backed by repo deliverables only "
    f"(code/docs/config in git): {len(repo_only)} ({', '.join(repo_only)}).",
    "",
    "| Row | Requirement | Status | Evidence |",
    "|---|---|---|---|",
]
for rid, name, status, files in rows:
    ev = "<br>".join(f"`{f}`" for f in files) if files else "repo deliverable"
    out.append(f"| {rid} | {name} | {status} | {ev} |")
OUT.write_text("\n".join(out) + "\n", encoding="utf-8")
print(f"{OUT.relative_to(ROOT)}: {len(rows)} rows, {len(met)} met")
