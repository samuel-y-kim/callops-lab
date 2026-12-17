# Phase 6: Nexus fabric

Generated 2026-12-17 from `docs/requirements-matrix.md`. **7 requirement rows: 5 met, 1 partial, 0 built but untested, 1 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| N1 | Cisco Nexus | 2 spine + 2 leaf Nexus 9000v (containerlab) | `show version`, configs in git **2026-12-16:** Configs + build in git (`network/nexus/`, `scripts/nexus_up.sh`), not yet run. **PASS 17:46:** spine1/2 + leaf1/2 run NX-OS 10.4(8) on pve01 (`evidence/N1/nexus-summary-20261216-174619.txt`). After the pve01 reboot they sat at `loader >` (boot order lost, no boot variable); `nexus_build.sh` now enforces disk boot and boots from the loader, and `boot nxos` is saved on all four. | ✅ Met |
| N2 | OSPF | OSPF area 0 underlay | `show ip ospf neighbor` all FULL **2026-12-16:** OSPF underlay written (`network/nexus/configs/`), not yet run. **PASS 17:46:** every spine–leaf OSPF adjacency FULL (8 of 8) (`evidence/N1/nexus-summary-20261216-174619.txt`). | ✅ Met |
| N3 | BGP | iBGP EVPN in the fabric + eBGP to firewalls and clouds | `show bgp l2vpn evpn summary` Established; cloud BGP up (cloud eBGP ✅ 2026-12-15) **2026-12-16:** Fabric iBGP EVPN (spine RR) written, not yet run. **Fabric PASS 17:46:** iBGP EVPN AS 65001, both leaves Established to both spine RRs, 5–7 prefixes each (`evidence/N1/nexus-summary-20261216-174619.txt`). Remaining: eBGP to firewalls (firewall phase). | 🔵 Partial |
| N4 | VLANs | VLAN 10 App, VLAN 20 Mgmt | Hosts on each VLAN reach their gateway **2026-12-16:** VLAN 10/20 + anycast GW written, not yet run. **PASS 17:44:** leaf1 → h1 (VLAN 10), leaf2 → h2 (VLAN 10), leaf2 → h3 (VLAN 20) answer through the anycast gateway (first packet lost to ARP) (`evidence/N1/nexus-check-20261216-174404.txt`). | ✅ Met |
| N5 | VXLAN / EVPN | VNI 10010/10020, anycast gateway | `show nve peers` up; VM on leaf-1 reaches VM on leaf-2 at L2 **2026-12-16:** VNI 10010/10020 + L3 VNI 50999 written, not yet run. **17:44:** `show nve peers` Up, VNIs 10010/10020/50999 Up; leaf1 learned h2/h3 as EVPN type-2 routes via leaf2 VTEP 10.0.1.12, h2's MAC is on nve1 in VLAN 10; leaf1 (TENANT) → h2 across VXLAN 5/5 (`evidence/N1/nexus-check-20261216-174404.txt`). **PASS 2026-12-16 22:46:** host-to-host from h1 (leaf1, VLAN 10): h1 → h2 (leaf2, VLAN 10) 5/5 at L2 over VNI 10010, TTL 64 (not routed), h2 in h1's ARP table by its own MAC; h1 → h3 (leaf2, VLAN 20) 4/5 routed over L3 VNI 50999, TTL 62, first packet lost to ARP; gateway MAC is the anycast 0000.2222.3333 (`evidence/N1/nexus-hostping-20261216-224406.txt`, `scripts/proxmox/nexus_hostping.sh`). | ✅ Met |
| N7 | DC interconnects | Border leaf → NGFW → IPsec/BGP to both clouds | Traceroute DC → cloud via border leaf + firewall | ⬜ Not started |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. **PASS 2026-12-17:** re-generated (`scripts/evidence_index.py`): all 38 met rows indexed, 27 with a runtime evidence file in `evidence/<ID>/`, 11 backed by repo deliverables (plans, templates, docs); all 101 evidence paths cited in the matrix and index exist (0 broken). | ✅ Met |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | ✅ |
