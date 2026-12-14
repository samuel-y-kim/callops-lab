# CallOps Lab — Project Plan v3 (mapped to the ConnX Senior Data Center & Cloud Deployment Engineer JD)

Status: ✅ done · 🔧 code written · ⬜ to build · ⚠️ simulated

## 1. Virtualization & private cloud
| JD item | Deliverable | Status |
|---|---|---|
| VMware | ESXi (nested on the Proxmox host), 60-day vSphere evaluation license | ⬜ |
| Proxmox | Proxmox VE host on an Azure nested-virtualization VM (D-series) | ⬜ |
| Hyper-V | Windows Server VM on Azure with the Hyper-V role (nested virt) | ⬜ |
| Private cloud | Proxmox + ESXi = the "private data center" site (10.40.0.0/16) | ⬜ |

## 2. Compute, storage, servers
| JD item | Deliverable | Status |
|---|---|---|
| Compute | EC2 ✅, Azure VM ⬜ (subscription VM unlock pending), Proxmox/ESXi VMs ⬜ | 🟡 |
| Storage | ZFS, VMFS, EBS, Azure Managed Disk, S3 | ⬜ |
| Windows servers | Windows Server: AD DS, DNS, Hyper-V via PowerShell | ⬜ |
| Linux servers | Ubuntu / Amazon Linux via Ansible | 🟡 |

## 3. Cloud & hybrid
| JD item | Deliverable | Status |
|---|---|---|
| AWS | VPC/EC2/IAM/SSM ✅; ALB, ASG (2 AZs), S3, AWS Backup ⬜ | 🟡 |
| Azure | VNet/NSG 🔧, VM ⬜, VPN gateway 🔧, OpenAI 🔧, Azure Policy ⬜ | 🟡 |
| Hybrid connectivity / DCI | IPsec + BGP: DC ↔ Azure ↔ AWS | 🔧 |

## 4. Networking
| JD item | Deliverable | Status |
|---|---|---|
| Cisco Nexus | 2× Nexus 9000v leafs + spine (real NX-OS) on the Proxmox host | ⬜ |
| BGP / OSPF | OSPF underlay, BGP EVPN overlay, BGP over VPNs | ⬜ |
| VLANs / VXLAN / EVPN | VLAN 10 (Linux), VLAN 20 (Windows) mapped to VXLAN VNIs | ⬜ |
| Load balancing | AWS ALB | ⬜ |

## 5. Security
| JD item | Deliverable | Status |
|---|---|---|
| Fortinet | FortiGate-VM (data center edge, IPsec + BGP) | ⬜ |
| Palo Alto | VM-Series on Azure (Marketplace, hourly license) | ⬜ |
| NGFW / VPN / segmentation | Firewall zones, IPS/app-ID policies, VLAN/subnet isolation | ⬜ |
| Zero Trust / IAM | SSM no-SSH ✅, IAM roles ✅, Entra RBAC, AD, deny-by-default | 🟡 |
| Hardening / vuln remediation / validation | Ansible CIS (Linux), PowerShell (Windows), Trivy, Checkov, port scans | ⬜ |

## 6. Compliance
| JD item | Deliverable | Status |
|---|---|---|
| NIST | Azure Policy NIST SP 800-53 initiative + AWS Config NIST conformance pack | ⬜ |
| ISO 27001 | Azure Policy ISO 27001 initiative + controls mapping | ⬜ |
| SOC 2 | Controls mapping doc | ⬜ |

## 7. Resilience & operations
| JD item | Deliverable | Status |
|---|---|---|
| HA / redundancy | ALB + ASG across 2 AZs; dual leafs; k8s replicas ✅ | 🟡 |
| Backup / DR / continuity | AWS Backup, ZFS/Proxmox backups, DR runbook (RTO/RPO), restore + failover tests | ⬜ |
| Monitoring | Prometheus/Grafana ✅ → extended to all sites | 🟡 |

## 8. Migrations & changes
| JD item | Deliverable | Status |
|---|---|---|
| DC migrations | VM migration Proxmox → ESXi, Proxmox → cloud | ⬜ |
| Hardware refresh | Move VMs to new host/storage | ⚠️ simulated (no physical hardware) |
| Cloud migrations | Azure region migration (real, done 2026-12-14) | ✅ |
| Production cutovers | Blue/green behind ALB with rollback | ⬜ |
| MOPs / rollback / docs | MOPs for VPN + blue/green; runbook ✅ | 🟡 |

## 9. Automation
| JD item | Deliverable | Status |
|---|---|---|
| Terraform | All cloud resources ✅ / expanding | 🟡 |
| Ansible / PowerShell / Python | Linux config, Windows config, app + scripts ✅ | 🟡 |
| Standardization | Tags, CI checks ✅, remote state ⬜ | 🟡 |

## 10. Collaboration
Change-request template, customer status updates, US ⇄ India handoff ✅, incident log ✅.

## 11. Outside project scope
8–15 years experience · certifications (AWS/Azure, VCP, CCNP DC, Fortinet NSE/FCP/FCSS) · on-site Plainsboro + travel · US work authorization.

## Cost guardrails
Azure: pay-as-you-go with $200 credit (to 2027-01-13), $10 budget alert. AWS: free plan ($24 credit; Marketplace blocked).
Everything is build → test → destroy the same session. Biggest hourly items: Palo Alto VM-Series, Proxmox host sized for Nexus 9000v + ESXi, VPN gateways.

## Current blocker
Azure VM creation: subscription upgraded to PayAsYouGo (2026-12-14 18:12 ET); waiting for VM-size restrictions to lift.
