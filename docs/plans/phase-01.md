# Implementation plan: Phase 1, Cloud foundation + CI

Scope rows: R4, R11, S2, C1, C2, C5, Z1, Z2, Z3, H5, A1, A4, A5, P4. Code: terraform/aws, terraform/azure, .github/workflows/ci.yml.

## Steps

1. Terraform AWS VPC/EC2 and Azure VNet/VM.
2. App container + smoke test.
3. CI: tests, image, fmt/validate, Checkov/Trivy.

## Risks and mitigations

Cloud cost drift (auto-shutdown 7 PM ET, budget alerts); credentials in git (gitignore, no keys in tfvars).

## Exit tests

CI green; app answers on :8000 in both clouds.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| R4 | AWS, Azure, hybrid connectivity | Per-row tests | 🔵 |
| R11 | Automation & standardization | Per-row tests | 🔵 |
| S2 | Linux servers | Already running on Azure and EC2; Ansible inventory reaches all Linux hosts. | ✅ |
| C1 | AWS | Smoke test PASS; SSM session works; no port 22 open | ✅ |
| C2 | Azure | Smoke test PASS | ✅ |
| C5 | Cloud networking | Route table exports + traffic tests | 🔵 |
| Z1 | Zero Trust | nmap from internet shows only app port to admin IP; no SSH/RDP open | 🔵 |
| Z2 | IAM | IAM policy review; MFA enforced screenshot. | ✅ |
| Z3 | Segmentation | Covered by F3 + SG/NSG tests | 🔵 |
| H5 | Monitoring | Alert fires when the primary goes down. | ✅ |
| A1 | Terraform | `terraform validate` in CI; module used twice | 🔵 |
| A4 | Python | Already used | ✅ |
| A5 | Standardization / IaC | CI green; tag policy enforced | 🔵 |
| P4 | Global Ops | Template exists; used after cutover | 🔵 |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
