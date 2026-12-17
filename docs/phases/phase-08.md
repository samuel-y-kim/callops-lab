# Phase 8: Migrations & cutovers

Generated 2026-12-16 from `docs/requirements-matrix.md`. **11 requirement rows: 1 met, 7 partial, 0 built but untested, 3 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R7 | DC migrations, hardware refresh, cloud migrations, cutovers | See M1–M5 | Per-row tests | ⬜ Not started |
| R9 | Implementation plans, MOPs, rollback, documentation | See D1–D4 | Per-row tests | 🔵 Partial |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. | 🔵 Partial |
| M1 | DC migration | ESXi → Proxmox VM move (OVF export, qm importovf) | VM runs on Proxmox, same app check passes **Proxmox half PASS 2026-12-16 20:28:** ESXi VM m1-app (vmx + thin VMDK on the `pve-nfs` datastore, cloned from the golden image) unregistered from esxi01, disk imported straight from the shared NFS datastore into Proxmox VM 501 (virtio, vmbr1 VLAN 10, same IP 192.168.110.70); app check `callops-app-ok` on :8080 answered 15 s after start (`evidence/M1/esxi-move-20261216-202803.txt`). Remaining: the same check **before** the move, on ESXi; guests can't power on in the triple-nested ESXi (see V1). `scripts/esxi_up.sh vm` / `move`. | 🔵 Partial |
| M2 | Hardware refresh | Drain host, migrate VMs, decommission "old" host | Zero app downtime during move (log) | ⬜ Not started |
| M3 | Cloud migration | DC VM → AWS (VM Import / AWS MGN) and Hyper-V VM → Azure (VHD) | Migrated VMs boot and pass smoke test in cloud | ⬜ Not started |
| M4 | Cutovers | Blue/green v1 → v2 behind ALB with MOP | Cutover in window, rollback rehearsed, timings logged **2026-12-16:** built — `terraform/ha/bluegreen.tf` (green ASG + target group, weighted listener) + `scripts/bluegreen_cutover.sh` (runs MOP-002: 100/0 → 90/10 → 0/100 → rollback → roll forward under continuous traffic). Not yet run. **PASS 15:10 (MOP-002):** 672 requests across 5 steps, 0 failed; 90/10 canary 129 blue / 12 green; rollback API 3.8 s, traffic all-blue 16.7 s after the call; window 340 s. First run (14:31) logged 4 failures, traced to the WSL DNS resolver (1–7 s lookups, curl timed out before connecting, nothing reached the ALB); the probe now resolves the ALB once per step. Stack destroyed after the test (`evidence/M4/bluegreen-20261216-151042.txt`). | ✅ Met |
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
