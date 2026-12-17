# K3 / K4: triage of the remaining compliance findings

Phase 4 rule: **scan → remediate → accept the rest with a reason → re-scan.** This page closes the loop for the
policy findings still open after the Dec 16 remediation, so every one has a decision.
Source: `evidence/K/compliance-20261217-095333.txt` (Azure Policy NIST SP 800-53 r5 + ISO 27001 on `callops-rg-eastus`,
AWS Config rules mapped to 800-53). Before → after: Azure NIST 14 → 40 compliant states, ISO 12 → 42,
AWS Config 2 → 11 of 13 rules compliant.

## AWS Config (2 of 13 rules open)

| Rule (800-53) | Resource | Decision | Why |
|---|---|---|---|
| ec2-instance-no-public-ip (AC-4, SC-7) | callops-app | Accept (R5) | Lab app is reached directly; only port 8000 from the admin /32 is open, admin via SSM. HA stack (ALB + private targets) is the production pattern |
| ec2-managed-by-ssm (CM-2, CM-8) | — | No finding | INSUFFICIENT_DATA: rule has no EC2 instance in scope when the lab instances are stopped; SSM management is proven (C5 private host, A2) |

## Azure Policy, NIST 800-53 r5 (27 policies, 56 resource states)

| Group | Policies (resources) | Decision | Why / plan |
|---|---|---|---|
| Paid Microsoft services | DDoS Protection (vnet); Azure Firewall routing (vnet); Defender vulnerability assessment, SQL vulnerability findings, JIT access, adaptive network hardening (3 VMs); Azure Backup for dchost + pve01; Site Recovery DR (3 VMs) | Accept, cost | DDoS Standard ≈ $2,900/month, Defender for Servers ≈ $15/VM/month, ASR ≈ $25/VM/month. Compensating: no admin ports open (Z1), run-command admin only, Lynis/CIS scans (Z4), backup + restore proven on the app tier (H2/H3). Azure Firewall routing is replaced by the NGFW phase (F2) |
| Customer-managed keys | Disk CMK (VMs + disks), storage CMK, Recovery Services vault CMK, Azure OpenAI CMK, Log Analytics saved queries in customer storage | Accept (R11, R12, R19) | Platform-managed AES-256 at rest everywhere; CMK needs Key Vault + rotation + access grants per service, out of scope for a lab |
| Encryption at host | 3 VMs | Accept (R13) | Azure refused it for the D8_v4 lab host (R13); disks are encrypted at rest by the platform |
| Storage hardening | restore-staging account `callopsrstyauyf9`: network rules, private link, infrastructure encryption | Accept (R7, R15) | Short-lived restore staging used by the H3 drill from outside the VNet; SAS-scoped, TLS-only. Infrastructure (double) encryption needs the account re-created |
| Azure OpenAI network access | callops-openai | Accept (R8) | Called from both clouds (AWS EC2 has no private path to Azure); keyless Entra auth (no API keys) is the compensating control |
| IP forwarding | dchost, pve01 | Accept, by design | Both are routers: pve01 routes VLAN 10/20 for the DC, dchost carries the Hyper-V guest network |
| NSG findings | "subnets should have an NSG", "internet-facing / non-internet-facing VMs protected by NSG", "all network ports restricted", "management ports closed" | Re-evaluate | Both subnets do have NSGs (`callops-nsg`: only 8000 from the admin /32; `callops-dc-nsg`: no inbound allow rule). These states predate the Z1 change; several are Defender assessments that stay non-compliant without Defender for Servers. Re-scan triggered 2026-12-17 |
| Guest baselines | Linux / Windows compute security baseline, Windows Defender Exploit Guard | Partly fixed, rest accepted | CIS L1 applied by Ansible (Lynis 69 → 75) and Windows CIS GPO (HardeningKitty up); remaining baseline items conflict with Proxmox/Hyper-V host roles |

## Azure Policy, ISO 27001 (3 policies, 7 states)

Same items as above: storage network access (R7/R15), unprotected network endpoints and VM vulnerability
monitoring (Defender, cost). No ISO-only finding is left without a decision.

## Result

Every open finding has a decision: fixed, accepted with a risk-register entry and compensating control, or a stale
evaluation re-triggered. Nothing is left untriaged.
