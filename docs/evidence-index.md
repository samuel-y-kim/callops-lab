# Evidence index (K6)

Every met (✅) and partial (🔵) requirement with the evidence files behind it. Generated 2026-12-18 from `docs/requirements-matrix.md` and `evidence/` by `scripts/evidence_index.py`. Do not edit by hand.

Met rows: 69. With a runtime evidence file: 44. Backed by repo deliverables only (code/docs/config in git): 25 (R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, S4, C1, C2, N8, H4, K5, K6, D1, D4, A4, P1, P2, P3, P4).

| Row | Requirement | Status | Evidence |
|---|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | ✅ | repo deliverable |
| R2 | Compute, storage, networking, cloud | ✅ | repo deliverable |
| R3 | VMware, Proxmox, Hyper-V | ✅ | repo deliverable |
| R4 | AWS, Azure, hybrid connectivity | ✅ | repo deliverable |
| R5 | NGFW, VPNs, segmentation, Zero Trust | ✅ | repo deliverable |
| R6 | HA, backup, DR, business continuity | ✅ | repo deliverable |
| R7 | DC migrations, hardware refresh, cloud migrations, cutovers | ✅ | repo deliverable |
| R8 | Hardening, vulnerability remediation, security validation, compliance | ✅ | repo deliverable |
| R9 | Implementation plans, MOPs, rollback, documentation | ✅ | repo deliverable |
| R10 | Work with SE, Security, PMO, customers, Global Ops | ✅ | repo deliverable |
| R11 | Automation & standardization | ✅ | repo deliverable |
| V1 | VMware | ✅ | `evidence/V1/esxi-build-20261216-152528.txt`<br>`evidence/V1/esxi-build-20261216-152650.txt`<br>`evidence/V1/esxi-build-20261216-161030.txt`<br>`evidence/V1/esxi-build-20261216-165729.txt`<br>`evidence/V1/esxi-build-20261216-170343.txt`<br>`evidence/V1/esxi-build-20261216-173415.txt`<br>`evidence/V1/esxi-build-20261216-194029.txt`<br>`evidence/V1/esxi-build-20261217-124055.txt`<br>`evidence/V1/esxi-check-20261216-172122.txt`<br>`evidence/V1/esxi-check-20261216-174510.txt`<br>`evidence/V1/esxi-check-20261216-182547.txt`<br>`evidence/V1/esxi-check-20261217-130533.txt`<br>`evidence/V1/esxi-vm-20261216-194429.txt`<br>`evidence/V1/esxi-vm-20261216-195718.txt`<br>`evidence/V1/stage-images-20261216-092303.txt`<br>`evidence/V1/stage-images-20261216-103550.txt`<br>`evidence/V1/stage-images-20261217-120059.txt` |
| V2 | Proxmox | ✅ | `evidence/V2/proxmox-20261216-095336.txt`<br>`evidence/V2/proxmox-20261216-103108.txt`<br>`evidence/V2/proxmox-20261216-132905.txt`<br>`evidence/V2/proxmox-20261216-133849.txt`<br>`evidence/V2/proxmox-20261216-134635.txt`<br>`evidence/V2/proxmox-20261216-135939.txt`<br>`evidence/V2/proxmox-20261216-151108.txt`<br>`evidence/V2/proxmox-20261216-165524.txt`<br>`evidence/V2/proxmox-20261216-170048.txt`<br>`evidence/V2/proxmox-20261216-182417.txt`<br>`evidence/V2/proxmox-20261217-115513.txt` |
| V3 | Hyper-V | ✅ | `evidence/V3/hyperv-vm-20261216-081219.txt`<br>`evidence/V3/hyperv-vm-20261217-112953.txt`<br>`evidence/V3/member-verify-20261216-082615.txt`<br>`evidence/V3/member-verify-20261217-124820.txt` |
| S1 | Windows servers | ✅ | `evidence/S1/ad-net-dhcp-gpo-20261216-081050.txt`<br>`evidence/S1/ad-net-dhcp-gpo-20261217-112846.txt`<br>`evidence/V3/member-verify-20261216-082615.txt` |
| S2 | Linux servers | ✅ | `evidence/A2/ansible-cis-20261216-080510.txt` |
| S3 | Storage | ✅ | `evidence/S3/azdisk-restore-20261216-135212.txt`<br>`evidence/S3/ebs-restore-20261216-134434.txt`<br>`evidence/V1/esxi-check-20261216-174510.txt` |
| S4 | Compute | ✅ | repo deliverable |
| C1 | AWS | ✅ | repo deliverable |
| C2 | Azure | ✅ | repo deliverable |
| C3 | Hybrid: cloud ↔ cloud | ✅ | `evidence/C3/vpn-verify-20261215-0906.txt` |
| C3b | Hybrid redundancy | ✅ | `evidence/C3b/failover-20261217-121647.txt` |
| C4 | Hybrid: DC ↔ cloud | ✅ | `evidence/C4/c4-20261217-151951.txt` |
| C5 | Cloud networking | ✅ | `evidence/C5/nat-test-20261217-092834.txt`<br>`evidence/C5/routes-20261216-134003.txt`<br>`evidence/C5/routes-vpn-20261217-121647.txt` |
| N1 | Cisco Nexus | ✅ | `evidence/N1/nexus-build-20261216-151815.txt`<br>`evidence/N1/nexus-build-20261216-160955.txt`<br>`evidence/N1/nexus-build-20261216-165653.txt`<br>`evidence/N1/nexus-build-20261216-170234.txt`<br>`evidence/N1/nexus-build-20261216-172324.txt`<br>`evidence/N1/nexus-build-20261216-172616.txt`<br>`evidence/N1/nexus-build-20261217-123059.txt`<br>`evidence/N1/nexus-check-20261216-152407.txt`<br>`evidence/N1/nexus-check-20261216-153511.txt`<br>`evidence/N1/nexus-check-20261216-172015.txt`<br>`evidence/N1/nexus-check-20261216-174404.txt`<br>`evidence/N1/nexus-check-20261216-182634.txt`<br>`evidence/N1/nexus-hostping-20261216-224406.txt`<br>`evidence/N1/nexus-summary-20261216-174619.txt`<br>`evidence/N1/nexus-summary-20261216-182822.txt`<br>`evidence/N1/nexus-summary-20261217-130426.txt`<br>`evidence/N1/nexus-summary-20261217-143118.txt` |
| N2 | OSPF | ✅ | `evidence/N1/nexus-summary-20261216-174619.txt` |
| N3 | BGP | ✅ | `evidence/N1/nexus-summary-20261216-174619.txt`<br>`evidence/N7/edge-build-20261217-144717.txt` |
| N4 | VLANs | ✅ | `evidence/N1/nexus-check-20261216-174404.txt` |
| N5 | VXLAN / EVPN | ✅ | `evidence/N1/nexus-check-20261216-174404.txt`<br>`evidence/N1/nexus-hostping-20261216-224406.txt` |
| N6 | Load balancing | ✅ | `evidence/N6/azure-lb-crash-20261216-011209-run1.txt`<br>`evidence/N6/azure-lb-crash-20261216-011253-run2-INVALID.txt`<br>`evidence/N6/azure-lb-crash-20261216-011850.txt` |
| N7 | DC interconnects | ✅ | `evidence/N7/edge-build-20261217-144717.txt`<br>`evidence/N7/edge-build-20261217-202544.txt`<br>`evidence/N7/edge-build-20261217-231251.txt`<br>`evidence/N7/edge-test-20261217-151636.txt`<br>`evidence/N7/edge-test-20261217-160644.txt`<br>`evidence/N7/edge-test-20261218-004252.txt`<br>`evidence/N7/edge-test-20261218-005956.txt` |
| N8 | Firewalls / VPNs | ✅ | repo deliverable |
| F1 | Fortinet | ✅ | `evidence/F1/fw-test-20261218-011818.txt`<br>`evidence/F1/fw-up-20261217-215541.txt`<br>`evidence/F1/fw-up-20261217-221124.txt`<br>`evidence/F1/fw-up-20261217-223727.txt`<br>`evidence/F1/fw-up-20261217-225546.txt`<br>`evidence/F1/fw-up-20261217-234051.txt` |
| F2 | Palo Alto | ✅ | `evidence/F1/fw-test-20261218-011818.txt` |
| F3 | NGFW segmentation | ✅ | `evidence/N7/edge-test-20261217-160644.txt`<br>`evidence/N7/edge-test-20261218-005956.txt` |
| F4 | VPNs | ✅ | `evidence/F1/fw-test-20261218-011818.txt` |
| Z1 | Zero Trust | ✅ | `evidence/K2/nmap-20261216-133705.txt`<br>`evidence/K2/nmap-20261216-133721.txt`<br>`evidence/K2/nmap-azure-20261216-135706.txt`<br>`evidence/K2/nmap-dchost-20261216-142121.txt` |
| Z2 | IAM | ✅ | `evidence/K/ai-keyless-20261216-0714.txt`<br>`evidence/K/compliance-20261216-085853.txt` |
| Z3 | Segmentation | ✅ | `evidence/N7/edge-test-20261217-151636.txt`<br>`evidence/N7/edge-test-20261217-160644.txt` |
| Z4 | Hardening | ✅ | `evidence/Z4/linux-lynis-20261216-092653.txt`<br>`evidence/Z4/windows-cis-20261216-085812.txt`<br>`evidence/Z4/windows-pwpolicy-20261216-101805.txt` |
| H1 | HA | ✅ | `evidence/H1/ha-crash-20261215-2353.txt`<br>`evidence/H1/ha-crash-20261216-0834.txt`<br>`evidence/H1/ha-failover-20261215-2327.txt`<br>`evidence/H1/ha-graceful-20261215-2347.txt`<br>`evidence/H1/ha-graceful-20261216-0828.txt` |
| H2 | Backup | ✅ | `evidence/H2/backup-ondemand-20261216-012610.txt` |
| H3 | DR | ✅ | `evidence/H3/aws-restore-20261216-053025.txt`<br>`evidence/H3/azure-restore-20261216-054248-ABORTED-script-bug.txt`<br>`evidence/H3/azure-restore-20261216-054904.txt`<br>`evidence/H3/crosscloud-failover-20261216-062317.txt` |
| H4 | Business continuity | ✅ | repo deliverable |
| H5 | Monitoring | ✅ | `evidence/H3/crosscloud-failover-20261216-062317.txt` |
| K1 | Vulnerability remediation | ✅ | `evidence/K/checkov-20261216-083218.txt`<br>`evidence/K/os-patch-scan-20261216-084229.txt` |
| K2 | Security validation | ✅ | `evidence/F1/fw-test-20261218-011818.txt`<br>`evidence/K2/nmap-20261216-133705.txt`<br>`evidence/K2/nmap-20261216-133721.txt`<br>`evidence/K2/nmap-azure-20261216-135706.txt`<br>`evidence/K2/nmap-dchost-20261216-142121.txt`<br>`evidence/N7/edge-test-20261217-160644.txt` |
| K3 | NIST | ✅ | `evidence/K/compliance-20261216-085853.txt`<br>`evidence/K/compliance-20261216-132654.txt`<br>`evidence/K/compliance-20261216-150717.txt`<br>`evidence/K/compliance-20261217-095333.txt` |
| K4 | ISO 27001 | ✅ | `evidence/K/compliance-20261216-150717.txt` |
| K5 | SOC 2 | ✅ | repo deliverable |
| K6 | Compliance evidence | ✅ | repo deliverable |
| M1 | DC migration | ✅ | `evidence/M1/esxi-move-20261216-201425.txt`<br>`evidence/M1/esxi-move-20261216-202803.txt` |
| M2 | Hardware refresh | ✅ | `evidence/M2/hw-refresh-20261216-204157.txt` |
| M3 | Cloud migration | ✅ | `evidence/M3/m3-migrate-20261216-210717.txt`<br>`evidence/M3/m3-migrate-20261216-221353.txt` |
| M4 | Cutovers | ✅ | `evidence/M4/bluegreen-20261216-143133.txt`<br>`evidence/M4/bluegreen-20261216-151042.txt` |
| M5 | Complex deployments | ✅ | `evidence/M5/cache-test-20261217-141119.txt`<br>`evidence/M5/m5-summary-20261217.txt`<br>`evidence/M5/rebuild-20261217-103411.txt`<br>`evidence/M5/rebuild-20261217-104022.txt`<br>`evidence/M5/rebuild-20261217-104807.txt`<br>`evidence/M5/rebuild-20261217-114717.txt` |
| D1 | Implementation plans | ✅ | repo deliverable |
| D2 | MOPs | ✅ | `evidence/M4/bluegreen-20261216-151042.txt` |
| D3 | Rollback | ✅ | `evidence/D3/rollback-drill-20261216-081654.txt`<br>`evidence/M4/bluegreen-20261216-151042.txt` |
| D4 | Documentation | ✅ | repo deliverable |
| A1 | Terraform | ✅ | `evidence/A1/modules-remote-state-20261217-095621.txt` |
| A2 | Ansible | ✅ | `evidence/A2/ansible-cis-20261216-080510.txt`<br>`evidence/A2/ansible-deploy-20261216-081055.txt` |
| A3 | PowerShell | ✅ | `evidence/A3/psscriptanalyzer-20261216-135953.txt` |
| A4 | Python | ✅ | repo deliverable |
| A5 | Standardization / IaC | ✅ | `evidence/A5/tag-audit-20261216-140049.txt`<br>`evidence/A5/tag-audit-20261217-092719.txt` |
| P1 | Customer communication | ✅ | repo deliverable |
| P2 | PMO | ✅ | repo deliverable |
| P3 | SE & Security handoffs | ✅ | repo deliverable |
| P4 | Global Ops | ✅ | repo deliverable |
