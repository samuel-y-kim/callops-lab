# Phase 4: Hardening & compliance

Generated 2026-12-16 from `docs/requirements-matrix.md`. **11 requirement rows: 0 met, 2 partial, 0 built but untested, 9 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R8 | Hardening, vulnerability remediation, security validation, compliance | See K1–K6 | Per-row tests | ⬜ Not started |
| R11 | Automation & standardization | See A1–A5 | Per-row tests | 🔵 Partial |
| S2 | Linux servers | Ubuntu 22.04 + Amazon Linux 2023 deployed and managed | Already running on Azure and EC2; Ansible inventory reaches all Linux hosts | 🔵 Partial |
| Z4 | Hardening | CIS Level 1 via Ansible (Linux) and GPO/PowerShell (Windows) | CIS score before vs after | ⬜ Not started |
| K1 | Vulnerability remediation | Trivy (images), Checkov (Terraform), OS scans | Findings count before → fixes → after (report) | ⬜ Not started |
| K2 | Security validation | Post-change validation checklist + external nmap + firewall rule tests | Signed checklist per change | ⬜ Not started |
| K3 | NIST | Azure Policy NIST 800-53 initiative + AWS Config conformance pack | Compliance % screenshot, fixes applied, re-scan | ⬜ Not started |
| K4 | ISO 27001 | Azure Policy ISO 27001 initiative | Compliance % + remediation | ⬜ Not started |
| K5 | SOC 2 | Control mapping: each criterion → lab evidence file | Completed mapping sheet | ⬜ Not started |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete | ⬜ Not started |
| A2 | Ansible | CIS hardening + app deploy playbooks | Idempotent second run = 0 changes | ⬜ Not started |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | 🔵 |
