# Implementation plan: Phase 5, Virtualization & servers

Scope rows: R3, V1, V2, V3, S1, S3, S4, A3. Code: terraform/proxmox, scripts/proxmox/*, onprem (Hyper-V DC).

## Steps

1. Proxmox on nested Azure VM (stages 1–3).
2. ESXi nested on Proxmox.
3. Storage: ZFS, NFS, cloud disk snapshots.

## Risks and mitigations

Gen2 UEFI grub-pc failure (debconf fix); ifupdown2 /run/network missing; RAM limits with nested hosts.

## Exit tests

Clone boots on VLAN 10; snapshots roll back; ESXi mounts NFS.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| R3 | VMware, Proxmox, Hyper-V | Per-row tests (V3 ✅, V2 🔵, V1 ⬜) | 🔵 |
| V1 | VMware | VM deployed from template on VLAN 10 pings gateway; snapshot + revert works (screenshots). | ⬜ |
| V2 | Proxmox | VM clone boots and gets an IP on VLAN 10; ZFS snapshot + rollback works. | 🔵 |
| V3 | Hyper-V | VM created | ✅ |
| S1 | Windows servers | `Get-ADDomain`, DNS lookups, `gpresult` on a member server. | ✅ |
| S3 | Storage | ESXi mounts NFS from Proxmox; disk snapshot restored in each cloud. | 🔵 |
| S4 | Compute | Capacity/sizing sheet with CPU, RAM, disk per workload | ✅ |
| A3 | PowerShell | Scripts run clean | ⬜ |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
