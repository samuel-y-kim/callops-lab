# Capacity and sizing sheet (S4)

Every workload in CallOps Lab with its CPU, memory and disk, where it runs, and the quota it uses.
Updated 2026-12-16. "Live" = running now; "On demand" = built for a drill or phase, then destroyed.

## 1. Cloud hosts (layer 1)

| Workload | Where | Size | vCPU | RAM (GiB) | Disk | Quota family | State |
|---|---|---|---|---|---|---|---|
| callops-app (API) | AWS us-east-1a | t3.micro | 2 | 1 | 8 GiB gp3, encrypted | EC2 standard | Live |
| HA app instances ×2 | AWS 1a + 1b (ASG) | t3.micro | 2 each | 1 each | 8 GiB each | EC2 standard | On demand (phase 3 drills) |
| callops-vm (API, AI client) | Azure East US | Standard_D2_v4 | 2 | 8 | 30 GiB Standard HDD | Dv4 | Live |
| VM Scale Set ×2 | Azure zones 1 + 2 | Standard_D2_v4 | 2 each | 8 each | 30 GiB each | Dv4 | On demand (phase 3 drills) |
| callops-dchost (Hyper-V + AD DS) | Azure, 10.30.5.10 | Standard_D8_v4 | 8 | 32 | 256 GiB Standard SSD | Dv4 | Live (stops 19:00 ET) |
| callops-pve01 (Proxmox VE 9) | Azure, 10.30.5.20 | Standard_E8bds_v5 | 8 | 64 | 64 GiB OS + 128 GiB ZFS pool | EBDSv5 | Live (stops 19:00 ET) |
| VPN gateways | AWS VGW + Azure VpnGw1AZ | managed | – | – | – | none (gateway SKU) | On demand (phase 2, 7) |

## 2. Nested workloads (layer 2)

| Workload | Host | vCPU | RAM (GiB) | Disk | Network | State |
|---|---|---|---|---|---|---|
| SRV01 (Windows Server 2022, domain member) | dchost / Hyper-V | 2 | 4 | dynamic VHDX copied from the 9.5 GiB eval VHD | VLAN 10, DHCP | Live |
| deb13 template (cloud-init) | pve01 / Proxmox | 1 | 1 | 3 GiB on ZFS | VLAN 10 | Template |
| app01 (linked clone) | pve01 / Proxmox | 1 | 1 | ZFS clone (MB until it diverges) | VLAN 10, 192.168.110.50 | Phase 5 |
| ESXi 8 host | pve01 / Proxmox (KVM) | 4 | 16 | 100 GiB + NFS datastore from ZFS | VLAN 10 | Planned (phase 5) |
| vCenter (VCSA tiny) | pve01 or ESXi | 2 | 14 | ~50 GiB used (thin) | VLAN 10 | Planned (phase 5) |
| Nexus 9000v ×4 (2 spine, 2 leaf) | pve01 / Proxmox | 2 each | 8 each | 10 GiB each | fabric links | Planned (phase 6) |
| FortiGate-VM, Palo Alto VM-Series | Azure (marketplace) | 2 each | 4–6.5 each | vendor image | DC edge | Planned (phase 7) |

## 3. Headroom and decisions

| Pool | Limit | Used now | Free | Decision |
|---|---|---|---|---|
| Azure regional vCPUs (East US) | 24 | 18 (2 + 8 + 8) | 6 | Enough for phase 7 firewalls only if pve01 or dchost is stopped first |
| Azure Dv4 family | 10 | 10 (callops-vm 2 + dchost 8) | 0 | Azure HA re-test needs 4: run it after phase 5, when dchost is deallocated |
| Azure EBDSv5 family | 10 | 8 (pve01) | 2 | pve01 is the largest size this quota allows |
| Azure DSv5 family | 16 requested | – | – | Support ticket 2612160040001190 auto-closed; not needed with the current layout |
| pve01 RAM | 64 GiB | ~2 GiB guests | ~58 GiB | VMware (ESXi 16 + vCenter 14 = 30) and Nexus (4 × 8 = 32) do **not** fit together with host overhead: run phase 5 VMware and phase 6 fabric **one after the other**, shutting down the VMware VMs before the fabric starts |
| pve01 ZFS pool | 128 GiB | template + clones | ~120 GiB | ESXi NFS datastore gets a 60 GiB dataset with a quota |
| dchost RAM | 32 GiB | SRV01 4 + host ~6 | ~22 GiB | Room for a second Windows VM (migration drill source, phase 8) |

## 4. Right-sizing rules used

- Smallest size that passes the test: t3.micro and D2_v4 run the API and pass every smoke, failover and restore test.
- Nested virtualization only where needed (Dv4 for Hyper-V, Ebdsv5 for Proxmox), both with 19:00 ET auto-shutdown.
- Drill-only resources (HA stacks, failover, VPN) are built from code for the test and destroyed after, so they cost nothing between drills.
- Live disks are Standard SSD/HDD: the lab measures behavior, not disk throughput. Production would move databases and VM stores to Premium SSD v2.
