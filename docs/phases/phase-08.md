# Phase 8: Migrations & cutovers

Generated 2026-12-16 from `docs/requirements-matrix.md`. **11 requirement rows: 0 met, 6 partial, 1 built but untested, 4 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R7 | DC migrations, hardware refresh, cloud migrations, cutovers | See M1–M5 | Per-row tests | ⬜ Not started |
| R9 | Implementation plans, MOPs, rollback, documentation | See D1–D4 | Per-row tests | 🔵 Partial |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. | 🔵 Partial |
| M1 | DC migration | ESXi → Proxmox VM move (OVF export, qm importovf) | VM runs on Proxmox, same app check passes | ⬜ Not started |
| M2 | Hardware refresh | Drain host, migrate VMs, decommission "old" host | Zero app downtime during move (log) | ⬜ Not started |
| M3 | Cloud migration | DC VM → AWS (VM Import / AWS MGN) and Hyper-V VM → Azure (VHD) | Migrated VMs boot and pass smoke test in cloud | ⬜ Not started |
| M4 | Cutovers | Blue/green v1 → v2 behind ALB with MOP | Cutover in window, rollback rehearsed, timings logged **2026-12-16:** built — `terraform/ha/bluegreen.tf` (green ASG + target group, weighted listener) + `scripts/bluegreen_cutover.sh` (runs MOP-002: 100/0 → 90/10 → 0/100 → rollback → roll forward under continuous traffic). Not yet run. | 🟠 Built, not yet tested |
| D2 | MOPs | MOP template + MOPs for VPN build, cutover, migration | Each MOP executed as written. **Written 2026-12-16:** template + MOP-001 VPN build (executed for C3 on 2026-12-15), MOP-002 blue/green cutover, MOP-003 ESXi → Proxmox, each step with its own rollback (`docs/mops/`) | 🔵 Partial |
| D3 | Rollback | Rollback step for every MOP step, at least one rollback actually run | Rollback log. **Rollback run PASS 2026-12-16:** known-bad release 37c1a9c deployed to AWS + Azure by Ansible; health check failed, playbook rolled back automatically to feea544 (downtime 66 s / 70 s) (`evidence/D3/rollback-drill-20261216-081654.txt`); per-step MOP rollbacks in phase 8 | 🔵 Partial |
| P1 | Customer communication | Change notification + post-change report templates, used for M4 | Filled examples. **2026-12-16:** change-notification + post-change-report templates, both filled for the real phase 4 hardening change CHG-20261216-01 (`docs/templates/`); M4 use in phase 8 | 🔵 Partial |
| P4 | Global Ops | US ⇄ India shift handoff template, runbook | Template exists; used after cutover | 🔵 Partial |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | ✅ |
