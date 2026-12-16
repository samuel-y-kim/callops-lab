# SOC 2 control mapping (Trust Services Criteria 2017, rev. 2022) → CallOps Lab evidence

Scope: Security (Common Criteria, mandatory) + Availability + Confidentiality. Processing Integrity and
Privacy are out of scope (the lab processes no customer personal data).
Status: ✅ evidence in repo · 🔵 partial · ⬜ gap (owner + target phase given). Updated 2026-12-16.

| Criterion | What it requires | How CallOps Lab meets it | Evidence | Status |
|---|---|---|---|---|
| CC1.3 | Structures, reporting lines, authority | Roles in BC plan (incident commander, cloud lead, comms) | `docs/bc-plan.md` | ✅ |
| CC2.2 | Internal communication of responsibilities | Runbook + handoff template for SE / Security / Global Ops | `docs/runbook.md`, `docs/handoff-template.md` | ✅ |
| CC3.2 | Risk identification and analysis | Risk register: each accepted scanner finding with impact, compensating control, owner, review date | `docs/risk-register.md` | ✅ |
| CC4.1 | Ongoing evaluations of controls | Checkov + Trivy in every CI run; Azure Policy NIST/ISO + AWS Config rules evaluate continuously | `.github/workflows/ci.yml`, `evidence/K/checkov-*.txt`, `evidence/K/compliance-*.txt` | 🔵 (compliance report pending first run) |
| CC4.2 | Deficiencies communicated and fixed | Scan → fix in code → re-scan (39 → 30 failed); rest accepted with owner | `evidence/K/checkov-20261216-073206.txt` → `-075306.txt`, `docs/risk-register.md` | ✅ |
| CC5.2 | Technology general controls | All infra as code (10 Terraform stacks), PR + CI gate, no console changes | `terraform/`, `.github/workflows/ci.yml` | ✅ |
| CC6.1 | Logical access security | No SSH keys/ports on AWS (SSM only); keyless Azure OpenAI (Entra RBAC, API keys disabled); IMDSv2 | `evidence/K/ai-keyless-20261216-0714.txt`, `terraform/aws/main.tf`, `terraform/ai/main.tf` | ✅ |
| CC6.2 | User registration and authorization | AD DS domain with central accounts; Azure RBAC role assignments in code | `evidence/S1/`, `terraform/ai/main.tf` | 🔵 (joiner/leaver procedure phase 7) |
| CC6.3 | Role-based access, least privilege | Narrow IAM roles (SSM core, backup, flow logs); "OpenAI User" role only | `terraform/*/main.tf` | ✅ |
| CC6.6 | Boundary protection | Security groups/NSGs allow only admin IP + required probes; egress limited to 443/80; default SG closed; WAF on ALB | `terraform/aws/`, `terraform/ha/`, `terraform/failover/` | ✅ |
| CC6.7 | Data in transit/at rest protection | EBS encryption, S3 SSE + TLS-only policies, KMS CMK on backup vault, TLS 1.2 storage; HTTPS listener pending | `terraform/aws/main.tf`, `terraform/backup/main.tf` | 🔵 (ALB HTTPS needs a domain/cert: risk register) |
| CC6.8 | Prevent/detect malicious software | Trivy image scans in CI; CIS baseline; automatic security updates (dnf-automatic / unattended-upgrades) | `evidence/A2/ansible-cis-*.txt`, CI `security` job | ✅ |
| CC7.1 | Detect configuration changes / vulnerabilities | AWS Config recorder + rules; Azure Policy; auditd rules on identity/sudo/ssh files | `terraform/compliance/`, `ansible/cis-baseline.yml` | 🔵 (first report pending) |
| CC7.2 | Monitor system components for anomalies | VPC flow logs (365 d), WAF logs, detailed EC2 metrics, Azure Monitor alert on primary endpoint | `terraform/aws/hardening.tf`, `terraform/failover/alert.tf` | ✅ |
| CC7.3 | Evaluate security events | Alert → SEV levels → BC plan scenarios | `docs/bc-plan.md`, `evidence/H3/crosscloud-failover-*.txt` (alert fired in 4 m 50 s) | ✅ |
| CC7.4 | Incident response | BC plan with recovery order, comms, 6 tested scenarios | `docs/bc-plan.md` | ✅ |
| CC7.5 | Recovery from incidents | Restore drills: AWS RTO 42 s, Azure 3 m 45 s; cross-cloud failover 35 s | `evidence/H3/` | ✅ |
| CC8.1 | Change management | Git history, CI on every push, Terraform plan before apply, MOPs with rollback (phase 8), Ansible deploy with automatic rollback | `ansible/deploy-app.yml`, `evidence/A2/ansible-deploy-*.txt` | 🔵 (MOP template phase 8) |
| CC9.1 | Business disruption risk mitigation | Multi-cloud active/standby, daily backups both clouds | `docs/bc-plan.md`, `terraform/backup/` | ✅ |
| CC9.2 | Vendor / third-party risk | Cloud providers' own SOC 2 reports relied on (carve-out) | Provider attestation (AWS Artifact, Microsoft Service Trust Portal) | 🔵 (record of review) |
| A1.1 | Capacity management | Capacity / sizing sheet (phase 5 S4); quota increases tracked | `docs/phases/phase-05.md` | ⬜ phase 5 |
| A1.2 | Backup, recovery infrastructure | AWS Backup + Azure Recovery Services, 7-day retention, on-demand jobs verified | `evidence/H2/backup-ondemand-*.txt` | ✅ |
| A1.3 | Recovery plan testing | Restore and failover drills with measured RTO | `evidence/H1/`, `evidence/H3/`, `evidence/N6/` | ✅ |
| C1.1 | Identify and protect confidential info | Secrets never in git (tfvars/tfstate ignored, keyless AI, generated admin password in state only) | `.gitignore`, `terraform/onprem/main.tf` | 🔵 (state should move to an encrypted remote backend) |
| C1.2 | Dispose of confidential info | Lab teardown with `terraform destroy`; S3 lifecycle expiry; Azure soft delete 14 d | `terraform/compliance/main.tf`, `terraform/ha/main.tf` | ✅ |

**Summary:** 25 criteria mapped: 16 ✅, 8 🔵, 1 ⬜. Gaps carried as tasks in `docs/requirements-matrix.md`.
