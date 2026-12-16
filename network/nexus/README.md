# Phase 6: Nexus 9300v VXLAN EVPN fabric (N1–N5)

Runs as nested VMs on pve01 (Proxmox in Azure) from the staged `nexus9300v64.10.4.8.M.qcow2`.
Each switch boots with its config from a bootstrap ISO (`nxos_config.txt`), so no console work is needed.

```
          spine1 (10.0.0.1)        spine2 (10.0.0.2)       iBGP AS 65001, spines = route reflectors
           |e1/1      |e1/2          |e1/1      |e1/2       OSPF area 0 underlay, /31 links, MTU 9216
           |          +----------+   |          |
           |      +--------------|---+          |
          e1/1  e1/2            e1/1          e1/2
          leaf1 (10.0.0.11)     leaf2 (10.0.0.12)          VTEPs: loopback1 10.0.1.11 / 10.0.1.12
           |e1/3                 |e1/3   |e1/4
           h1 VLAN10             h2 VLAN10  h3 VLAN20
```

| Item | Value |
|---|---|
| Links | s1–l1 10.1.1.0/31, s1–l2 10.1.1.2/31, s2–l1 10.1.2.0/31, s2–l2 10.1.2.2/31 |
| VLAN 10 App | VNI 10010, anycast GW 172.16.10.1/24 |
| VLAN 20 Mgmt | VNI 10020, anycast GW 172.16.20.1/24 |
| Tenant VRF | TENANT, L3 VNI 50999 (VLAN 999), symmetric IRB |
| Anycast GW MAC | 0000.2222.3333 |
| Switch mgmt0 | VLAN 20 on vmbr1: spines .11/.12, leafs .21/.22 in 192.168.120.0/24 (GW pve01 .1) |
| Test hosts | h1 172.16.10.11 (leaf1), h2 172.16.10.12 (leaf2), h3 172.16.20.13 (leaf2) |
| Proxmox | VMIDs 201/202 spines, 211/212 leafs, 311–313 hosts; one isolated Linux bridge per link |

## Run
```
bash scripts/nexus_up.sh          # build + boot (needs Proxmox stage 3 done for the hosts)
bash scripts/nexus_up.sh check    # ~15 min later: evidence -> evidence/N1/
```

## Acceptance (matrix)
- N1: `show version` from all 4 switches; configs in this folder.
- N2: `show ip ospf neighbors` FULL on every link.
- N3: `show bgp l2vpn evpn summary` Established leaf ↔ both spines.
- N4: each leaf pings its local hosts through the anycast gateway.
- N5: `show nve peers` Up; leaf1 learns h2/h3 as remote type-2 routes via VTEP 10.0.1.12; routed ping from leaf1 to h2 across VXLAN.

Admin password = Proxmox root password (Terraform output), injected at build time, never in git.
Sizing: 4 × 10 GB + hosts fits the 64 GB E8bds_v5 when ESXi (V1) is not running at the same time.
