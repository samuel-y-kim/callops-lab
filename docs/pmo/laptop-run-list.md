# Laptop run list (prepared 2026-12-16 from the cloud, nothing here has been run yet)

Run from the repo root in WSL, with the Terraform state on the laptop (`tfout` reads it) and `az login` done.
All pve01 work goes through Azure run-command; `scripts/pverun.sh` now brings back the **full** output
(run-command alone keeps only the last 4 KB, which would have cut the Nexus evidence).

**Time limit:** pve01 shuts down by schedule at **7:00 PM ET** (`terraform/proxmox/main.tf`, dev-test shutdown).
The ESXi and Nexus steps take ~1.5 h together, so they don't fit between 6:20 and 7:00 PM unless the schedule moves.
Optional, costs extra VM hours, and the next `terraform apply` of the proxmox stack sets it back to 19:00:
`az vm auto-shutdown -g callops-rg-eastus -n callops-pve01 --time 0400` (UTC, = 11 PM ET).

## 0. Get the prepared code
```
git status                      # local edits to bluegreen_cutover.sh and proxmox/stage3.sh are untouched by these PRs
git pull                        # after the PRs are merged on GitHub
```

## 1. M4 blue/green re-run (~12 min + teardown), needs 0 failed requests
```
bash scripts/bluegreen_cutover.sh
bash scripts/bluegreen_cutover.sh down
```
If it fails again: compare the probe's count with CloudWatch `RequestCount` / 5xx for the window, as in `evidence/M4/diagnosis-20261216.md`.

## 2. V1 + S3 + M1: nested ESXi on pve01 (~45-60 min)
```
az vm start -g callops-rg-eastus -n callops-pve01                 # if it is deallocated
ACCEPT_VMWARE_EULA=yes bash scripts/esxi_up.sh build             # kickstart accepts VMware's EULA: your call
# wait ~20-30 min (unattended install; Proxmox UI > 401 esxi01 > Console shows progress)
bash scripts/esxi_up.sh check     # S3: NFS datastore; V1: app02 from template on VLAN 10, ping gw, snapshot + revert
bash scripts/esxi_up.sh m1        # M1: MOP-003, app02 ESXi -> Proxmox VM 402, same HTTP check before and after
```
Pass lines to look for: `ESXi write to nfs-pve01: OK`, `192.168.110.60 answers ping`, `memory after revert: ... 1024`,
`PASS: app02 runs on Proxmox`. For the V1 screenshots: ESXi host client at https://192.168.120.31 is only on pve01's
internal network, so take them from the Proxmox console or skip (the evidence text covers the test).

## 3. Free RAM for the switches (ESXi 12 GB + 4 x 10 GB Nexus doesn't fit in 64 GB)
```
az vm run-command invoke -g callops-rg-eastus -n callops-pve01 --command-id RunShellScript --scripts "qm stop 401; qm stop 402" -o none
```

## 4. N1-N5 Nexus fabric (~20 min)
```
bash scripts/nexus_up.sh          # build + boot 4 switches + 3 test hosts
# wait ~15 min for NX-OS to boot
bash scripts/nexus_up.sh check    # N1 version, N2 OSPF FULL, N3 EVPN Established, N4 host pings, N5 nve peers + L2/L3 across VXLAN
```
If a switch is "not reachable yet", wait 5 min and run `check` again.

## After each run
Evidence files land in `evidence/<row>/`. Commit them, then update the matrix rows (V1, S3, M1, M4, N1-N5).
