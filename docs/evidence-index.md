# Evidence index (K6)

Every met (✅) and partial (🔵) requirement with the evidence files behind it. Generated 2026-12-16 from `docs/requirements-matrix.md` and `evidence/`.

Met rows: 21. With a runtime evidence file: 13. Backed by repo deliverables only (code/docs/config in git): 8 (R6, S4, C1, C2, H4, K5, A4, P2).

| Row | Requirement | Status | Evidence |
|---|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 | repo deliverable |
| R2 | Compute, storage, networking, cloud | 🔵 | repo deliverable |
| R3 | VMware, Proxmox, Hyper-V | 🔵 | repo deliverable |
| R4 | AWS, Azure, hybrid connectivity | 🔵 | repo deliverable |
| R5 | NGFW, VPNs, segmentation, Zero Trust | 🔵 | repo deliverable |
| R6 | HA, backup, DR, business continuity | ✅ | repo deliverable |
| R8 | Hardening, vulnerability remediation, security validation, compliance | 🔵 | repo deliverable |
| R9 | Implementation plans, MOPs, rollback, documentation | 🔵 | repo deliverable |
| R10 | Work with SE, Security, PMO, customers, Global Ops | 🔵 | repo deliverable |
| R11 | Automation & standardization | 🔵 | repo deliverable |
| V2 | Proxmox | 🔵 | `evidence/V2/proxmox-20261216-095336.txt`<br>`evidence/V2/proxmox-20261216-103108.txt`<br>`evidence/V2/proxmox-20261216-132905.txt`<br>`evidence/V2/proxmox-20261216-133849.txt` |
| V3 | Hyper-V | ✅ | `evidence/V3/hyperv-vm-20261216-081219.txt`<br>`evidence/V3/member-verify-20261216-082615.txt` |
| S1 | Windows servers | ✅ | `evidence/S1/ad-net-dhcp-gpo-20261216-081050.txt`<br>`evidence/V3/member-verify-20261216-082615.txt` |
| S2 | Linux servers | ✅ | `evidence/A2/ansible-cis-20261216-080510.txt` |
| S3 | Storage | 🔵 | repo deliverable |
| S4 | Compute | ✅ | repo deliverable |
| C1 | AWS | ✅ | repo deliverable |
| C2 | Azure | ✅ | repo deliverable |
| C3 | Hybrid: cloud ↔ cloud | ✅ | `evidence/C3/vpn-verify-20261215-0906.txt` |
| C5 | Cloud networking | 🔵 | repo deliverable |
| N3 | BGP | 🔵 | repo deliverable |
| N6 | Load balancing | ✅ | `evidence/N6/azure-lb-crash-20261216-011209-run1.txt`<br>`evidence/N6/azure-lb-crash-20261216-011253-run2-INVALID.txt`<br>`evidence/N6/azure-lb-crash-20261216-011850.txt` |
| F4 | VPNs | 🔵 | repo deliverable |
| Z1 | Zero Trust | 🔵 | repo deliverable |
| Z2 | IAM | ✅ | `evidence/K/ai-keyless-20261216-0714.txt`<br>`evidence/K/compliance-20261216-085853.txt` |
| Z3 | Segmentation | 🔵 | repo deliverable |
| Z4 | Hardening | ✅ | `evidence/Z4/linux-lynis-20261216-092653.txt`<br>`evidence/Z4/windows-cis-20261216-085812.txt`<br>`evidence/Z4/windows-pwpolicy-20261216-101805.txt` |
| H1 | HA | ✅ | `evidence/H1/ha-crash-20261215-2353.txt`<br>`evidence/H1/ha-crash-20261216-0834.txt`<br>`evidence/H1/ha-failover-20261215-2327.txt`<br>`evidence/H1/ha-graceful-20261215-2347.txt`<br>`evidence/H1/ha-graceful-20261216-0828.txt` |
| H2 | Backup | ✅ | `evidence/H2/backup-ondemand-20261216-012610.txt` |
| H3 | DR | ✅ | `evidence/H3/aws-restore-20261216-053025.txt`<br>`evidence/H3/azure-restore-20261216-054248-ABORTED-script-bug.txt`<br>`evidence/H3/azure-restore-20261216-054904.txt`<br>`evidence/H3/crosscloud-failover-20261216-062317.txt` |
| H4 | Business continuity | ✅ | repo deliverable |
| H5 | Monitoring | ✅ | `evidence/H3/crosscloud-failover-20261216-062317.txt` |
| K1 | Vulnerability remediation | ✅ | `evidence/K/checkov-20261216-083218.txt`<br>`evidence/K/os-patch-scan-20261216-084229.txt` |
| K3 | NIST | 🔵 | `evidence/K/compliance-20261216-085853.txt`<br>`evidence/K/compliance-20261216-132654.txt` |
| K4 | ISO 27001 | 🔵 | repo deliverable |
| K5 | SOC 2 | ✅ | repo deliverable |
| D1 | Implementation plans | 🔵 | repo deliverable |
| D2 | MOPs | 🔵 | repo deliverable |
| D3 | Rollback | 🔵 | `evidence/D3/rollback-drill-20261216-081654.txt` |
| D4 | Documentation | 🔵 | repo deliverable |
| A1 | Terraform | 🔵 | repo deliverable |
| A2 | Ansible | ✅ | `evidence/A2/ansible-cis-20261216-080510.txt`<br>`evidence/A2/ansible-deploy-20261216-081055.txt` |
| A4 | Python | ✅ | repo deliverable |
| A5 | Standardization / IaC | 🔵 | repo deliverable |
| P1 | Customer communication | 🔵 | repo deliverable |
| P2 | PMO | ✅ | repo deliverable |
| P3 | SE & Security handoffs | 🔵 | repo deliverable |
| P4 | Global Ops | 🔵 | repo deliverable |
