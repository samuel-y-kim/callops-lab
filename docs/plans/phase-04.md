# Implementation plan: Phase 4, Hardening & compliance

Scope rows: R8, R11, S2, Z4, K1, K2, K3, K4, K5, K6, A2. Code: terraform/compliance, ansible hardening, scripts/compliance_report.sh.

## Steps

1. NIST/ISO initiatives + AWS Config rules.
2. Lynis/HardeningKitty baseline.
3. Fix, re-scan, record before→after.

## Risks and mitigations

Hardening locks out admin (keep break-glass, snapshot first); Config evaluation throttling.

## Exit tests

Compliance % up and each remaining finding fixed or in risk register.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| R8 | Hardening, vulnerability remediation, security validation, compliance | Per-row tests (K1 ✅, K5 ✅) | 🔵 |
| R11 | Automation & standardization | Per-row tests | 🔵 |
| S2 | Linux servers | Already running on Azure and EC2; Ansible inventory reaches all Linux hosts. | ✅ |
| Z4 | Hardening | CIS score before vs after. | ✅ |
| K1 | Vulnerability remediation | Findings count before → fixes → after (report). | ✅ |
| K2 | Security validation | Signed checklist per change | ⬜ |
| K3 | NIST | Compliance % screenshot, fixes applied, re-scan. | 🔵 |
| K4 | ISO 27001 | Compliance % + remediation. | 🔵 |
| K5 | SOC 2 | Completed mapping sheet. | ✅ |
| K6 | Compliance evidence | Folder complete | 🔵 |
| A2 | Ansible | Idempotent second run = 0 changes. | ✅ |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
