# Phase 9: Productize as toolkit

Generated 2026-12-17 from `docs/requirements-matrix.md`. **9 requirement rows: 2 met, 6 partial, 0 built but untested, 1 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R9 | Implementation plans, MOPs, rollback, documentation | See D1–D4 | Per-row tests | 🔵 Partial |
| R10 | Work with SE, Security, PMO, customers, Global Ops | See P1–P4 | Per-row tests | 🔵 Partial |
| R11 | Automation & standardization | See A1–A5 | Per-row tests | 🔵 Partial |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. | 🔵 Partial |
| M5 | Complex deployments | Full hybrid stack rebuilt from code in one run | Teardown → rebuild time recorded | ⬜ Not started |
| D4 | Documentation | README, architecture brief, runbook, topology, deck | Reviewed and current | 🔵 Partial |
| A1 | Terraform | aws, azure, vpn, ai stacks → reusable modules + remote state | `terraform validate` in CI; module used twice | 🔵 Partial |
| A5 | Standardization / IaC | Naming + tagging standard, CI gate on every change | CI green; tag policy enforced **2026-12-16 tag audit** (`evidence/A5/tag-audit-*.txt`): Azure 20 of 24 resources carry Project + ManagedBy; misses callops-nic, callops-law and both guest-config extensions → tags added in Terraform. AWS: 32 tagged resources; 2 EC2 instance ARNs without Project — both already terminated (describe-instances returns nothing; tagging API keeps them briefly), but ASG launches do skip provider default_tags → Project/ManagedBy now propagated from the ASG + launch template. **Applied 14:17:** callops-nic, guest-config extension and callops-law tagged (tag-only plans, 0 add/0 destroy); pve01 extension tagged on next proxmox_up. **Re-audit PASS 2026-12-17 09:27 (`scripts/tag_audit.sh`, `evidence/A5/tag-audit-20261217-092719.txt`):** Azure 25 of 25 resources carry Project + ManagedBy (a managed run-command record on pve01 is listed but not counted: it is a command log, not infrastructure); AWS 35 tagged, 0 live EC2/EBS/VPC resources without Project. CI gate: terraform fmt/validate + Checkov on every push (`.github/workflows/ci.yml`). | ✅ Met |
| P2 | PMO | Project plan with milestones, status report, RACI | Documents in `docs/`. **PASS 2026-12-16:** `docs/project-plan.md` (milestones), `docs/pmo/status-report-2026-12-16.md`, `docs/pmo/raci.md` | ✅ Met |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | ✅ |
