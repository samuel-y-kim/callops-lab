# CallOps Lab: architecture brief and topology

Status 2026-12-17. Source of truth for what is built and proven: [`requirements-matrix.md`](requirements-matrix.md).
Dashed parts in the diagram are designed but not built yet (firewall phase, see the design review in
[`reviews/phase7-firewall-design-review.md`](reviews/phase7-firewall-design-review.md)).

## Topology

```mermaid
flowchart LR
  subgraph AWS["AWS us-east-1 · VPC 10.20.0.0/16"]
    direction TB
    AWSPUB["public 10.20.1.0/24<br/>EC2 app :8000 (SG: admin /32)<br/>ALB + ASG across 2 AZs (HA stack)"]
    AWSPRIV["private 10.20.2.0/24<br/>route 0/0 → NAT (C5 test, on demand)"]
    VGW["VPN gateway<br/>ASN 64512"]
    AWSOPS["AWS Backup · Config (13 rules)<br/>flow logs · SSM (no SSH)"]
  end

  subgraph AZ["Azure eastus · VNet 10.30.0.0/16"]
    direction TB
    APP["callops-app-subnet 10.30.1.0/24<br/>callops-vm :8000 (NSG: admin /32)<br/>LB + scale set (HA stack)"]
    GW["GatewaySubnet 10.30.255.0/27<br/>VpnGw1AZ · ASN 65515"]
    AZOPS["Recovery Services · Azure Policy NIST + ISO<br/>Log Analytics · OpenAI (keyless)"]
    subgraph DC["callops-dc-subnet 10.30.5.0/24 · the on-prem DC"]
      DCHOST["DCHOST01 10.30.5.10<br/>Hyper-V + AD DS callops.lab<br/>SRV01 (domain member)"]
      subgraph PVE["pve01 10.30.5.20 · Proxmox VE 9 · ZFS tank · nested KVM"]
        VLAN10["VLAN 10 App 192.168.110.0/24<br/>app01 · migrated m1-app"]
        VLAN20["VLAN 20 Mgmt 192.168.120.0/24<br/>switch mgmt · esxi01 .60"]
        ESXI["nested ESXi 8<br/>NFS datastore from ZFS"]
        subgraph FAB["Nexus 9300v fabric · OSPF + iBGP EVPN AS 65001"]
          S1["spine1 (RR)"]
          S2["spine2 (RR)"]
          L1["leaf1 VTEP<br/>h1 VLAN 10"]
          L2["leaf2 border VTEP<br/>h2 VLAN 10 · h3 VLAN 20"]
        end
      end
    end
  end

  TM["Traffic Manager<br/>AWS primary → Azure, 35 s"]
  FGT["FortiGate-VM (planned)"]
  PAN["Palo Alto VM-Series (planned)"]

  VGW <-->|"IPsec + eBGP, verified Dec 15 (C3)"| GW
  TM --> AWSPUB
  TM --> APP
  S1 --- L1
  S1 --- L2
  S2 --- L1
  S2 --- L2
  L1 <-.->|"VXLAN VNI 10010 / 10020, L3 VNI 50999"| L2
  ESXI --- VLAN20
  L2 -.-> FGT
  L2 -.-> PAN
  FGT -.->|"IPsec + BGP (C4, F1)"| VGW
  PAN -.->|"IPsec + BGP (C4, F2)"| GW
```

## Design choices

| Area | Choice | Why |
|---|---|---|
| "On-prem" DC | Runs as nested virtualization in Azure (DCHOST01, pve01) | No hardware needed; costs only while running (auto-shutdown 7 PM ET); everything is rebuilt from Terraform + scripts |
| Hypervisors | Hyper-V (Windows/AD), Proxmox (Linux, ZFS, VLANs), ESXi nested in Proxmox | Covers all three platforms in the job description; ESXi guests cannot power on at the third nesting level (documented limit, V1) |
| DC network | Nexus 9300v leaf-spine with VXLAN EVPN, anycast gateway | Same design as a modern DC fabric; border leaf is the hand-off point for the firewalls |
| Clouds | AWS and Azure, identical app container, same smoke test | Proves portability; cross-cloud failover by Traffic Manager |
| Hybrid | Site-to-site IPsec with BGP, no static routes | Routes follow failures without manual change |
| Access | No SSH/RDP from the internet: SSM on AWS, run-command on Azure, admin /32 on the app port only | Zero Trust row Z1; verified by external nmap |
| Security | CIS baseline by Ansible; Checkov + Trivy block CI; Azure Policy NIST/ISO + AWS Config; risk register for every accepted finding | Scan → fix → accept with reason → re-scan (K1–K6) |
| IaC | 14 Terraform stacks, shared `modules/lab-network`, S3 remote state with locking (first stack), tags enforced | Repeatable builds and teardown; A1/A5 |
| Change | MOPs with a rollback per step, change notice, post-change report, shift handoff | How changes run in production (D2, D3, P1, P4) |

## Proven numbers

| What | Result | Row |
|---|---|---|
| Crash failover | AWS ALB + ASG 13 s, Azure LB + scale set 10 s | H1, N6 |
| Cross-cloud failover | AWS → Azure 35 s, 0 errors; alert in 4 min 50 s | H3, H5 |
| Restore | AWS 42 s, Azure 3 min 45 s | H3 |
| Blue/green release | 672 requests, 0 failed; rollback 16.7 s | M4 |
| Hardware refresh | t3.micro → t3.small, 1,474 requests, 0 failed | M2 |
| Cloud migration | DC VM booted in AWS (VM Import) and Azure (VHD) | M3 |
| Fabric | OSPF 8/8 FULL, EVPN up, host-to-host across VXLAN 5/5 | N1–N5 |
| Hardening | Lynis 69 → 75; Checkov 39 → 0 open | Z4, K1 |
