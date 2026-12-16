# MOP-003: Migrate a VM from ESXi to Proxmox (M1)

| Field | Value |
|---|---|
| Requirement(s) | M1, M2, D2, D3 |
| Window | 60 min |
| Risk | Medium: source VM is powered off during export |
| Customer impact | App on the VM down for the export/import time |

## Pre-checks
| # | Check | Command | Expected |
|---|---|---|---|
| P1 | Snapshot on ESXi | vSphere snapshot "pre-migration" | exists |
| P2 | Space on ZFS | `zfs list` on pve01 | free > 2× VM disk |

## Steps
| # | Step | Command | Verify | Rollback |
|---|---|---|---|---|
| 1 | Power off source | vSphere / `vim-cmd vmsvc/power.off` | off | power on |
| 2 | Export OVF | `ovftool vi://esxi/<vm> /var/lib/vz/import/<vm>.ovf` | .ovf + .vmdk present | power on source |
| 3 | Import | `qm importovf <vmid> <vm>.ovf local-zfs` | VM listed | `qm destroy <vmid>`, power on source |
| 4 | Fix NIC / bridge | `qm set <vmid> --net0 virtio,bridge=vmbr1,tag=10` | — | as step 3 |
| 5 | Boot + test | `qm start <vmid>`; app smoke test | same check passes as on ESXi | as step 3 |
| 6 | Keep source 48 h | leave ESXi VM off, snapshot kept | — | power on source |

## Executed
Phase 8, after V1 (ESXi) and V2 (Proxmox) are complete.
