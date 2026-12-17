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
2026-12-16 20:28 ET by `scripts/esxi_up.sh move` (`evidence/M1/esxi-move-20261216-202803.txt`). Deviations: (1) the source check on ESXi could not run, because guests cannot power on in the triple-nested ESXi (VMM fault 13, see V1); (2) steps 2–3 used `qm disk import` of the VMDK straight from the shared NFS datastore instead of an OVF export (no ovftool on the host), with the same rollback (`qm destroy`, re-register on ESXi). Steps 4–5 ran as written: VLAN 10 on vmbr1, app check `callops-app-ok` 15 s after start.
