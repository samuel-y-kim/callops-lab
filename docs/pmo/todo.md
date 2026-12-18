# CallOps Lab: to-do list, week of Dec 17–20, 2026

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
