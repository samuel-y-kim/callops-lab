# CallOps Lab: Requirements Traceability Matrix

Source: ConnX "Senior Data Center & Cloud Deployment Engineer" job description.
Rule: a requirement is **Met** only when its acceptance test has passed and the evidence is saved in `evidence/<ID>/`.

Status key: ✅ Met · 🟠 Built, not yet tested · 🔵 Partial · ⬜ Not started · ➖ Outside project scope

Lab layout this matrix assumes:
- **Private DC (10.40.0.0/16):** runs on a nested-virtualization Azure VM (Dv4/Dv5). Contains:
  - Proxmox, ESXi and Hyper-V hosts
  - Nexus 9000v fabric in containerlab
  - FortiGate-VM and Palo Alto VM-Series as edge firewalls
- **AWS (10.20.0.0/16)** and **Azure (10.30.0.0/16)**
- **"Hybrid"** means DC ↔ cloud through the NGFWs, plus cloud ↔ cloud. Every link is redundant.

---

## A. Responsibilities

| ID | JD requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | Whole lab built from a written implementation plan; I act as deployment lead | Plan → build → test → sign-off record for each phase | All | 🔵 |
| R2 | Compute, storage, networking, cloud | See S1–S5, N1–N8, C1–C4 | Per-row tests below | All | 🔵 |
| R3 | VMware, Proxmox, Hyper-V | See V1–V3 | Per-row tests (V3 ✅, V2 ✅, V1 🔵) | 5 | 🔵 |
| R4 | AWS, Azure, hybrid connectivity | See C1–C4 | Per-row tests | 1–2, 7 | 🔵 |
| R5 | NGFW, VPNs, segmentation, Zero Trust | See F1–F4, Z1–Z4 | Per-row tests (Z2 ✅, Z4 ✅) | 7 | 🔵 |
| R6 | HA, backup, DR, business continuity | See H1–H5 | Per-row tests | 3 | ✅ |
| R7 | DC migrations, hardware refresh, cloud migrations, cutovers | See M1–M5 | Per-row tests | 8 | ⬜ |
| R8 | Hardening, vulnerability remediation, security validation, compliance | See K1–K6 | Per-row tests (K1 ✅, K5 ✅) | 4 | 🔵 |
| R9 | Implementation plans, MOPs, rollback, documentation | See D1–D4 | Per-row tests | 8–9 | 🔵 |
| R10 | Work with SE, Security, PMO, customers, Global Ops | See P1–P4 | Per-row tests | 9 | 🔵 |
| R11 | Automation & standardization | See A1–A5 | Per-row tests | 1, 4, 9 | 🔵 |

## B. Virtualization & servers

| ID | Requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| V1 | VMware | ESXi 8 host + vCenter (60-day eval): datastore, port groups VLAN 10/20, template, snapshot | VM deployed from template on VLAN 10 pings gateway; snapshot + revert works (screenshots). **Progress 2026-12-16:** ESXi 8.0U3e ISO SHA-256 matches Broadcom's published hash; **staged to pve01 2026-12-16**: ESXi ISO and Nexus 9300v 10.4(8) qcow2 copied via private blob + 55-min SAS, SHA-256 matched on pve01 for both, blobs deleted (`evidence/V1/stage-images-20261216-103550.txt`) **ESXi host PASS 17:45:** esxi01 (ESXi 8.0.3 build-24677879, nested on pve01, unattended kickstart) at 192.168.120.60 on VLAN 20; port groups VLAN10-App / VLAN20-Mgmt; NFS datastore `pve-nfs` from ZFS mounted (`evidence/V1/esxi-check-20261216-174510.txt`). The first install found no disk on QEMU pvscsi; the VM now uses a SATA disk. Remaining: vCenter, template, VM on VLAN 10, snapshot + revert. | 5 | 🔵 |
| V2 | Proxmox | Proxmox VE 8 with ZFS, tagged bridge, cloud-init template | VM clone boots and gets an IP on VLAN 10; ZFS snapshot + rollback works. **Progress 2026-12-16:** callops-pve01 (Debian 13, Azure Gen2) built by Terraform; stage 1 blocked by grub-pc on UEFI (no BIOS install device), fixed with debconf + `dpkg --configure -a`, rebooted onto kernel 7.0.14-34-pve; stages 2–3 (ZFS, VLAN bridge, template, clones, snapshots) to re-run **13:46 run:** PVE 9.3.1 on kernel 7.0.14-34-pve, nested KVM yes, ZFS pool tank ONLINE, VLAN-aware vmbr1 with VLAN 10/20 gateways; template 9000 → linked clone app01 on VLAN 10 answered ping after 10 s; ZFS snapshot + rollback OK (v2-bad-change → v1). VM snapshot test re-written (description isn't part of rollback) — re-run pending (`evidence/V2/proxmox-20261216-134635.txt`). **PASS 15:11 re-run:** the old app01 had come back from a disk-only (crash-consistent) rollback with a silent NIC (guest at login prompt, zero frames on tap101i0); stage 3 now self-heals (re-clone from 9000 when the guest is silent) and snapshots with `--vmstate 1` (RAM included). Re-cloned app01 answered ping after 10 s; VM snapshot + rollback: memory 1536 → 1024, guest resumed running and answered ping immediately; ZFS rollback v2-bad-change → v1 (`evidence/V2/proxmox-20261216-151108.txt`). | 5 | ✅ |
| V3 | Hyper-V | Hyper-V on Windows Server 2022, external switch with VLAN tag | VM created **by PowerShell**, joined to AD, pingable. **PASS 2026-12-16:** SRV01 built from the eval VHD with an injected unattend.xml, VLAN 10, DHCP 192.168.10.100, joined callops.lab, host ping True (`evidence/V3/hyperv-vm-20261216-081219.txt`, `member-verify-20261216-082615.txt`) | 5 | ✅ |
| S1 | Windows servers | AD DS, DNS, DHCP, 2 GPOs (password policy, disable SMBv1) | `Get-ADDomain`, DNS lookups, `gpresult` on a member server. **DC side PASS 2026-12-16:** callops.lab forest, DNS + forwarder, DHCP scopes VLAN 10/20, password policy (14 chars, lockout 5), SMBv1-off GPO linked (`evidence/S1/ad-net-dhcp-gpo-20261216-081050.txt`); **Member PASS 2026-12-16:** SRV01 gpresult shows Default Domain Policy, Disable SMBv1, Allow ICMP from lab; SMB1 off (`evidence/V3/member-verify-20261216-082615.txt`) | 5 | ✅ |
| S2 | Linux servers | Ubuntu 22.04 + Amazon Linux 2023 deployed and managed | Already running on Azure and EC2; Ansible inventory reaches all Linux hosts. **PASS 2026-12-16:** Ansible runs on both hosts (SSM / run-command, no SSH) (`evidence/A2/ansible-cis-20261216-080510.txt`) | 1, 4 | ✅ |
| S3 | Storage | ZFS pool (Proxmox), NFS datastore for ESXi, EBS / Managed Disk snapshots | ESXi mounts NFS from Proxmox; disk snapshot restored in each cloud. **Cloud half PASS 2026-12-16:** AWS EBS snapshot (AMI) and Azure managed-disk snapshot each restored to a new machine (`evidence/H3/`); ZFS/NFS half in phase 5 **2026-12-16 AWS half done:** EBS snapshot snap-0dcd5fc3f508a7aa1 of the app volume (3 min 17 s) restored to vol-01603c3a87a653a7a (available, encrypted, 8 GiB) in 27 s, then both deleted (`evidence/S3/ebs-restore-20261216-134434.txt`). **Azure half done 13:52:** incremental snapshot of callops-vm OS disk (22 s) restored to managed disk s3-test-restore (Succeeded, platform-key encryption) in 22 s, both deleted (`evidence/S3/azdisk-restore-20261216-1352*.txt`). Also ZFS snapshot rollback OK (V2). Remaining: ESXi NFS mount from Proxmox (needs V1). **ESXi half PASS 17:45:** esxi01 mounts `192.168.120.1:/tank/nfs` as datastore `pve-nfs`, accessible, read-write (`evidence/V1/esxi-check-20261216-174510.txt`). | 3, 5 | ✅ |
| S4 | Compute | Right-sized VMs across 3 hypervisors + 2 clouds; capacity table | Capacity/sizing sheet with CPU, RAM, disk per workload **PASS 2026-12-16:** `docs/capacity.md`: every cloud host and nested VM with vCPU/RAM/disk, quota per family, headroom, and the sequencing decision (VMware and Nexus run one after the other on pve01) | 5 | ✅ |

## C. Cloud & hybrid

| ID | Requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| C1 | AWS | VPC, public and private subnets, EC2, IAM role + SSM, IMDSv2 (Terraform) | Smoke test PASS; SSM session works; no port 22 open | 1 | ✅ |
| C2 | Azure | VNet, NSG, VM via cloud-init (Terraform) | Smoke test PASS | 1 | ✅ |
| C3 | Hybrid: cloud ↔ cloud | AWS VGW ⇄ Azure VpnGw1AZ, IPsec + eBGP 64512/65515 | Tunnel UP, BGP Connected, routes learned both sides, private ping + curl. **PASS 2026-12-15:** tunnel 1 UP, BGP Connected, 10.20/16 ⇄ 10.30/16 learned, 4/4 ping 5.5 ms avg, curl 200 (`evidence/C3/`) | 2 | ✅ |
| C3b | Hybrid redundancy | **Both** AWS tunnels in use + Azure gateway **active-active** | Kill one tunnel → traffic continues; failover time measured | 7 | ⬜ |
| C4 | Hybrid: DC ↔ cloud | FortiGate ⇄ AWS, Palo Alto ⇄ Azure, IPsec + BGP | VM on DC VLAN 10 reaches EC2 and the Azure VM by private IP | 7 | ⬜ |
| C5 | Cloud networking | Route tables, propagation, SG/NSG, private subnets, NAT design | Route table exports + traffic tests **2026-12-16 route export** (`evidence/C5/routes-20261216-*.txt`): AWS lab VPC 10.20.0.0/16 = 1 public RT (0.0.0.0/0 → IGW) + unused main RT; Azure callops-vm effective routes = VnetLocal 10.30.0.0/16 + Internet default. No VPN-learned routes on either side (VPN gateways not deployed right now), no private subnet/NAT yet. Remaining: private subnet + NAT, re-export with VPN up. | 1–3 | 🔵 |

## D. Network

| ID | Requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| N1 | Cisco Nexus | 2 spine + 2 leaf Nexus 9000v (containerlab) | `show version`, configs in git **2026-12-16:** Configs + build in git (`network/nexus/`, `scripts/nexus_up.sh`), not yet run. **PASS 17:46:** spine1/2 + leaf1/2 run NX-OS 10.4(8) on pve01 (`evidence/N1/nexus-summary-20261216-174619.txt`). After the pve01 reboot they sat at `loader >` (boot order lost, no boot variable); `nexus_build.sh` now enforces disk boot and boots from the loader, and `boot nxos` is saved on all four. | 6 | ✅ |
| N2 | OSPF | OSPF area 0 underlay | `show ip ospf neighbor` all FULL **2026-12-16:** OSPF underlay written (`network/nexus/configs/`), not yet run. **PASS 17:46:** every spine–leaf OSPF adjacency FULL (8 of 8) (`evidence/N1/nexus-summary-20261216-174619.txt`). | 6 | ✅ |
| N3 | BGP | iBGP EVPN in the fabric + eBGP to firewalls and clouds | `show bgp l2vpn evpn summary` Established; cloud BGP up (cloud eBGP ✅ 2026-12-15) **2026-12-16:** Fabric iBGP EVPN (spine RR) written, not yet run. **Fabric PASS 17:46:** iBGP EVPN AS 65001, both leaves Established to both spine RRs, 5–7 prefixes each (`evidence/N1/nexus-summary-20261216-174619.txt`). Remaining: eBGP to firewalls (firewall phase). | 2, 6 | 🔵 |
| N4 | VLANs | VLAN 10 App, VLAN 20 Mgmt | Hosts on each VLAN reach their gateway **2026-12-16:** VLAN 10/20 + anycast GW written, not yet run. **PASS 17:44:** leaf1 → h1 (VLAN 10), leaf2 → h2 (VLAN 10), leaf2 → h3 (VLAN 20) answer through the anycast gateway (first packet lost to ARP) (`evidence/N1/nexus-check-20261216-174404.txt`). | 6 | ✅ |
| N5 | VXLAN / EVPN | VNI 10010/10020, anycast gateway | `show nve peers` up; VM on leaf-1 reaches VM on leaf-2 at L2 **2026-12-16:** VNI 10010/10020 + L3 VNI 50999 written, not yet run. **17:44:** `show nve peers` Up, VNIs 10010/10020/50999 Up; leaf1 learned h2/h3 as EVPN type-2 routes via leaf2 VTEP 10.0.1.12, h2's MAC is on nve1 in VLAN 10; leaf1 (TENANT) → h2 across VXLAN 5/5 (`evidence/N1/nexus-check-20261216-174404.txt`). Remaining: host-to-host h1 → h2 ping at L2. | 6 | 🔵 |
| N6 | Load balancing | AWS ALB (2 AZs) + Azure Standard Load Balancer + zone-balanced VM Scale Set (zones 1–2) | Stop one backend → impact window ≤ 15 s. **PASS:** AWS 13 s (2026-12-15, `evidence/H1/`); Azure 10 s, 4/212 failed, 98.11% (2026-12-16, `evidence/N6/azure-lb-crash-20261216-011850.txt`); a second clean Azure run gave 8 s | 3 | ✅ |
| N7 | DC interconnects | Border leaf → NGFW → IPsec/BGP to both clouds | Traceroute DC → cloud via border leaf + firewall | 6–7 | ⬜ |
| N8 | Firewalls / VPNs | See F1–F4 | Per-row tests | 7 | ⬜ |

## E. Security

| ID | Requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| F1 | Fortinet | FortiGate-VM: zones, policies, IPS, IPsec to AWS | Policy hit counts; IPS blocks test signature (EICAR / test URL) | 7 | ⬜ |
| F2 | Palo Alto | VM-Series: zones, App-ID, threat profile, IPsec to Azure | App-ID log shows app-based allow/deny | 7 | ⬜ |
| F3 | NGFW segmentation | VLAN 10 ↔ 20 deny-by-default, only required ports allowed | Allowed port passes, disallowed port blocked and logged | 7 | ⬜ |
| F4 | VPNs | Cloud ↔ cloud + DC ↔ cloud IPsec | See C3 (✅), C4 | 2, 7 | 🔵 |
| Z1 | Zero Trust | No implicit trust: identity-based access, micro-segmentation, no public admin ports | nmap from internet shows only app port to admin IP; no SSH/RDP open **2026-12-16 external nmap (TCP 1–10000) of AWS callops-app 32.198.33.19:** 9,999 ports filtered, only 8000/tcp open; its SG sg-04e3d23a47be4cb43 allows 8000 only from the admin /32; no SSH/RDP exposed (`evidence/K2/nmap-20261216-1337*.txt`). **Azure callops-vm 52.188.149.200 (13:57):** 1,029 ports scanned, only 8000/tcp open; NSG rule allow-app-from-my-ip = 8000 from admin /32 (`evidence/K2/nmap-azure-20261216-1357*.txt`). Decision 2026-12-16: RDP rule on callops-dc-nsg removed (`security_rule = []`); admin via run-command only. Applied 14:20; external nmap of DCHOST01 20.51.183.89 at 14:21: 22, 3389, 5985, 5986, 8000 all filtered (`evidence/K2/nmap-dchost-20261216-1421*.txt`). All 3 public hosts: no SSH/RDP/WinRM reachable; app port only to admin /32. | 1, 7 | ✅ |
| Z2 | IAM | Least-privilege IAM role; Entra ID RBAC; MFA on admin accounts | IAM policy review; MFA enforced screenshot. **Azure OpenAI keyless PASS 2026-12-16:** API keys disabled, access by RBAC only (VM managed identity + operator), AI call succeeded with no key (`evidence/K/ai-keyless-20261216-0714.txt`). **MFA PASS 2026-12-16:** MFA enabled 09:33 on the AWS root and Microsoft admin accounts; AWS Config rule `callops-root-account-mfa-enabled` NON_COMPLIANT at 08:58 → COMPLIANT at 10:15 (`evidence/K/compliance-20261216-085853.txt` → `compliance-20261216-101521.txt`) | 1, 7 | ✅ |
| Z3 | Segmentation | SG/NSG + VLAN + firewall zones | Covered by F3 + SG/NSG tests | 1, 7 | 🔵 |
| Z4 | Hardening | CIS Level 1 via Ansible (Linux) and GPO/PowerShell (Windows) | CIS score before vs after. **Linux PASS 2026-12-16:** CIS L1 subset applied to AL2023 + Ubuntu 22.04 (12 / 11 changes), verified sshd/sysctl/auditd (`evidence/A2/`); **Linux scored scan PASS 2026-12-16:** Lynis hardening index 69 (stock AL2023 reference instance) → 75 (callops-app after CIS baseline); Ubuntu callops-vm 75 (`evidence/Z4/linux-lynis-20261216-092653.txt`); **Windows PASS 2026-12-16:** HardeningKitty CIS WS2022 (479 checks) score before → after a 22-setting CIS L1 GPO: DCHOST01 3.63 → 3.76, SRV01 3.58 → 3.73 (`evidence/Z4/windows-cis-20261216-085812.txt`); domain password policy min age set 0 → 1 day by PowerShell (`evidence/Z4/windows-pwpolicy-*.txt`) | 4 | ✅ |

## F. Resilience

| ID | Requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| H1 | HA | ALB + ASG across 2 AZs; redundant VPN (C3b, phase 7) | Graceful: 0 failed requests. Crash: customer-impact window ≤ 15 s + healthy replacement. **PASS 2026-12-15:** graceful 185/185 (100%); crash 13 s window, 97.4%, replacement healthy. First run failed (28 s) → health check tuned (`evidence/H1/`) **Re-test with phase 4 hardening (WAF, ALB logs, SG rules, KMS logs) 2026-12-16:** graceful 153/153, crash impact 7 s (`evidence/H1/ha-graceful-20261216-0828.txt`, `ha-crash-20261216-0834.txt`) | 3 | ✅ |
| H2 | Backup | AWS Backup vault + daily plan (7-day retention); Azure Recovery Services vault + daily VM policy (7-day); ZFS snapshots in phase 5 (`terraform/backup/`) | Successful backup job reports for both clouds. **PASS 2026-12-16:** AWS job COMPLETED in 4 min 7 s, recovery point ami-036d7949263f513c3 (8 GiB); Azure job Completed in 26 min 35 s (first full backup), recovery point at 01:33:41 ET (`evidence/H2/backup-ondemand-20261216-012610.txt`) | 3 | ✅ |
| H3 | DR | Restore to new instance (both clouds) + fail app over AWS → Azure | Measured RTO and RPO vs targets (15 min / 24 h). **AWS PASS 2026-12-16:** restored as new instance, app healthy in 42 s, recovery point 4 h 2 min old; restored app reported the backed-up version 317ad5b (`evidence/H3/aws-restore-20261216-053025.txt`). **Azure PASS 2026-12-16:** restored as new VM in the same VNet, app healthy in 3 min 45 s, recovery point 4 h 17 min old, same version 317ad5b; restored VM/NIC/disk deleted after (`evidence/H3/azure-restore-20261216-054904.txt`). **Cross-cloud failover PASS 2026-12-16:** Azure Traffic Manager (priority routing, 10 s probes, 10 s TTL); AWS app stopped → users served by Azure in 35 s, 7 failed requests, 0 errors on Azure, failback 16 s (`evidence/H3/crosscloud-failover-20261216-062317.txt`) | 3 | ✅ |
| H4 | Business continuity | BC plan: critical services, contacts, comms, priorities (`docs/bc-plan.md`) | BC plan document reviewed against a DR drill. **PASS 2026-12-16:** every scenario now has drill evidence (crash 13 s / 10 s, restore 42 s / 3:45, cross-cloud 35 s); results recorded in the plan | 3 | ✅ |
| H5 | Monitoring | Prometheus/Grafana (app metrics) + Azure Monitor metric alert on Traffic Manager endpoint health (severity 1, action group `callops-ops`) | Alert fires when the primary goes down. **PASS 2026-12-16:** `callops-primary-endpoint-down` fired 4 min 50 s after the AWS outage during the cross-cloud drill (`evidence/H3/crosscloud-failover-20261216-062317.txt`) | 1, 3 | ✅ |

## G. Compliance

| ID | Requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| K1 | Vulnerability remediation | Trivy (images), Checkov (Terraform), OS scans | Findings count before → fixes → after (report). **Progress 2026-12-16:** Checkov 39 → 30 → **0 failed (276 passed)**: fixed in code (encryption, KMS, flow logs, egress, lifecycle) or accepted with owner in risk register R1–R18; CI now blocks new findings and fixable CRITICAL CVEs (`evidence/K/checkov-20261216-083218.txt`). **OS scan PASS 2026-12-16:** 0 pending security updates on Amazon Linux 2023 and Ubuntu 22.04, no reboot needed; kept at 0 by dnf-automatic / unattended-upgrades from the CIS playbook (`evidence/K/os-patch-scan-20261216-084229.txt`) | 4 | ✅ |
| K2 | Security validation | Post-change validation checklist + external nmap + firewall rule tests | Signed checklist per change **2026-12-16 external nmap (TCP 1–10000) of AWS callops-app 32.198.33.19:** 9,999 ports filtered, only 8000/tcp open; its SG sg-04e3d23a47be4cb43 allows 8000 only from the admin /32; no SSH/RDP exposed (`evidence/K2/nmap-20261216-1337*.txt`). **Azure callops-vm 52.188.149.200 (13:57):** 1,029 ports scanned, only 8000/tcp open; NSG rule allow-app-from-my-ip = 8000 from admin /32 (`evidence/K2/nmap-azure-20261216-1357*.txt`). Open item: DCHOST01 NSG allows RDP 3389 from admin /32 (onprem/main.tf). | 4, 7 | 🔵 |
| K3 | NIST | Azure Policy NIST 800-53 initiative + AWS Config conformance pack | Compliance % screenshot, fixes applied, re-scan. **Deployed 2026-12-16:** NIST SP 800-53 r5 initiative assigned to the lab RG (audit) + AWS Config recorder with 13 managed rules mapped to 800-53 controls (`terraform/compliance/`). **Before → after 2026-12-16 (08:58 → 10:15):** Azure 14 → 31 compliant (78 → 64 non-compliant) after Log Analytics, diagnostic settings and guest config; AWS Config 2 → 9 rules COMPLIANT (`evidence/K/compliance-20261216-085853.txt` → `compliance-20261216-101521.txt`). **Remediation 10:37–10:40:** EBS encryption by default on; unused default VPC (172.31.0.0/16, 0 ENIs) deleted (confirmed) to clear default-SG + flow-log findings; `ec2-instance-no-public-ip` on callops-app accepted per risk R5. Re-scan pending **13:26 re-scan:** Azure NIST 32 compliant / 63; AWS 9/13 with flow logs now COMPLIANT. Remaining AWS fails: public IP (accepted, R5), SSM insufficient data, and encrypted-volumes + default-SG which point only at deleted resources (4 volumes from replaced instances, default-VPC SG sg-015f09677ff7b2ce8; `describe-volumes` returns none) — stale Config records, no live finding (`evidence/K/compliance-20261216-132654.txt`). **15:07 re-scan:** Azure NIST 40 compliant / 56 non-compliant (was 32/63); AWS 10/13 COMPLIANT (encrypted-volumes and default-SG stale records now cleared); open: public IP (R5), SSM insufficient data, detailed monitoring on the temporary blue/green ASG instances (`evidence/K/compliance-20261216-150717.txt`). | 4 | 🔵 |
| K4 | ISO 27001 | Azure Policy ISO 27001 initiative | Compliance % + remediation. **Deployed 2026-12-16:** ISO 27001:2013 initiative assigned to the lab RG (audit) (`terraform/compliance/`). **Before → after 2026-12-16 (08:58 → 10:15):** 12 → 36 compliant, 38 → 13 non-compliant; remaining are pve01 (new VM, no guest config yet), Defender-for-Cloud monitors, storage network access, and DC min password age (fixed 10:19, re-scan pending) **15:07 re-scan:** 42 compliant / 7 non-compliant (86%); pve01 guest-config findings and DC password age cleared. Remaining 7 = 2 Defender-for-Cloud monitors × 3 VMs (need a paid Defender plan) + storage-account network access (`evidence/K/compliance-20261216-150717.txt`). | 4 | ✅ |
| K5 | SOC 2 | Control mapping: each criterion → lab evidence file | Completed mapping sheet. **PASS 2026-12-16:** `docs/soc2-map.md`: 25 criteria (CC1–CC9, A1, C1) mapped to evidence files: 16 met, 8 partial, 1 gap, each with owner/phase | 4 | ✅ |
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete **2026-12-16:** `docs/evidence-index.md` maps every met/partial row to its files: 13 of 21 met rows have runtime evidence, 8 are backed by repo deliverables only; 0 broken links. | 4–9 | 🔵 |

## H. Migrations & changes

| ID | Requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| M1 | DC migration | ESXi → Proxmox VM move (OVF export, qm importovf) | VM runs on Proxmox, same app check passes | 8 | ⬜ |
| M2 | Hardware refresh | Drain host, migrate VMs, decommission "old" host | Zero app downtime during move (log) | 8 | ⬜ |
| M3 | Cloud migration | DC VM → AWS (VM Import / AWS MGN) and Hyper-V VM → Azure (VHD) | Migrated VMs boot and pass smoke test in cloud | 8 | ⬜ |
| M4 | Cutovers | Blue/green v1 → v2 behind ALB with MOP | Cutover in window, rollback rehearsed, timings logged **2026-12-16:** built — `terraform/ha/bluegreen.tf` (green ASG + target group, weighted listener) + `scripts/bluegreen_cutover.sh` (runs MOP-002: 100/0 → 90/10 → 0/100 → rollback → roll forward under continuous traffic). Not yet run. **PASS 15:10 (MOP-002):** 672 requests across 5 steps, 0 failed; 90/10 canary 129 blue / 12 green; rollback API 3.8 s, traffic all-blue 16.7 s after the call; window 340 s. First run (14:31) logged 4 failures, traced to the WSL DNS resolver (1–7 s lookups, curl timed out before connecting, nothing reached the ALB); the probe now resolves the ALB once per step. Stack destroyed after the test (`evidence/M4/bluegreen-20261216-151042.txt`). | 8 | ✅ |
| M5 | Complex deployments | Full hybrid stack rebuilt from code in one run | Teardown → rebuild time recorded | 9 | ⬜ |

## I. Documentation, automation, collaboration

| ID | Requirement | Lab deliverable | Acceptance test (evidence) | Phase | Status |
|---|---|---|---|---|---|
| D1 | Implementation plans | One per phase (scope, steps, risks, tests) | Plans in `docs/plans/` **2026-12-16:** `docs/plans/phase-01.md`…`phase-09.md` (scope rows, steps, risks, exit tests). | All | ✅ |
| D2 | MOPs | MOP template + MOPs for VPN build, cutover, migration | Each MOP executed as written. **Written 2026-12-16:** template + MOP-001 VPN build (executed for C3 on 2026-12-15), MOP-002 blue/green cutover, MOP-003 ESXi → Proxmox, each step with its own rollback (`docs/mops/`) | 8 | 🔵 |
| D3 | Rollback | Rollback step for every MOP step, at least one rollback actually run | Rollback log. **Rollback run PASS 2026-12-16:** known-bad release 37c1a9c deployed to AWS + Azure by Ansible; health check failed, playbook rolled back automatically to feea544 (downtime 66 s / 70 s) (`evidence/D3/rollback-drill-20261216-081654.txt`); per-step MOP rollbacks in phase 8 | 8 | 🔵 |
| D4 | Documentation | README, architecture brief, runbook, topology, deck | Reviewed and current | 9 | 🔵 |
| A1 | Terraform | aws, azure, vpn, ai stacks → reusable modules + remote state | `terraform validate` in CI; module used twice | 1, 9 | 🔵 |
| A2 | Ansible | CIS hardening + app deploy playbooks | Idempotent second run = 0 changes. **CIS PASS 2026-12-16:** 2nd run changed=0 on both hosts (`evidence/A2/ansible-cis-20261216-080510.txt`); **Deploy PASS 2026-12-16:** feea544 rolled out to AWS + Azure by playbook, health-checked, 2nd run changed=0 (`evidence/A2/ansible-deploy-20261216-081055.txt`) | 4 | ✅ |
| A3 | PowerShell | AD, Hyper-V VM creation, Windows hardening scripts | Scripts run clean **2026-12-16:** PSScriptAnalyzer 1.25.0 on DCHOST01 over all 6 scripts in `scripts/onprem/`: 0 errors, 1 warning (empty catch in 04-hyperv-vm.ps1, fixed: now logs with Write-Verbose). Scripts already ran end-to-end for S1/V3/Z4 (see evidence). `evidence/A3/psscriptanalyzer-20261216-135953.txt`, `scripts/a3_lint.sh`. | 5 | ✅ |
| A4 | Python | SKU picker, smoke test, AI app | Already used | 1 | ✅ |
| A5 | Standardization / IaC | Naming + tagging standard, CI gate on every change | CI green; tag policy enforced **2026-12-16 tag audit** (`evidence/A5/tag-audit-*.txt`): Azure 20 of 24 resources carry Project + ManagedBy; misses callops-nic, callops-law and both guest-config extensions → tags added in Terraform. AWS: 32 tagged resources; 2 EC2 instance ARNs without Project — both already terminated (describe-instances returns nothing; tagging API keeps them briefly), but ASG launches do skip provider default_tags → Project/ManagedBy now propagated from the ASG + launch template. **Applied 14:17:** callops-nic, guest-config extension and callops-law tagged (tag-only plans, 0 add/0 destroy); pve01 extension tagged on next proxmox_up. Re-audit pending. | 1, 9 | 🔵 |
| P1 | Customer communication | Change notification + post-change report templates, used for M4 | Filled examples. **2026-12-16:** change-notification + post-change-report templates, both filled for the real phase 4 hardening change CHG-20261216-01 (`docs/templates/`); M4 use in phase 8 | 8 | 🔵 |
| P2 | PMO | Project plan with milestones, status report, RACI | Documents in `docs/`. **PASS 2026-12-16:** `docs/project-plan.md` (milestones), `docs/pmo/status-report-2026-12-16.md`, `docs/pmo/raci.md` | 9 | ✅ |
| P3 | SE & Security handoffs | Design review checklist, security sign-off form | Filled for C4 / F1–F2. **2026-12-16:** design-review checklist + security sign-off form written (`docs/templates/`); filled when C4 / F1–F2 are built in phase 7 | 7 | 🔵 |
| P4 | Global Ops | US ⇄ India shift handoff template, runbook | Template exists; used after cutover | 1, 8 | 🔵 |

## J. Outside what a project can prove

| ID | Requirement | How it's handled |
|---|---|---|
| X1 | 8–15 years experience | Not covered by any project; the lab shows depth instead |
| X2 | Certifications: AWS/Azure, VCP, CCNP DC, Fortinet NSE/FCP/FCSS | Separate track: start AWS SAA or AZ-104 now |
| X3 | Daily on-site in Plainsboro, US work authorization, no sponsorship | Personal eligibility, not a project item |
