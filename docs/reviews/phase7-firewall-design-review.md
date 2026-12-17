# Phase 7 firewall design: design review + security sign-off (P3)

Filled from `docs/templates/design-review-checklist.md` and `docs/templates/security-signoff.md` **before** the build,
as the process requires. Status: **draft, waiting for the decision of the deployment lead (Sam)**. Security items marked
"at test" are signed only with the evidence from the build (K2).

| Change ID / design | Reviewer (SE) | Date |
|---|---|---|
| CHG-20261219-01 · DC edge firewalls + DC ↔ cloud IPsec (F1–F4, C4, N3, N7, N8, Z3) | Claude (prepared), Sam (decision) | 2026-12-17 |

## Design in one paragraph

The firewalls sit **in the DC**, behind the Nexus border leaf (leaf2), not in the clouds: that is what C4 and N7 test
("border leaf → NGFW → IPsec/BGP to both clouds"). Each firewall runs as a KVM VM on pve01. FortiGate peers with the
AWS VPN gateway, Palo Alto with the Azure VPN gateway, both over IPsec with eBGP. The fabric's TENANT VRF learns the cloud
prefixes from the firewalls by eBGP on leaf2; the clouds learn the DC prefixes back. VLAN 10 ↔ 20 traffic is routed
through the FortiGate so it can be denied by default and logged (F3).

```text
 h1/h2 VLAN 10 ─ leaf ─ VXLAN ─ leaf2 (border) ─┬─ VLAN 30 transit ─ FortiGate ─ IPsec/BGP ─ AWS VGW (64512)
                                                └─ VLAN 31 transit ─ Palo Alto ─ IPsec/BGP ─ Azure VpnGw1AZ (65515)
```

## Design review checklist

| # | Area | Question | Answer / link | OK |
|---|---|---|---|---|
| 1 | Requirements | Which matrix rows does this meet? | F1, F2, F3, F4, C4, N3 (eBGP to firewalls), N7, N8, Z3; K2 rule tests; P3 itself | ☑ |
| 2 | Addressing | CIDRs, VLANs, ASNs free and documented? | Transit VLAN 30 10.99.30.0/29 (leaf2 .1, FortiGate .2) and VLAN 31 10.99.31.0/29 (leaf2 .1, Palo Alto .2), not used elsewhere. ASNs: fabric 65001, FortiGate 65010, Palo Alto 65020, AWS 64512, Azure 65515. Tunnel inside: AWS 169.254.22.0/30 (C3 used 169.254.21.0/30), Azure APIPA 169.254.21.8/30 | ☑ |
| 3 | Routing | Route propagation / BGP policy; no asymmetric paths? | DC advertises 172.16.10.0/24, 172.16.20.0/24 to each cloud only through its own firewall; AWS learns Azure via C3 tunnel, so DC → Azure must prefer Palo Alto: local-pref 200 on routes from 65020 for 10.30.0.0/16, from 65010 for 10.20.0.0/16. Return path follows the same firewall (cloud sees the DC prefix only from that tunnel) | ☑ |
| 4 | Redundancy | What fails over, and how fast (tested)? | Single firewall per cloud (lab). If one tunnel drops, BGP withdraws and traffic to that cloud can take the other firewall + the C3 cloud-to-cloud tunnel; failover time measured in C3b | ☐ |
| 5 | Capacity | Sizing vs `capacity.md`, quota checked? | pve01 E8bds_v5 = 8 vCPU / 64 GB. Today: 4 Nexus × (2 vCPU, 10 GB) + hosts ≈ 44 GB. FortiGate 1–2 vCPU / 2 GB, Palo Alto VM-50 2 vCPU / 5.5 GB → ≈ 52 GB, vCPU over-committed ×1.5 (fine for lab traffic). Spines can be stopped during firewall tests if CPU is short. No new Azure quota needed (firewalls are guests on pve01) | ☑ |
| 6 | Security | Ports, identities, encryption; security sign-off needed? | Yes, below. Firewall management only from VLAN 20, never from the internet | ☑ |
| 7 | Monitoring | Health checks, alerts, logs for the new parts? | Tunnel + BGP state in the check script; firewall traffic/deny logs exported to `evidence/F*/`; Azure VPN connection metric already alertable | ☐ |
| 8 | Cost | Monthly estimate; teardown plan? | Firewalls run on pve01: **no marketplace charge**. Extra: static public IP for pve01's outbound IPsec (≈ $3.65/month, see condition 2), AWS VPN connection ≈ $0.05/h while up, Azure VpnGw1AZ gateway ≈ $0.2–0.4/h while up (check the current price sheet). Tear down VPN gateways the same day | ☑ |
| 9 | Operations | Runbook and handoff updated? | Runbook section + handoff entry after the build | ☐ |
| 10 | Change | MOP with rollback per step exists? | MOP-004 to be written from MOP-001 (rollback: delete the VPN connection, BGP neighbor shut, firewall VM stopped) | ☐ |

**Conditions before the build (why this is not yet "approved"):**

1. **Firewall images and licences — your login, not mine.** KVM images come from support portals: FortiGate-VM KVM
   from FortiCloud (account ready, Dec 15), Palo Alto VM-Series KVM from the Palo Alto support portal. To check before
   relying on it: the FortiGate **permanent trial** licence is limited (small vCPU/RAM, few interfaces/policies) and, as far as
   I know, **restricted to low-strength encryption**, which AWS/Azure IPsec (AES) would reject. If so, use a full-feature
   eval licence from Fortinet/partner, or fall back to the cloud marketplace PAYG images (cost ≈ hourly licence + VM, ask first).
   Palo Alto VM-Series needs an eval auth code; without one, F2 cannot be done on KVM.
2. **Outbound IPsec from pve01.** pve01 has no public IP (Z1). AWS and Azure need a stable peer address: add a Standard
   static public IP used only for outbound NAT (no inbound rule on the NSG except IPsec UDP 500/4500 from the two cloud
   gateway IPs). This changes the DC NSG, so it is listed here for approval.
3. C3b (VPN gateways up) and this phase should share one window to pay for the gateways once.

Decision: ☐ Approved ☐ **Approved with conditions 1–3** (recommended) ☐ Rework

## Security sign-off (pre-build: the plan; "at test" items signed with evidence)

| # | Control | Check | Evidence | OK |
|---|---|---|---|---|
| 1 | Exposure | Only required ports open; external nmap attached (K2) | Plan: inbound to pve01 PIP only UDP 500/4500 from the two cloud VPN endpoints; external nmap at test | at test |
| 2 | Identity | Least privilege; MFA on admins; no long-lived keys | Firewall admin accounts local, management on VLAN 20 only; cloud side unchanged (MFA Z2, SSM, keyless OpenAI) | ☑ |
| 3 | Encryption | In transit (TLS/IPsec) and at rest | IPsec IKEv2, AES-256-GCM / SHA-256, DH group 14+ (both clouds support it); pve01 disks platform-encrypted | ☑ |
| 4 | Segmentation | Zone/VLAN policy deny-by-default; logged denies | FortiGate zones app (VLAN 10), mgmt (VLAN 20), cloud-aws; implicit deny logged; allow only app :8080 / ICMP for tests | at test |
| 5 | Logging | Flow logs, firewall logs, audit logs retained | Firewall traffic + deny logs exported per test run; VPC flow logs (AWS) already on | at test |
| 6 | Scans | Checkov / Trivy clean or accepted in `risk-register.md` | New Terraform (public IP, VPN connections) through the CI gate | at test |
| 7 | Hardening | CIS baseline applied (Z4) | Vendor hardening guide: no HTTP/Telnet mgmt, admin lockout, NTP, logging; default admin password changed | at test |
| 8 | Compliance | No new NIST / ISO findings after change | Re-run `scripts/compliance_report.sh` after the build | at test |

Accepted risks (ID from risk register): R5 (public IPs on cloud app servers) unchanged; new entry only if condition 2 needs one.
Decision: ☐ Approved ☐ Approved with conditions ☐ Rejected — signed after the "at test" rows have evidence.
