# CallOps Lab: to-do list (one list, all history)

Updated Fri Dec 18, 2026, 2:35 AM ET. Matrix: **69 of 69 met** (21 on Dec 16, 1:30 PM → 38 on Dec 17 → 55 → 61 → 69 on Dec 18).
Lab limits accepted and documented in `docs/risk-register.md`: R23 nested ESXi guests, R25 one-arm Palo Alto.

Legend: ☐ open · ☑ done · **You** = your step · **Claude** = I do it

---

## Open: yours

| # | Task | Who | Time | Done |
|---|---|---|---|---|
| 1 | Stop lab VMs: `az vm deallocate` pve01 + dchost (or the 7 PM auto-stop) | You | 1 min | ☐ |
| 2 | Make the GitHub repo public (already public, checked Dec 18); skim the README as a stranger would | You | 10 min | ☐ |
| 3 | LinkedIn post (Option A or B in `docs/outreach/linkedin-post.md`); don't tag ConnX until after the interview | You | 10 min | ☐ |
| 4 | 30-min deck run-through, out loud, timed | You | 30 min | ☐ |
| 5 | 2-minute stories: firewalls (3 real bugs), blue/green with live rollback, migration to both clouds, EVPN fabric | You | 30 min | ☐ |
| 6 | Mock technical interview | You + Claude | 1 h | ☐ |
| 7 | ConnX technical interview | You | — | ☐ |
| 8 | Start AWS SAA or AZ-104 (X2) | You | — | ☐ |

## Optional follow-ups (not required)

| Item | Source | Done |
|---|---|---|
| Mgmt-VLAN test host h3 can't reach its own gateway after the VRF move | F3 note | ☐ |
| CIS role on edge1 | CHG-20261217-02 condition | ☐ |
| Production firewall design: 3-NIC VM-Series behind Gateway Load Balancer; FortiGate HA pair | R25, K2 report | ☐ |

---

## Done

### Gate decisions (your approvals)

| # | Decision | Done |
|---|---|---|
| G1 | Push laptop commits to main | ☑ Dec 17 (67b3a71) |
| G2 | Firewall marketplace VMs (FortiGate PAYG + Palo Alto Bundle 1) | ☑ terms accepted Dec 17; built, tested, destroyed Dec 18 |
| G3 | Azure active-active VPN gateway | ☑ run and destroyed Dec 17 |
| G4 | Full teardown + rebuild from code closes phase 9 | ☑ Dec 18 |
| G5 | Nested-ESXi limit accepted as documented (R23) | ☑ Dec 18 |
| — | Phase sign-offs 1–9, firewall design review, security sign-off, CHG-20261217-02 | ☑ signed Dec 18 |

### Fri Dec 18 (overnight)

| Task | Rows | Done |
|---|---|---|
| FortiGate-VM: zones, policies, AV (EICAR blocked), IPsec + BGP to AWS (2/2 tunnels) | F1, N8 | ☑ |
| Palo Alto VM-Series (one-arm): App-ID cuts non-HTTP, threat blocks EICAR, IPsec + BGP to FortiGate | F2, N8 | ☑ |
| App ↔ Mgmt VLAN through the edge firewall: denied + logged (VRF split) | F3, Z3 | ☑ |
| 7/7 firewall tests + nmap; post-change checklists signed | K2 | ☑ |
| Firewall VMs destroyed (33 resources) | — | ☑ |
| Evidence index regenerated (C3b row-ID bug fixed): 69 met | K6 | ☑ |
| Deck final: 69/69, slide order, colors, ID legend, topology | D4 | ☑ |
| LinkedIn draft written | — | ☑ |

### Thu Dec 17

| Task | Rows | Done |
|---|---|---|
| Private subnet + NAT traffic test; route re-export with the VPN up | C5 | ☑ |
| Tag re-audit; live rollback written up; README refreshed | A5, D3, D4 | ☑ |
| NIST: cheap findings fixed, re-scan (Azure 14 → 40, AWS 11/13) | K3 | ☑ |
| Shared Terraform module + S3 remote state | A1 | ☑ |
| Active-active VPN: 4 tunnels, tunnel loss 0/386, instance loss ~3 s | C3b, F4 | ☑ |
| Full teardown 16 min → rebuild ~94 min from code, 3 bugs fixed | M5 | ☑ |
| Edge router edge1 (FRR + nftables), eBGP from border leaf; DC → AWS + Azure by private IP | C4, N3, N7, Z3 | ☑ |
| Nexus fabric re-verified after rebuild (OSPF + BGP up) | N1 | ☑ |
| Firewall design review + security sign-off forms | P3 | ☑ |
| Push to main, CI green; deck synced | — | ☑ |

### Wed Dec 16

| Task | Rows | Done |
|---|---|---|
| Proxmox: clone boots on VLAN 10; ZFS snapshot + rollback | V2, S3 | ☑ |
| Compliance report re-run (AWS Config 12/13) | K3 | ☑ |
| External nmap of callops-app: only 8000 open, only to admin IP | K2, Z1 | ☑ |
| Evidence index: every met row has `evidence/<ID>/` | K6 | ☑ |
| Managed identity + guest config for pve01 (ISO findings) | K4 | ☑ |
| PowerShell scripts run clean | A3 | ☑ |
| ESXi 8 nested on Proxmox, NFS datastore | V1, S3 | ☑ |
| Nexus 9300v EVPN-VXLAN fabric up (OSPF, iBGP EVPN, VNI 10010/10020) | N1, N2, N4, N5 | ☑ |
| Blue/green cutover: 0/672 failed, rollback 16.7 s | M4 | ☑ |
| ESXi → Proxmox VM move | M1 | ☑ |
| Admin MFA, CIS hardening (Linux + Windows), RDP closed | Z2, Z4 | ☑ |
| Deck + files page synced | D4 | ☑ |

### Before Dec 16

| Task | Rows | Done |
|---|---|---|
| AWS + Azure foundations from Terraform, CI pipeline | C1, C2, A1 | ☑ |
| Hybrid IPsec + BGP AWS ⇄ Azure (4/4 ping, Dec 15) | C3, F4 | ☑ |
| HA crash failover 13 s / 10 s; backups; restores 42 s / 3:45; whole-cloud failover 35 s | H1–H4 | ☑ |
| Hyper-V host + AD DS, DNS, DHCP, GPOs; SRV01 by PowerShell | V3, S1, S2 | ☑ |
| Migrations to AWS + Azure; hardware refresh | M2, M3 | ☑ |
| Vendor accounts (Broadcom, Cisco, Fortinet) | — | ☑ |

**Not project items:** X1 years of experience, X3 eligibility.
