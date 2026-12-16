# Phase 5: Virtualization & servers

Generated 2026-12-16 from `docs/requirements-matrix.md`. **9 requirement rows: 3 met, 4 partial, 0 built but untested, 2 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R3 | VMware, Proxmox, Hyper-V | See V1–V3 | Per-row tests (V3 ✅, V2 🔵, V1 ⬜) | 🔵 Partial |
| V1 | VMware | ESXi 8 host + vCenter (60-day eval): datastore, port groups VLAN 10/20, template, snapshot | VM deployed from template on VLAN 10 pings gateway; snapshot + revert works (screenshots). **Progress 2026-12-16:** ESXi 8.0U3e ISO SHA-256 matches Broadcom's published hash; **staged to pve01 2026-12-16**: ESXi ISO and Nexus 9300v 10.4(8) qcow2 copied via private blob + 55-min SAS, SHA-256 matched on pve01 for both, blobs deleted (`evidence/V1/stage-images-20261216-103550.txt`) | ⬜ Not started |
| V2 | Proxmox | Proxmox VE 8 with ZFS, tagged bridge, cloud-init template | VM clone boots and gets an IP on VLAN 10; ZFS snapshot + rollback works. **Progress 2026-12-16:** callops-pve01 (Debian 13, Azure Gen2) built by Terraform; stage 1 blocked by grub-pc on UEFI (no BIOS install device), fixed with debconf + `dpkg --configure -a`, rebooted onto kernel 7.0.14-34-pve; stages 2–3 (ZFS, VLAN bridge, template, clones, snapshots) to re-run **13:46 run:** PVE 9.3.1 on kernel 7.0.14-34-pve, nested KVM yes, ZFS pool tank ONLINE, VLAN-aware vmbr1 with VLAN 10/20 gateways; template 9000 → linked clone app01 on VLAN 10 answered ping after 10 s; ZFS snapshot + rollback OK (v2-bad-change → v1). VM snapshot test re-written (description isn't part of rollback) — re-run pending (`evidence/V2/proxmox-20261216-134635.txt`). | 🔵 Partial |
| V3 | Hyper-V | Hyper-V on Windows Server 2022, external switch with VLAN tag | VM created **by PowerShell**, joined to AD, pingable. **PASS 2026-12-16:** SRV01 built from the eval VHD with an injected unattend.xml, VLAN 10, DHCP 192.168.10.100, joined callops.lab, host ping True (`evidence/V3/hyperv-vm-20261216-081219.txt`, `member-verify-20261216-082615.txt`) | ✅ Met |
| S1 | Windows servers | AD DS, DNS, DHCP, 2 GPOs (password policy, disable SMBv1) | `Get-ADDomain`, DNS lookups, `gpresult` on a member server. **DC side PASS 2026-12-16:** callops.lab forest, DNS + forwarder, DHCP scopes VLAN 10/20, password policy (14 chars, lockout 5), SMBv1-off GPO linked (`evidence/S1/ad-net-dhcp-gpo-20261216-081050.txt`); **Member PASS 2026-12-16:** SRV01 gpresult shows Default Domain Policy, Disable SMBv1, Allow ICMP from lab; SMB1 off (`evidence/V3/member-verify-20261216-082615.txt`) | ✅ Met |
| S3 | Storage | ZFS pool (Proxmox), NFS datastore for ESXi, EBS / Managed Disk snapshots | ESXi mounts NFS from Proxmox; disk snapshot restored in each cloud. **Cloud half PASS 2026-12-16:** AWS EBS snapshot (AMI) and Azure managed-disk snapshot each restored to a new machine (`evidence/H3/`); ZFS/NFS half in phase 5 **2026-12-16 AWS half done:** EBS snapshot snap-0dcd5fc3f508a7aa1 of the app volume (3 min 17 s) restored to vol-01603c3a87a653a7a (available, encrypted, 8 GiB) in 27 s, then both deleted (`evidence/S3/ebs-restore-20261216-134434.txt`). **Azure half done 13:52:** incremental snapshot of callops-vm OS disk (22 s) restored to managed disk s3-test-restore (Succeeded, platform-key encryption) in 22 s, both deleted (`evidence/S3/azdisk-restore-20261216-1352*.txt`). Also ZFS snapshot rollback OK (V2). Remaining: ESXi NFS mount from Proxmox (needs V1). | 🔵 Partial |
| S4 | Compute | Right-sized VMs across 3 hypervisors + 2 clouds; capacity table | Capacity/sizing sheet with CPU, RAM, disk per workload **PASS 2026-12-16:** `docs/capacity.md`: every cloud host and nested VM with vCPU/RAM/disk, quota per family, headroom, and the sequencing decision (VMware and Nexus run one after the other on pve01) | ✅ Met |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. | 🔵 Partial |
| A3 | PowerShell | AD, Hyper-V VM creation, Windows hardening scripts | Scripts run clean | ⬜ Not started |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | ✅ |
