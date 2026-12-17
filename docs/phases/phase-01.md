# Phase 1: Cloud foundation + CI

Generated 2026-12-16 from `docs/requirements-matrix.md`. **14 requirement rows: 8 met, 6 partial, 0 built but untested, 0 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R4 | AWS, Azure, hybrid connectivity | See C1–C4 | Per-row tests | 🔵 Partial |
| R11 | Automation & standardization | See A1–A5 | Per-row tests | 🔵 Partial |
| S2 | Linux servers | Ubuntu 22.04 + Amazon Linux 2023 deployed and managed | Already running on Azure and EC2; Ansible inventory reaches all Linux hosts. **PASS 2026-12-16:** Ansible runs on both hosts (SSM / run-command, no SSH) (`evidence/A2/ansible-cis-20261216-080510.txt`) | ✅ Met |
| C1 | AWS | VPC, public and private subnets, EC2, IAM role + SSM, IMDSv2 (Terraform) | Smoke test PASS; SSM session works; no port 22 open | ✅ Met |
| C2 | Azure | VNet, NSG, VM via cloud-init (Terraform) | Smoke test PASS | ✅ Met |
| C5 | Cloud networking | Route tables, propagation, SG/NSG, private subnets, NAT design | Route table exports + traffic tests **2026-12-16 route export** (`evidence/C5/routes-20261216-*.txt`): AWS lab VPC 10.20.0.0/16 = 1 public RT (0.0.0.0/0 → IGW) + unused main RT; Azure callops-vm effective routes = VnetLocal 10.30.0.0/16 + Internet default. No VPN-learned routes on either side (VPN gateways not deployed right now), no private subnet/NAT yet. Remaining: private subnet + NAT, re-export with VPN up. | 🔵 Partial |
| Z1 | Zero Trust | No implicit trust: identity-based access, micro-segmentation, no public admin ports | nmap from internet shows only app port to admin IP; no SSH/RDP open **2026-12-16 external nmap (TCP 1–10000) of AWS callops-app 32.198.33.19:** 9,999 ports filtered, only 8000/tcp open; its SG sg-04e3d23a47be4cb43 allows 8000 only from the admin /32; no SSH/RDP exposed (`evidence/K2/nmap-20261216-1337*.txt`). **Azure callops-vm 52.188.149.200 (13:57):** 1,029 ports scanned, only 8000/tcp open; NSG rule allow-app-from-my-ip = 8000 from admin /32 (`evidence/K2/nmap-azure-20261216-1357*.txt`). Decision 2026-12-16: RDP rule on callops-dc-nsg removed (`security_rule = []`); admin via run-command only. Applied 14:20; external nmap of DCHOST01 20.51.183.89 at 14:21: 22, 3389, 5985, 5986, 8000 all filtered (`evidence/K2/nmap-dchost-20261216-1421*.txt`). All 3 public hosts: no SSH/RDP/WinRM reachable; app port only to admin /32. | ✅ Met |
| Z2 | IAM | Least-privilege IAM role; Entra ID RBAC; MFA on admin accounts | IAM policy review; MFA enforced screenshot. **Azure OpenAI keyless PASS 2026-12-16:** API keys disabled, access by RBAC only (VM managed identity + operator), AI call succeeded with no key (`evidence/K/ai-keyless-20261216-0714.txt`). **MFA PASS 2026-12-16:** MFA enabled 09:33 on the AWS root and Microsoft admin accounts; AWS Config rule `callops-root-account-mfa-enabled` NON_COMPLIANT at 08:58 → COMPLIANT at 10:15 (`evidence/K/compliance-20261216-085853.txt` → `compliance-20261216-101521.txt`) | ✅ Met |
| Z3 | Segmentation | SG/NSG + VLAN + firewall zones | Covered by F3 + SG/NSG tests | 🔵 Partial |
| H5 | Monitoring | Prometheus/Grafana (app metrics) + Azure Monitor metric alert on Traffic Manager endpoint health (severity 1, action group `callops-ops`) | Alert fires when the primary goes down. **PASS 2026-12-16:** `callops-primary-endpoint-down` fired 4 min 50 s after the AWS outage during the cross-cloud drill (`evidence/H3/crosscloud-failover-20261216-062317.txt`) | ✅ Met |
| A1 | Terraform | aws, azure, vpn, ai stacks → reusable modules + remote state | `terraform validate` in CI; module used twice | 🔵 Partial |
| A4 | Python | SKU picker, smoke test, AI app | Already used | ✅ Met |
| A5 | Standardization / IaC | Naming + tagging standard, CI gate on every change | CI green; tag policy enforced **2026-12-16 tag audit** (`evidence/A5/tag-audit-*.txt`): Azure 20 of 24 resources carry Project + ManagedBy; misses callops-nic, callops-law and both guest-config extensions → tags added in Terraform. AWS: 32 tagged resources; 2 EC2 instance ARNs without Project — both already terminated (describe-instances returns nothing; tagging API keeps them briefly), but ASG launches do skip provider default_tags → Project/ManagedBy now propagated from the ASG + launch template. **Applied 14:17:** callops-nic, guest-config extension and callops-law tagged (tag-only plans, 0 add/0 destroy); pve01 extension tagged on next proxmox_up. Re-audit pending. | 🔵 Partial |
| P4 | Global Ops | US ⇄ India shift handoff template, runbook | Template exists; used after cutover. **PASS 2026-12-16:** `docs/handoff-template.md` + `docs/runbook.md`; filled after the phase 8 cutovers in `docs/pmo/handoff-2026-12-16.md` (what ran, open items with owners, do-not-do list) | ✅ Met |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | ✅ |
