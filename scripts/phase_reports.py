#!/usr/bin/env python3
"""Generate one report per build phase from docs/requirements-matrix.md (the single source of truth).

Writes docs/phases/phase-01.md ... phase-10.md and docs/phases/README.md (overview).
Re-run after every matrix change:  python3 scripts/phase_reports.py
"""
import re
from collections import Counter
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MATRIX = ROOT / "docs" / "requirements-matrix.md"
OUT = ROOT / "docs" / "phases"

PHASES = {
    1: "Cloud foundation + CI", 2: "Hybrid VPN + AI", 3: "HA, backup, DR",
    4: "Hardening & compliance", 5: "Virtualization & servers", 6: "Nexus fabric",
    7: "Firewalls & Zero Trust", 8: "Migrations & cutovers", 9: "Productize as toolkit",
    10: "Docs, demo, teardown",
}
STATUS = {"✅": "Met", "🟠": "Built, not yet tested", "🔵": "Partial", "⬜": "Not started", "➖": "Outside project scope"}


def phases_of(cell: str) -> set[int]:
    cell = cell.replace("–", "-").replace("—", "-")
    if cell.strip().lower() == "all":
        return set(PHASES)
    found = set()
    for part in re.split(r"[,\s]+", cell):
        if re.fullmatch(r"\d+-\d+", part):
            a, b = map(int, part.split("-"))
            found.update(range(a, b + 1))
        elif part.isdigit():
            found.add(int(part))
    return {p for p in found if p in PHASES}


def parse():
    rows, section = [], ""
    for line in MATRIX.read_text(encoding="utf-8").splitlines():
        if line.startswith("## "):
            section = line[3:].strip()
            continue
        if not re.match(r"^\| [A-Z]\d+b? \|", line):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 6:
            continue
        rid, req, deliverable, test, phase, status = cells[0], cells[1], cells[2], cells[3], cells[-2], cells[-1]
        rows.append(dict(id=rid, req=req, deliverable=deliverable, test=test, phase=phase,
                         phases=phases_of(phase), status=status, section=section))
    return rows


def main():
    rows = parse()
    OUT.mkdir(parents=True, exist_ok=True)
    overview = [f"# Phase reports\n", f"Generated {date.today()} from `docs/requirements-matrix.md` "
                "by `scripts/phase_reports.py`. Do not edit by hand; edit the matrix and re-run.\n",
                "| Phase | Name | Rows | Met | Partial | Built, untested | Not started |", "|---|---|---|---|---|---|---|"]
    for n, name in PHASES.items():
        own = [r for r in rows if n in r["phases"] and r["phase"].lower() != "all"]
        shared = [r for r in rows if r["phase"].lower() == "all"]
        c = Counter(r["status"] for r in own)
        met = c["✅"]
        lines = [f"# Phase {n}: {name}\n",
                 f"Generated {date.today()} from `docs/requirements-matrix.md`. "
                 f"**{len(own)} requirement rows: {met} met, {c['🔵']} partial, {c['🟠']} built but untested, "
                 f"{c['⬜']} not started.**\n",
                 "| ID | Requirement | Deliverable | Acceptance test / evidence | Status |",
                 "|---|---|---|---|---|"]
        for r in own:
            lines.append(f"| {r['id']} | {r['req']} | {r['deliverable']} | {r['test']} | {r['status']} {STATUS.get(r['status'], '')} |")
        if not own:
            lines.append("| — | No rows assigned to this phase alone | | | |")
        if shared:
            lines += ["\n## Cross-cutting rows (apply to every phase)\n",
                      "| ID | Requirement | Status |", "|---|---|---|"]
            lines += [f"| {r['id']} | {r['req']} | {r['status']} |" for r in shared]
        (OUT / f"phase-{n:02d}.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
        overview.append(f"| [{n}](phase-{n:02d}.md) | {name} | {len(own)} | {met} | {c['🔵']} | {c['🟠']} | {c['⬜']} |")
    total = Counter(r["status"] for r in rows)
    overview.append(f"\nWhole matrix: {len(rows)} rows: {total['✅']} met, {total['🔵']} partial, "
                    f"{total['🟠']} built but untested, {total['⬜']} not started. "
                    "Rows shared by several phases are counted in each of them.")
    (OUT / "README.md").write_text("\n".join(overview) + "\n", encoding="utf-8")
    print("\n".join(overview[2:]))


if __name__ == "__main__":
    main()
