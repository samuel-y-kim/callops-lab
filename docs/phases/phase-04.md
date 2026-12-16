# Phase 4: Hardening & compliance

Generated 2026-12-16 from `docs/requirements-matrix.md`. **11 requirement rows: 5 met, 4 partial, 0 built but untested, 2 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R8 | Hardening, vulnerability remediation, security validation, compliance | See K1–K6 | Per-row tests (K1 ✅, K5 ✅) | 🔵 Partial |
| R11 | Automation & standardization | See A1–A5 | Per-row tests | 🔵 Partial |
| S2 | Linux servers | Ubuntu 22.04 + Amazon Linux 2023 deployed and managed | Already running on Azure and EC2; Ansible inventory reaches all Linux hosts. **PASS 2026-12-16:** Ansible runs on both hosts (SSM / run-command, no SSH) (`evidence/A2/ansible-cis-20261216-080510.txt`) | ✅ Met |
| Z4 | Hardening | CIS Level 1 via Ansible (Linux) and GPO/PowerShell (Windows) | CIS score before vs after. **Linux PASS 2026-12-16:** CIS L1 subset applied to AL2023 + Ubuntu 22.04 (12 / 11 changes), verified sshd/sysctl/auditd (`evidence/A2/`); **Linux scored scan PASS 2026-12-16:** Lynis hardening index 69 (stock AL2023 reference instance) → 75 (callops-app after CIS baseline); Ubuntu callops-vm 75 (`evidence/Z4/linux-lynis-20261216-092653.txt`); **Windows PASS 2026-12-16:** HardeningKitty CIS WS2022 (479 checks) score before → after a 22-setting CIS L1 GPO: DCHOST01 3.63 → 3.76, SRV01 3.58 → 3.73 (`evidence/Z4/windows-cis-20261216-085812.txt`); domain password policy min age set 0 → 1 day by PowerShell (`evidence/Z4/windows-pwpolicy-*.txt`) | ✅ Met |
| K1 | Vulnerability remediation | Trivy (images), Checkov (Terraform), OS scans | Findings count before → fixes → after (report). **Progress 2026-12-16:** Checkov 39 → 30 → **0 failed (276 passed)**: fixed in code (encryption, KMS, flow logs, egress, lifecycle) or accepted with owner in risk register R1–R18; CI now blocks new findings and fixable CRITICAL CVEs (`evidence/K/checkov-20261216-083218.txt`). **OS scan PASS 2026-12-16:** 0 pending security updates on Amazon Linux 2023 and Ubuntu 22.04, no reboot needed; kept at 0 by dnf-automatic / unattended-upgrades from the CIS playbook (`evidence/K/os-patch-scan-20261216-084229.txt`) | ✅ Met |
| K2 | Security validation | Post-change validation checklist + external nmap + firewall rule tests | Signed checklist per change | ⬜ Not started |
| K3 | NIST | Azure Policy NIST 800-53 initiative + AWS Config conformance pack | Compliance % screenshot, fixes applied, re-scan. **Deployed 2026-12-16:** NIST SP 800-53 r5 initiative assigned to the lab RG (audit) + AWS Config recorder with 13 managed rules mapped to 800-53 controls (`terraform/compliance/`). **Before → after 2026-12-16 (08:58 → 10:15):** Azure 14 → 31 compliant (78 → 64 non-compliant) after Log Analytics, diagnostic settings and guest config; AWS Config 2 → 9 rules COMPLIANT (`evidence/K/compliance-20261216-085853.txt` → `compliance-20261216-101521.txt`). **Remediation 10:37–10:40:** EBS encryption by default on; unused default VPC (172.31.0.0/16, 0 ENIs) deleted (confirmed) to clear default-SG + flow-log findings; `ec2-instance-no-public-ip` on callops-app accepted per risk R5. Re-scan pending | 🔵 Partial |
| K4 | ISO 27001 | Azure Policy ISO 27001 initiative | Compliance % + remediation. **Deployed 2026-12-16:** ISO 27001:2013 initiative assigned to the lab RG (audit) (`terraform/compliance/`). **Before → after 2026-12-16 (08:58 → 10:15):** 12 → 36 compliant, 38 → 13 non-compliant; remaining are pve01 (new VM, no guest config yet), Defender-for-Cloud monitors, storage network access, and DC min password age (fixed 10:19, re-scan pending) | 🔵 Partial |
| K5 | SOC 2 | Control mapping: each criterion → lab evidence file | Completed mapping sheet. **PASS 2026-12-16:** `docs/soc2-map.md`: 25 criteria (CC1–CC9, A1, C1) mapped to evidence files: 16 met, 8 partial, 1 gap, each with owner/phase | ✅ Met |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete | ⬜ Not started |
| A2 | Ansible | CIS hardening + app deploy playbooks | Idempotent second run = 0 changes. **CIS PASS 2026-12-16:** 2nd run changed=0 on both hosts (`evidence/A2/ansible-cis-20261216-080510.txt`); **Deploy PASS 2026-12-16:** feea544 rolled out to AWS + Azure by playbook, health-checked, 2nd run changed=0 (`evidence/A2/ansible-deploy-20261216-081055.txt`) | ✅ Met |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | 🔵 |
