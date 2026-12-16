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
| P2 | Space on ZFS | `zfs list tank` on pve01 | free > 2× VM disk |

## Steps
Automated: `bash scripts/esxi_up.sh m1` (body: `scripts/proxmox/esxi_m1.sh`), evidence in `evidence/M1/`.
ovftool needs a Broadcom download, so the export is the VMDK itself, cloned by ESXi onto the Proxmox NFS datastore (S3).

| # | Step | Command | Verify | Rollback |
|---|---|---|---|---|
| 1 | Power off source, snapshot | `vim-cmd vmsvc/power.off <vmid>`; `vim-cmd vmsvc/snapshot.create <vmid> pre-migration` | off, snapshot listed | power on |
| 2 | Export disk | `vmkfstools -i <current>.vmdk /vmfs/volumes/nfs-pve01/m1/app02.vmdk -d thin` | `app02.vmdk` + `app02-flat.vmdk` in `/tank/esxi-nfs/m1/` | power on source |
| 3 | Import | `qm create 402 ...`; `qm set 402 --scsi0 tank:0,import-from=/tank/esxi-nfs/m1/app02.vmdk` | VM listed, disk on ZFS | `qm destroy 402`, power on source |
| 4 | Fix NIC / network | `--net0 virtio,bridge=vmbr1,tag=10`; cloud-init drive with the same IP (NIC changes vmxnet3 → virtio) | `qm config 402` | as step 3 |
| 5 | Boot + test | `qm start 402`; `curl http://192.168.110.60:8080/` | same answer as on ESXi before the move | as step 3 |
| 6 | Keep source 48 h | leave ESXi VM off, snapshot kept | — | power on source |

## Executed
Phase 8, after V1 (ESXi) and V2 (Proxmox) are complete.
