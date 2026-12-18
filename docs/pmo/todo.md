# CallOps Lab: to-do list (single list: open items first, everything done below)

Updated Fri Dec 18, 2026, 2:25 AM ET from `docs/requirements-matrix.md`. Matrix: **69 of 69 met** (was 38 on Dec 17, 9:45 AM).
Lab limits are accepted and documented in `docs/risk-register.md` (R23 nested ESXi guests, R25 one-arm Palo Alto).
All lab work on this list is done; only interview prep and items outside the lab remain.

Legend: **You** = your decision or approval · **Claude** = I run it on the laptop · ☐ open · ☑ done

## Gate decisions

| # | Decision | Unblocks | Who | Done |
|---|---|---|---|---|
| G1 | Push the local commits to main | CI run on the week's work, D4 | You | ☑ pushed 2026-12-17 (67b3a71), latest main a5d024c |
| G2 | Firewall marketplace VMs: FortiGate-VM + Palo Alto VM-Series (terms, hourly cost; build, test, destroy same day) | F1–F4, C4, N7, N8, Z3, P3, N3, K2 | You | ☑ terms accepted by Sam 2026-12-17; built, tested, destroyed 2026-12-18 |
| G3 | Azure active-active VPN gateway for a few hours | C3b, C5 | You | ☑ run and destroyed 2026-12-17 |
| G4 | M5 window: destroy and rebuild the whole hybrid stack from code | M5, A1 | You | ☑ approved 2026-12-18 |
| G5 | V1/M1/D2 nesting limit: accept as documented or move ESXi to bare metal | V1, M1, D2 | You | ☑ accepted as documented (R23), 2026-12-18 |

## Lab tasks (all done)

| # | Task | Rows | Done |
|---|---|---|---|
| 1 | C5 private subnet + NAT traffic test | C5 | ☑ |
| 2 | A5 tag re-audit; D3 live rollback written up; README refreshed | A5, D3, D4 | ☑ |
| 3 | Push to main, CI green | — | ☑ |
| 4 | Evidence index re-run and committed | K6 | ☑ |
| 5 | Deck synced with the week's numbers (69/69, firewalls green, slide 3 topology) | D4 | ☑ |
| 6 | K3 NIST: cheap findings fixed, re-scan | K3 | ☑ |
| 7 | A1: shared Terraform module used by two stacks + S3 remote state | A1 | ☑ |
| 8 | C3b: active-active VPN, 4 tunnels; tunnel loss 0 drops, instance loss ~3 s | C3b, F4 | ☑ |
| 9 | C5: route re-export with the VPN up | C5 | ☑ |
| 10 | M5: teardown 16 min → rebuild ~94 min from code | M5 | ☑ |
| 11 | Firewall design review + security sign-off (filled before the build, signed after tests) | P3 | ☑ |
| 12 | FortiGate-VM: zones, policies, AV/IPS (EICAR blocked), IPsec + BGP to AWS | F1, N8 | ☑ |
| 13 | Palo Alto VM-Series: zones, App-ID, threat (EICAR blocked), IPsec + BGP to FortiGate | F2, N8 | ☑ |
| 14 | VLAN 10 ↔ 20 through the edge firewall: denied + logged (VRF split) | F3, Z3 | ☑ |
| 15 | DC ↔ cloud by private IP via border leaf + edge; eBGP to the edge | C4, N7, N3, F4 | ☑ |
| 16 | Post-change validation checklists signed with firewall rule tests | K2 | ☑ |
| 17 | Firewall VMs destroyed the same night (33 resources) | — | ☑ |
| 18 | Phase sign-offs 1–9 recorded | R1 | ☑ |

## Interview prep

| # | Task | Who | Time | Done |
|---|---|---|---|---|
| 19 | 30-min deck run-through | You | 30 min | ☐ |
| 20 | 2-minute stories: firewalls (3 real bugs fixed), M4 blue/green with live rollback, M3 migration to both clouds, N5 EVPN fabric | You | 30 min | ☐ |
| 21 | Mock technical interview | You + Claude | 1 h | ☐ |

## Outside the lab

| Item | Next step | Done |
|---|---|---|
| Stop lab VMs | `az vm deallocate` pve01 + dchost (or the 7 PM auto-shutdown) | ☐ |
| LinkedIn post | Make the repo public, then post Option A or B from `docs/outreach/linkedin-post.md` | ☐ |
| X2 Certifications | Start AWS SAA or AZ-104 | ☐ |
| ConnX technical interview | Deck run-through + mock interview (#19–21) | ☐ |

## Follow-ups (not required rows)

| Item | Source |
|---|---|
| Mgmt-VLAN test host h3 cannot reach its own gateway after the VRF move | F3 note |
| CIS role on edge1 | CHG-20261217-02 condition |
| Production firewall design: 3-NIC VM-Series behind Gateway Load Balancer; FortiGate HA pair | R25, K2 report |

## Done before this week

### Wed Dec 16 list

| Task | Rows | Done |
|---|---|---|
| Proxmox stages 2–3: clone boots on VLAN 10; ZFS snapshot + rollback | V2, S3 | ☑ |
| Compliance re-scan after AWS Config re-checks | K3 | ☑ |
| External nmap of callops-app: only 8000 open, only to admin IP | K2, Z1 | ☑ |
| Evidence index: every met row has evidence | K6 | ☑ |
| Managed identity + guest config for pve01 | K4 | ☑ |
| PowerShell scripts run clean | A3 | ☑ |
| ESXi nested on Proxmox | V1 | ☑ |
| Deck + artifact synced with the numbers | D4 | ☑ |

### Closed from the earlier list (week of Dec 10)

M2, M3, M4, N1, N2, N4, N5, V2, S3, K4, Z1, A3, A5, D3, P1, P4: all ☑.

## Every requirement (69 of 69 met)

Source of truth: `docs/requirements-matrix.md` (evidence per row: `docs/evidence-index.md`).

| Row | Requirement | Phase | Done |
|---|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | All | ☑ |
| R2 | Compute, storage, networking, cloud | All | ☑ |
| R3 | VMware, Proxmox, Hyper-V | 5 | ☑ |
| R4 | AWS, Azure, hybrid connectivity | 1–2, 7 | ☑ |
| R5 | NGFW, VPNs, segmentation, Zero Trust | 7 | ☑ |
| R6 | HA, backup, DR, business continuity | 3 | ☑ |
| R7 | DC migrations, hardware refresh, cloud migrations, cutovers | 8 | ☑ |
| R8 | Hardening, vulnerability remediation, security validation, compliance | 4 | ☑ |
| R9 | Implementation plans, MOPs, rollback, documentation | 8–9 | ☑ |
| R10 | Work with SE, Security, PMO, customers, Global Ops | 9 | ☑ |
| R11 | Automation & standardization | 1, 4, 9 | ☑ |
| V1 | VMware | 5 | ☑ |
| V2 | Proxmox | 5 | ☑ |
| V3 | Hyper-V | 5 | ☑ |
| S1 | Windows servers | 5 | ☑ |
| S2 | Linux servers | 1, 4 | ☑ |
| S3 | Storage | 3, 5 | ☑ |
| S4 | Compute | 5 | ☑ |
| C1 | AWS | 1 | ☑ |
| C2 | Azure | 1 | ☑ |
| C3 | Hybrid: cloud ↔ cloud | 2 | ☑ |
| C3b | Hybrid redundancy | 7 | ☑ |
| C4 | Hybrid: DC ↔ cloud | 7 | ☑ |
| C5 | Cloud networking | 1–3 | ☑ |
| N1 | Cisco Nexus | 6 | ☑ |
| N2 | OSPF | 6 | ☑ |
| N3 | BGP | 2, 6 | ☑ |
| N4 | VLANs | 6 | ☑ |
| N5 | VXLAN / EVPN | 6 | ☑ |
| N6 | Load balancing | 3 | ☑ |
| N7 | DC interconnects | 6–7 | ☑ |
| N8 | Firewalls / VPNs | 7 | ☑ |
| F1 | Fortinet | 7 | ☑ |
| F2 | Palo Alto | 7 | ☑ |
| F3 | NGFW segmentation | 7 | ☑ |
| F4 | VPNs | 2, 7 | ☑ |
| Z1 | Zero Trust | 1, 7 | ☑ |
| Z2 | IAM | 1, 7 | ☑ |
| Z3 | Segmentation | 1, 7 | ☑ |
| Z4 | Hardening | 4 | ☑ |
| H1 | HA | 3 | ☑ |
| H2 | Backup | 3 | ☑ |
| H3 | DR | 3 | ☑ |
| H4 | Business continuity | 3 | ☑ |
| H5 | Monitoring | 1, 3 | ☑ |
| K1 | Vulnerability remediation | 4 | ☑ |
| K2 | Security validation | 4, 7 | ☑ |
| K3 | NIST | 4 | ☑ |
| K4 | ISO 27001 | 4 | ☑ |
| K5 | SOC 2 | 4 | ☑ |
| K6 | Compliance evidence | 4–9 | ☑ |
| M1 | DC migration | 8 | ☑ |
| M2 | Hardware refresh | 8 | ☑ |
| M3 | Cloud migration | 8 | ☑ |
| M4 | Cutovers | 8 | ☑ |
| M5 | Complex deployments | 9 | ☑ |
| D1 | Implementation plans | All | ☑ |
| D2 | MOPs | 8 | ☑ |
| D3 | Rollback | 8 | ☑ |
| D4 | Documentation | 9 | ☑ |
| A1 | Terraform | 1, 9 | ☑ |
| A2 | Ansible | 4 | ☑ |
| A3 | PowerShell | 5 | ☑ |
| A4 | Python | 1 | ☑ |
| A5 | Standardization / IaC | 1, 9 | ☑ |
| P1 | Customer communication | 8 | ☑ |
| P2 | PMO | 9 | ☑ |
| P3 | SE & Security handoffs | 7 | ☑ |
| P4 | Global Ops | 1, 8 | ☑ |
