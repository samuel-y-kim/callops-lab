# Phase 7: Firewalls & Zero Trust

Generated 2026-12-17 from `docs/requirements-matrix.md`. **16 requirement rows: 3 met, 6 partial, 0 built but untested, 7 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R4 | AWS, Azure, hybrid connectivity | See C1–C4 | Per-row tests | 🔵 Partial |
| R5 | NGFW, VPNs, segmentation, Zero Trust | See F1–F4, Z1–Z4 | Per-row tests (Z2 ✅, Z4 ✅) | 🔵 Partial |
| C3b | Hybrid redundancy | **Both** AWS tunnels in use + Azure gateway **active-active** | Kill one tunnel → traffic continues; failover time measured | ⬜ Not started |
| C4 | Hybrid: DC ↔ cloud | FortiGate ⇄ AWS, Palo Alto ⇄ Azure, IPsec + BGP | VM on DC VLAN 10 reaches EC2 and the Azure VM by private IP | ⬜ Not started |
| N7 | DC interconnects | Border leaf → NGFW → IPsec/BGP to both clouds | Traceroute DC → cloud via border leaf + firewall | ⬜ Not started |
| N8 | Firewalls / VPNs | See F1–F4 | Per-row tests | ⬜ Not started |
| F1 | Fortinet | FortiGate-VM: zones, policies, IPS, IPsec to AWS | Policy hit counts; IPS blocks test signature (EICAR / test URL) | ⬜ Not started |
| F2 | Palo Alto | VM-Series: zones, App-ID, threat profile, IPsec to Azure | App-ID log shows app-based allow/deny | ⬜ Not started |
| F3 | NGFW segmentation | VLAN 10 ↔ 20 deny-by-default, only required ports allowed | Allowed port passes, disallowed port blocked and logged | ⬜ Not started |
| F4 | VPNs | Cloud ↔ cloud + DC ↔ cloud IPsec | See C3 (✅), C4 | 🔵 Partial |
| Z1 | Zero Trust | No implicit trust: identity-based access, micro-segmentation, no public admin ports | nmap from internet shows only app port to admin IP; no SSH/RDP open **2026-12-16 external nmap (TCP 1–10000) of AWS callops-app 32.198.33.19:** 9,999 ports filtered, only 8000/tcp open; its SG sg-04e3d23a47be4cb43 allows 8000 only from the admin /32; no SSH/RDP exposed (`evidence/K2/nmap-20261216-1337*.txt`). **Azure callops-vm 52.188.149.200 (13:57):** 1,029 ports scanned, only 8000/tcp open; NSG rule allow-app-from-my-ip = 8000 from admin /32 (`evidence/K2/nmap-azure-20261216-1357*.txt`). Decision 2026-12-16: RDP rule on callops-dc-nsg removed (`security_rule = []`); admin via run-command only. Applied 14:20; external nmap of DCHOST01 20.51.183.89 at 14:21: 22, 3389, 5985, 5986, 8000 all filtered (`evidence/K2/nmap-dchost-20261216-1421*.txt`). All 3 public hosts: no SSH/RDP/WinRM reachable; app port only to admin /32. | ✅ Met |
| Z2 | IAM | Least-privilege IAM role; Entra ID RBAC; MFA on admin accounts | IAM policy review; MFA enforced screenshot. **Azure OpenAI keyless PASS 2026-12-16:** API keys disabled, access by RBAC only (VM managed identity + operator), AI call succeeded with no key (`evidence/K/ai-keyless-20261216-0714.txt`). **MFA PASS 2026-12-16:** MFA enabled 09:33 on the AWS root and Microsoft admin accounts; AWS Config rule `callops-root-account-mfa-enabled` NON_COMPLIANT at 08:58 → COMPLIANT at 10:15 (`evidence/K/compliance-20261216-085853.txt` → `compliance-20261216-101521.txt`) | ✅ Met |
| Z3 | Segmentation | SG/NSG + VLAN + firewall zones | Covered by F3 + SG/NSG tests | 🔵 Partial |
| K2 | Security validation | Post-change validation checklist + external nmap + firewall rule tests | Signed checklist per change **2026-12-16 external nmap (TCP 1–10000) of AWS callops-app 32.198.33.19:** 9,999 ports filtered, only 8000/tcp open; its SG sg-04e3d23a47be4cb43 allows 8000 only from the admin /32; no SSH/RDP exposed (`evidence/K2/nmap-20261216-1337*.txt`). **Azure callops-vm 52.188.149.200 (13:57):** 1,029 ports scanned, only 8000/tcp open; NSG rule allow-app-from-my-ip = 8000 from admin /32 (`evidence/K2/nmap-azure-20261216-1357*.txt`). Open item: DCHOST01 NSG allows RDP 3389 from admin /32 (onprem/main.tf). | 🔵 Partial |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. **PASS 2026-12-17:** re-generated (`scripts/evidence_index.py`): all 38 met rows indexed, 27 with a runtime evidence file in `evidence/<ID>/`, 11 backed by repo deliverables (plans, templates, docs); all 101 evidence paths cited in the matrix and index exist (0 broken). | ✅ Met |
| P3 | SE & Security handoffs | Design review checklist, security sign-off form | Filled for C4 / F1–F2. **2026-12-16:** design-review checklist + security sign-off form written (`docs/templates/`); filled when C4 / F1–F2 are built in phase 7. **2026-12-17:** both filled **before** the build for the firewall design CHG-20261219-01 (`docs/reviews/phase7-firewall-design-review.md`): addressing, ASNs, BGP policy against asymmetric paths, capacity on pve01, cost, and 3 conditions (firewall images/licences incl. the FortiGate permanent-trial crypto limit, a static public IP for outbound IPsec, shared window with C3b); security sign-off planned controls, test rows signed with K2 evidence. Remaining: decision + sign-off after the build. | 🔵 Partial |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | ✅ |
