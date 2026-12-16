# Phase 6: Nexus fabric

Generated 2026-12-16 from `docs/requirements-matrix.md`. **7 requirement rows: 0 met, 2 partial, 4 built but untested, 1 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| N1 | Cisco Nexus | 2 spine + 2 leaf Nexus 9000v (containerlab) | `show version`, configs in git **2026-12-16:** Configs + build in git (`network/nexus/`, `scripts/nexus_up.sh`), not yet run. | 🟠 Built, not yet tested |
| N2 | OSPF | OSPF area 0 underlay | `show ip ospf neighbor` all FULL **2026-12-16:** OSPF underlay written (`network/nexus/configs/`), not yet run. | 🟠 Built, not yet tested |
| N3 | BGP | iBGP EVPN in the fabric + eBGP to firewalls and clouds | `show bgp l2vpn evpn summary` Established; cloud BGP up (cloud eBGP ✅ 2026-12-15) **2026-12-16:** Fabric iBGP EVPN (spine RR) written, not yet run. | 🔵 Partial |
| N4 | VLANs | VLAN 10 App, VLAN 20 Mgmt | Hosts on each VLAN reach their gateway **2026-12-16:** VLAN 10/20 + anycast GW written, not yet run. | 🟠 Built, not yet tested |
| N5 | VXLAN / EVPN | VNI 10010/10020, anycast gateway | `show nve peers` up; VM on leaf-1 reaches VM on leaf-2 at L2 **2026-12-16:** VNI 10010/10020 + L3 VNI 50999 written, not yet run. | 🟠 Built, not yet tested |
| N7 | DC interconnects | Border leaf → NGFW → IPsec/BGP to both clouds | Traceroute DC → cloud via border leaf + firewall | ⬜ Not started |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. | 🔵 Partial |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | ✅ |
