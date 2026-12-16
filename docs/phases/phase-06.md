# Phase 6: Nexus fabric

Generated 2026-12-16 from `docs/requirements-matrix.md`. **7 requirement rows: 0 met, 2 partial, 0 built but untested, 5 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| N1 | Cisco Nexus | 2 spine + 2 leaf Nexus 9000v (containerlab) | `show version`, configs in git | ⬜ Not started |
| N2 | OSPF | OSPF area 0 underlay | `show ip ospf neighbor` all FULL | ⬜ Not started |
| N3 | BGP | iBGP EVPN in the fabric + eBGP to firewalls and clouds | `show bgp l2vpn evpn summary` Established; cloud BGP up (cloud eBGP ✅ 2026-12-15) | 🔵 Partial |
| N4 | VLANs | VLAN 10 App, VLAN 20 Mgmt | Hosts on each VLAN reach their gateway | ⬜ Not started |
| N5 | VXLAN / EVPN | VNI 10010/10020, anycast gateway | `show nve peers` up; VM on leaf-1 reaches VM on leaf-2 at L2 | ⬜ Not started |
| N7 | DC interconnects | Border leaf → NGFW → IPsec/BGP to both clouds | Traceroute DC → cloud via border leaf + firewall | ⬜ Not started |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. | 🔵 Partial |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | 🔵 |
