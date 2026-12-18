# Phase 2: Hybrid VPN + AI

Generated 2026-12-18 from `docs/requirements-matrix.md`. **5 requirement rows: 5 met, 0 partial, 0 built but untested, 0 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R4 | AWS, Azure, hybrid connectivity | See C1–C4 | Per-row tests **2026-12-17:** C1–C4 all met (C4 2026-12-17 via the DC edge). | ✅ Met |
| C3 | Hybrid: cloud ↔ cloud | AWS VGW ⇄ Azure VpnGw1AZ, IPsec + eBGP 64512/65515 | Tunnel UP, BGP Connected, routes learned both sides, private ping + curl. **PASS 2026-12-15:** tunnel 1 UP, BGP Connected, 10.20/16 ⇄ 10.30/16 learned, 4/4 ping 5.5 ms avg, curl 200 (`evidence/C3/`) | ✅ Met |
| C5 | Cloud networking | Route tables, propagation, SG/NSG, private subnets, NAT design | Route table exports + traffic tests **2026-12-16 route export** (`evidence/C5/routes-20261216-*.txt`): AWS lab VPC 10.20.0.0/16 = 1 public RT (0.0.0.0/0 → IGW) + unused main RT; Azure callops-vm effective routes = VnetLocal 10.30.0.0/16 + Internet default. No VPN-learned routes on either side (VPN gateways not deployed right now), no private subnet/NAT yet. **Private subnet + NAT PASS 2026-12-17 09:38 (`terraform/natdemo`, `scripts/c5_nat_test.sh`, `evidence/C5/nat-test-20261217-092834.txt`):** callops-private got its own route table 0.0.0.0/0 → NAT gateway in callops-public (public RT still → IGW); test host there has no public IP and no inbound rule, registered with SSM through the NAT, and its egress IP = the NAT Elastic IP; SG allows 443 out only, so HTTP 80 out is blocked. Stack destroyed after the test (NAT ~$32/month). **VPN-learned routes PASS 2026-12-17 13:01 (`evidence/C5/routes-vpn-20261217-121647.txt`):** with the active-active VPN up, AWS callops-public-rt has 10.30.0.0/16 → VGW (origin EnableVgwRoutePropagation); Azure callops-vm effective routes have 10.20.0.0/16 → VirtualNetworkGateway with next hops 10.30.255.4 and 10.30.255.5 (both instances); the gateway learned 10.20.0.0/16 over eBGP from 169.254.21.5/22.5 (AS 64512). | ✅ Met |
| N3 | BGP | iBGP EVPN in the fabric + eBGP to firewalls and clouds | `show bgp l2vpn evpn summary` Established; cloud BGP up (cloud eBGP ✅ 2026-12-15) **2026-12-16:** Fabric iBGP EVPN (spine RR) written, not yet run. **Fabric PASS 17:46:** iBGP EVPN AS 65001, both leaves Established to both spine RRs, 5–7 prefixes each (`evidence/N1/nexus-summary-20261216-174619.txt`). Remaining: eBGP to firewalls (firewall phase). **PASS 2026-12-17 (eBGP to the DC edge):** border leaf2 Eth1/5 (VRF TENANT, 172.31.255.1/30) ⇄ edge1 (FRR, AS 65100) Established; leaf2 advertises 172.16.10/24 + 172.16.20/24, edge1 advertises 10.30/16 + 10.20/16; leaf1 learns 10.30/16 from leaf2 as an EVPN type-5 route over VXLAN (L3 VNI 50999) (`evidence/N7/edge-build-20261217-144717.txt`, `scripts/edge_up.sh`). Cloud eBGP ✅ (C3/C3b). Firewall-vendor peering (FortiGate) follows F1. | ✅ Met |
| F4 | VPNs | Cloud ↔ cloud + DC ↔ cloud IPsec | See C3 (✅), C4 **2026-12-18:** DC ↔ cloud IPsec through the FortiGate to AWS and to the Palo Alto in Azure, BGP 3/3 established (`evidence/F1/fw-test-20261218-011818.txt`); cloud ↔ cloud C3 ✅; DC ↔ cloud C4 ✅. | ✅ Met |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | ✅ |
