# CallOps Lab: to-do list, week of Dec 17–20, 2026

Generated Thu Dec 17, 2026, 9:45 AM ET from `docs/requirements-matrix.md`. Matrix: **38 of 69 met**, 23 partial, 8 not started
(this list skips the 10 R-rows, which roll up from the rows below). Last week's list closed: M2, M3, M4, N1, N2, N4, N5, V2, S3, K4, Z1, A3, A5, D3, P1, P4.

Legend: 🔵 partial · ⬜ not started · **You** = your decision or approval · **Claude** = I run it on the laptop · ☐ open · ☑ done

## Gate decisions (block most of what's left)

| # | Decision | Unblocks | Who | Done |
|---|---|---|---|---|
| G1 | Push the 7 local commits (d62f00c … c6af2e2) to main | CI run on the week's work, D4 | You | ☐ |
| G2 | Firewall marketplace VMs: FortiGate-VM on AWS + Palo Alto VM-Series on Azure (licence terms, hourly cost; build, test, destroy same day) | F1, F2, F3, F4, C4, N7, N8, Z3, P3, N3 (eBGP), K2 (rule tests) | You | ☐ |
| G3 | Azure active-active VPN gateway for a few hours (a few $/hr) | C3b, C5 (routes with VPN up) | You | ☐ |
| G4 | M5 window: destroy and rebuild the whole hybrid stack from code (~2–3 h) | M5, A1 (proves the modules) | You | ☑ approved 2026-12-18 |
| G5 | V1/M1/D2 nesting limit: accept as documented (guests can't run in triple-nested ESXi) or move ESXi to bare metal / home lab | V1, M1, D2 | You | ☑ accepted as documented (R23), 2026-12-18 |

## Thu Dec 17 (today)

| # | Task | Rows | Who | Time | Done |
|---|---|---|---|---|---|
| 1 | C5 private subnet + NAT traffic test | C5 | Claude | — | ☑ |
| 2 | A5 tag re-audit; D3 live rollback written up; README refreshed | A5, D3, D4 | Claude | — | ☑ |
| 3 | Push to main after G1, check CI green | — | Claude | 10 min | ☐ |
| 4 | Evidence index re-run and committed (other session's `scripts/evidence_index.py`) | K6 | Claude | 15 min | ☐ |
| 5 | Sync the deck (`docs/CallOps_Lab.pptx`) with this week's numbers | D4 | Claude | 30 min | ☐ |
| 6 | K3 NIST: fix the cheap remaining findings, re-scan | K3 | Claude | 45 min | ☐ |
| 7 | A1: shared Terraform module used by two stacks + S3 remote state (state move only after G4 is agreed) | A1 | Claude | 2 h | ☐ |

## Fri Dec 18

| # | Task | Rows | Who | Time | Done |
|---|---|---|---|---|---|
| 8 | C3b: Azure gateway active-active + both AWS tunnels; kill one tunnel, measure failover; destroy | C3b, F4 | Claude (after G3) | 2 h | ☐ |
| 9 | C5: route-table re-export while the VPN is up (same window as #8) | C5 | Claude | 15 min | ☐ |
| 10 | M5: full teardown → rebuild from code, time recorded | M5 | Claude (after G4) | 3 h | ☐ |
| 11 | Firewall design review checklist + security sign-off filled before the build | P3 | Claude | 30 min | ☐ |

## Sat Dec 19 – Sun Dec 20: firewall phase (after G2)

| # | Task | Rows | Who | Time | Done |
|---|---|---|---|---|---|
| 12 | FortiGate-VM: zones, policies, IPS (EICAR test), IPsec to AWS | F1, N8 | Claude | 3 h | ☐ |
| 13 | Palo Alto VM-Series: zones, App-ID allow/deny, threat profile, IPsec to Azure | F2, N8 | Claude | 3 h | ☐ |
| 14 | DC VLAN 10 ↔ 20 deny-by-default: allowed port passes, blocked port logged | F3, Z3 | Claude | 1 h | ☐ |
| 15 | DC ↔ cloud: VLAN 10 VM reaches EC2 + Azure VM by private IP; traceroute via border leaf + firewall; eBGP to firewalls | C4, N7, N3, F4 | Claude | 2 h | ☐ |
| 16 | Post-change validation checklist signed with firewall rule tests | K2 | Claude | 30 min | ☐ |
| 17 | Destroy firewall VMs the same day (cost) | — | Claude | 15 min | ☐ |

## Interview prep (any day)

| # | Task | Who | Time | Done |
|---|---|---|---|---|
| 18 | 30-min deck run-through | You | 30 min | ☐ |
| 19 | 2-minute stories: M4 blue/green with live rollback, M3 migration to both clouds, N5 EVPN fabric | You | 30 min | ☐ |
| 20 | Mock technical interview | You + Claude | 1 h | ☐ |

## All open rows

| Row | Requirement | Done when | Status | Blocked by |
|---|---|---|---|---|
| V1 | VMware | VM from template on VLAN 10 pings gateway; snapshot + revert | 🔵 | G5 |
| M1 | DC migration | same app check before (ESXi) and after (Proxmox) | 🔵 | G5 |
| D2 | MOPs | each MOP executed as written | 🔵 | G5 (MOP-003 ESXi step) |
| C3b | Hybrid redundancy | kill one tunnel, traffic continues, failover timed | ⬜ | G3 |
| C5 | Cloud networking | route exports with VPN up (NAT test ✅) | 🔵 | G3 |
| C4 | Hybrid DC ↔ cloud | DC VLAN 10 VM reaches EC2 + Azure VM by private IP | ⬜ | G2 |
| N3 | BGP | eBGP to firewalls (fabric + cloud ✅) | 🔵 | G2 |
| N7 | DC interconnects | traceroute DC → cloud via border leaf + firewall | ⬜ | G2 |
| N8 | Firewalls / VPNs | F1–F4 | ⬜ | G2 |
| F1 | Fortinet | policy hit counts; IPS blocks test signature | ⬜ | G2 |
| F2 | Palo Alto | App-ID log shows allow/deny | ⬜ | G2 |
| F3 | NGFW segmentation | allowed port passes, blocked port logged | ⬜ | G2 |
| F4 | VPNs | C3 ✅ + C4 | 🔵 | G2 |
| Z3 | Segmentation | F3 + SG/NSG tests | 🔵 | G2 |
| K2 | Security validation | signed checklist per change incl. firewall rule tests | 🔵 | G2 |
| P3 | SE & Security handoffs | filled for C4 / F1–F2 | 🔵 | G2 |
| K3 | NIST | fixes applied, re-scan | 🔵 | — |
| K6 | Compliance evidence | evidence folder complete | 🔵 | — |
| D4 | Documentation | README ✅, deck + topology current | 🔵 | — |
| A1 | Terraform | module used twice + remote state | 🔵 | G4 (state move) |
| M5 | Complex deployments | teardown → rebuild time recorded | ⬜ | G4 |

## Outside the lab

| Item | Next step | Done |
|---|---|---|
| X2 Certifications | Start AWS SAA or AZ-104 | ☐ |
| ConnX technical interview | Deck run-through + mock interview (#18–20) | ☐ |
