# CallOps Lab: to-do list

Generated Wed Dec 16, 2026, 1:30 PM ET from `docs/requirements-matrix.md`. Matrix: 21 of 69 met, 27 partial, 21 not started.

Legend: 🔵 partial · ⬜ not started · **You** = needs your AWS/Azure login · **Claude** = repo work, no login

## Today (Wed Dec 16, from 1:30 PM; lab VMs auto-shut down at 7 PM)

| # | Task | Rows | Who | Time | Done |
|---|---|---|---|---|---|
| 1 | Finish Proxmox stages 2–3, then test: clone boots with an IP on VLAN 10; ZFS snapshot + rollback | V2, S3 (ZFS half) | You | 30 min | ☐ |
| 2 | Re-run `compliance_report.sh` after AWS Config re-checks (expect 12/13; public IP accepted as R5) | K3 | You | 5 min | ☐ |
| 3 | External nmap of callops-app: only 8000 open, only to admin IP | K2, Z1 | You | 5 min | ☐ |
| 4 | Evidence index: every met row has `evidence/<ID>/` | K6 | Claude | 20 min | ☐ |
| 5 | Managed identity + guest config for pve01 in the Proxmox Terraform (clears 6 ISO findings) | K4 | Claude writes, you apply | 15 min | ☐ |
| 6 | Check PowerShell scripts against "scripts run clean" | A3 | Claude | 10 min | ☐ |
| 7 | ESXi nested on Proxmox (stretch; ISO already on pve01) | V1 | You | 1–2 h | ☐ |
| 8 | Sync deck + artifact with final numbers; commit | D4 | Claude | 10 min | ☐ |
| 9 | Interview: 30-min deck run-through, 2-minute story of today | — | You | 30 min | ☐ |

## Whole project: every open requirement, by phase

### Cross-cutting

| Row | Requirement | Deliverable | Done when | Status | Done |
|---|---|---|---|---|---|
| D1 | Implementation plans | One per phase (scope, steps, risks, tests) | Plans in `docs/plans/` | 🔵 | ☐ |

### Phase 3: HA, backup, DR

| Row | Requirement | Deliverable | Done when | Status | Done |
|---|---|---|---|---|---|
| C5 | Cloud networking | Route tables, propagation, SG/NSG, private subnets, NAT design | Route table exports + traffic tests | 🔵 | ☐ |

### Phase 4: Hardening & compliance

| Row | Requirement | Deliverable | Done when | Status | Done |
|---|---|---|---|---|---|
| K3 | NIST | Azure Policy NIST 800-53 initiative + AWS Config conformance pack | Compliance % screenshot, fixes applied, re-scan | 🔵 | ☐ |
| K4 | ISO 27001 | Azure Policy ISO 27001 initiative | Compliance % + remediation | 🔵 | ☐ |

### Phase 5: Virtualization & servers

| Row | Requirement | Deliverable | Done when | Status | Done |
|---|---|---|---|---|---|
| V1 | VMware | ESXi 8 host + vCenter (60-day eval): datastore, port groups VLAN 10/20, template, snapshot | VM deployed from template on VLAN 10 pings gateway; snapshot + revert works (screenshots) | ⬜ | ☐ |
| V2 | Proxmox | Proxmox VE 8 with ZFS, tagged bridge, cloud-init template | VM clone boots and gets an IP on VLAN 10; ZFS snapshot + rollback works | 🔵 | ☐ |
| S3 | Storage | ZFS pool (Proxmox), NFS datastore for ESXi, EBS / Managed Disk snapshots | ESXi mounts NFS from Proxmox; disk snapshot restored in each cloud | 🔵 | ☐ |
| A3 | PowerShell | AD, Hyper-V VM creation, Windows hardening scripts | Scripts run clean | ⬜ | ☐ |

### Phase 6: Nexus fabric

| Row | Requirement | Deliverable | Done when | Status | Done |
|---|---|---|---|---|---|
| N1 | Cisco Nexus | 2 spine + 2 leaf Nexus 9000v (containerlab) | `show version`, configs in git | ⬜ | ☐ |
| N2 | OSPF | OSPF area 0 underlay | `show ip ospf neighbor` all FULL | ⬜ | ☐ |
| N3 | BGP | iBGP EVPN in the fabric + eBGP to firewalls and clouds | `show bgp l2vpn evpn summary` Established; cloud BGP up (cloud eBGP ✅ 2026-12-15) | 🔵 | ☐ |
| N4 | VLANs | VLAN 10 App, VLAN 20 Mgmt | Hosts on each VLAN reach their gateway | ⬜ | ☐ |
| N5 | VXLAN / EVPN | VNI 10010/10020, anycast gateway | `show nve peers` up; VM on leaf-1 reaches VM on leaf-2 at L2 | ⬜ | ☐ |

### Phase 7: Firewalls & Zero Trust

| Row | Requirement | Deliverable | Done when | Status | Done |
|---|---|---|---|---|---|
| C3b | Hybrid redundancy | **Both** AWS tunnels in use + Azure gateway **active-active** | Kill one tunnel → traffic continues; failover time measured | ⬜ | ☐ |
| C4 | Hybrid: DC ↔ cloud | FortiGate ⇄ AWS, Palo Alto ⇄ Azure, IPsec + BGP | VM on DC VLAN 10 reaches EC2 and the Azure VM by private IP | ⬜ | ☐ |
| N7 | DC interconnects | Border leaf → NGFW → IPsec/BGP to both clouds | Traceroute DC → cloud via border leaf + firewall | ⬜ | ☐ |
| N8 | Firewalls / VPNs | See F1–F4 | Per-row tests | ⬜ | ☐ |
| F1 | Fortinet | FortiGate-VM: zones, policies, IPS, IPsec to AWS | Policy hit counts; IPS blocks test signature (EICAR / test URL) | ⬜ | ☐ |
| F2 | Palo Alto | VM-Series: zones, App-ID, threat profile, IPsec to Azure | App-ID log shows app-based allow/deny | ⬜ | ☐ |
| F3 | NGFW segmentation | VLAN 10 ↔ 20 deny-by-default, only required ports allowed | Allowed port passes, disallowed port blocked and logged | ⬜ | ☐ |
| F4 | VPNs | Cloud ↔ cloud + DC ↔ cloud IPsec | See C3 (✅), C4 | 🔵 | ☐ |
| Z1 | Zero Trust | No implicit trust: identity-based access, micro-segmentation, no public admin ports | nmap from internet shows only app port to admin IP; no SSH/RDP open | 🔵 | ☐ |
| Z3 | Segmentation | SG/NSG + VLAN + firewall zones | Covered by F3 + SG/NSG tests | 🔵 | ☐ |
| K2 | Security validation | Post-change validation checklist + external nmap + firewall rule tests | Signed checklist per change | ⬜ | ☐ |
| P3 | SE & Security handoffs | Design review checklist, security sign-off form | Filled for C4 / F1–F2 | 🔵 | ☐ |

### Phase 8: Migrations & cutovers

| Row | Requirement | Deliverable | Done when | Status | Done |
|---|---|---|---|---|---|
| M1 | DC migration | ESXi → Proxmox VM move (OVF export, qm importovf) | VM runs on Proxmox, same app check passes | ⬜ | ☐ |
| M2 | Hardware refresh | Drain host, migrate VMs, decommission "old" host | Zero app downtime during move (log) | ⬜ | ☐ |
| M3 | Cloud migration | DC VM → AWS (VM Import / AWS MGN) and Hyper-V VM → Azure (VHD) | Migrated VMs boot and pass smoke test in cloud | ⬜ | ☐ |
| M4 | Cutovers | Blue/green v1 → v2 behind ALB with MOP | Cutover in window, rollback rehearsed, timings logged | ⬜ | ☐ |
| D2 | MOPs | MOP template + MOPs for VPN build, cutover, migration | Each MOP executed as written | 🔵 | ☐ |
| D3 | Rollback | Rollback step for every MOP step, at least one rollback actually run | Rollback log | 🔵 | ☐ |
| P1 | Customer communication | Change notification + post-change report templates, used for M4 | Filled examples | 🔵 | ☐ |
| P4 | Global Ops | US ⇄ India shift handoff template, runbook | Template exists; used after cutover | 🔵 | ☐ |

### Phase 9: Productize as toolkit

| Row | Requirement | Deliverable | Done when | Status | Done |
|---|---|---|---|---|---|
| K6 | Compliance evidence | `evidence/` folder per requirement ID | Folder complete | ⬜ | ☐ |
| M5 | Complex deployments | Full hybrid stack rebuilt from code in one run | Teardown → rebuild time recorded | ⬜ | ☐ |
| D4 | Documentation | README, architecture brief, runbook, topology, deck | Reviewed and current | 🔵 | ☐ |
| A1 | Terraform | aws, azure, vpn, ai stacks → reusable modules + remote state | `terraform validate` in CI; module used twice | 🔵 | ☐ |
| A5 | Standardization / IaC | Naming + tagging standard, CI gate on every change | CI green; tag policy enforced | 🔵 | ☐ |

## Outside the lab

| Item | Next step | Done |
|---|---|---|
| X2 Certifications | Start AWS SAA or AZ-104 | ☐ |
| ConnX technical interview | Deck run-through + mock interview | ☐ |
