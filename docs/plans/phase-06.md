# Implementation plan: Phase 6, Nexus fabric

Scope rows: N1, N2, N3, N4, N5, N7. Code: network/nexus, scripts/nexus_up.sh.

## Steps

1. 4 × N9300v from bootstrap ISO on pve0
1.
2. OSPF underlay.
3. iBGP EVPN, VNIs 10010/10020, L3 VNI 5099
9.
4. Evidence via nexus_up.sh check.

## Risks and mitigations

N9Kv RAM (10 GB each; stop ESXi first); slow boot without KVM; bootstrap config not applied (fallback: serial console paste).

## Exit tests

OSPF FULL, EVPN Established, NVE peers Up, hosts reachable.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| N1 | Cisco Nexus | `show version`, configs in git | 🟠 |
| N2 | OSPF | `show ip ospf neighbor` all FULL | 🟠 |
| N3 | BGP | `show bgp l2vpn evpn summary` Established; cloud BGP up (cloud eBGP ✅ 2026-12-15) | 🔵 |
| N4 | VLANs | Hosts on each VLAN reach their gateway | 🟠 |
| N5 | VXLAN / EVPN | `show nve peers` up; VM on leaf-1 reaches VM on leaf-2 at L2 | 🟠 |
| N7 | DC interconnects | Traceroute DC → cloud via border leaf + firewall | ⬜ |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
