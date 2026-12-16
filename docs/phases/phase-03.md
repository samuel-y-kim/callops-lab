# Phase 3: HA, backup, DR

Generated 2026-12-16 from `docs/requirements-matrix.md`. **9 requirement rows: 7 met, 2 partial, 0 built but untested, 0 not started.**

| ID | Requirement | Deliverable | Acceptance test / evidence | Status |
|---|---|---|---|---|
| R6 | HA, backup, DR, business continuity | See H1–H5 | Per-row tests | ✅ Met |
| S3 | Storage | ZFS pool (Proxmox), NFS datastore for ESXi, EBS / Managed Disk snapshots | ESXi mounts NFS from Proxmox; disk snapshot restored in each cloud. **Cloud half PASS 2026-12-16:** AWS EBS snapshot (AMI) and Azure managed-disk snapshot each restored to a new machine (`evidence/H3/`); ZFS/NFS half in phase 5 | 🔵 Partial |
| C5 | Cloud networking | Route tables, propagation, SG/NSG, private subnets, NAT design | Route table exports + traffic tests **2026-12-16 route export** (`evidence/C5/routes-20261216-*.txt`): AWS lab VPC 10.20.0.0/16 = 1 public RT (0.0.0.0/0 → IGW) + unused main RT; Azure callops-vm effective routes = VnetLocal 10.30.0.0/16 + Internet default. No VPN-learned routes on either side (VPN gateways not deployed right now), no private subnet/NAT yet. Remaining: private subnet + NAT, re-export with VPN up. | 🔵 Partial |
| N6 | Load balancing | AWS ALB (2 AZs) + Azure Standard Load Balancer + zone-balanced VM Scale Set (zones 1–2) | Stop one backend → impact window ≤ 15 s. **PASS:** AWS 13 s (2026-12-15, `evidence/H1/`); Azure 10 s, 4/212 failed, 98.11% (2026-12-16, `evidence/N6/azure-lb-crash-20261216-011850.txt`); a second clean Azure run gave 8 s | ✅ Met |
| H1 | HA | ALB + ASG across 2 AZs; redundant VPN (C3b, phase 7) | Graceful: 0 failed requests. Crash: customer-impact window ≤ 15 s + healthy replacement. **PASS 2026-12-15:** graceful 185/185 (100%); crash 13 s window, 97.4%, replacement healthy. First run failed (28 s) → health check tuned (`evidence/H1/`) **Re-test with phase 4 hardening (WAF, ALB logs, SG rules, KMS logs) 2026-12-16:** graceful 153/153, crash impact 7 s (`evidence/H1/ha-graceful-20261216-0828.txt`, `ha-crash-20261216-0834.txt`) | ✅ Met |
| H2 | Backup | AWS Backup vault + daily plan (7-day retention); Azure Recovery Services vault + daily VM policy (7-day); ZFS snapshots in phase 5 (`terraform/backup/`) | Successful backup job reports for both clouds. **PASS 2026-12-16:** AWS job COMPLETED in 4 min 7 s, recovery point ami-036d7949263f513c3 (8 GiB); Azure job Completed in 26 min 35 s (first full backup), recovery point at 01:33:41 ET (`evidence/H2/backup-ondemand-20261216-012610.txt`) | ✅ Met |
| H3 | DR | Restore to new instance (both clouds) + fail app over AWS → Azure | Measured RTO and RPO vs targets (15 min / 24 h). **AWS PASS 2026-12-16:** restored as new instance, app healthy in 42 s, recovery point 4 h 2 min old; restored app reported the backed-up version 317ad5b (`evidence/H3/aws-restore-20261216-053025.txt`). **Azure PASS 2026-12-16:** restored as new VM in the same VNet, app healthy in 3 min 45 s, recovery point 4 h 17 min old, same version 317ad5b; restored VM/NIC/disk deleted after (`evidence/H3/azure-restore-20261216-054904.txt`). **Cross-cloud failover PASS 2026-12-16:** Azure Traffic Manager (priority routing, 10 s probes, 10 s TTL); AWS app stopped → users served by Azure in 35 s, 7 failed requests, 0 errors on Azure, failback 16 s (`evidence/H3/crosscloud-failover-20261216-062317.txt`) | ✅ Met |
| H4 | Business continuity | BC plan: critical services, contacts, comms, priorities (`docs/bc-plan.md`) | BC plan document reviewed against a DR drill. **PASS 2026-12-16:** every scenario now has drill evidence (crash 13 s / 10 s, restore 42 s / 3:45, cross-cloud 35 s); results recorded in the plan | ✅ Met |
| H5 | Monitoring | Prometheus/Grafana (app metrics) + Azure Monitor metric alert on Traffic Manager endpoint health (severity 1, action group `callops-ops`) | Alert fires when the primary goes down. **PASS 2026-12-16:** `callops-primary-endpoint-down` fired 4 min 50 s after the AWS outage during the cross-cloud drill (`evidence/H3/crosscloud-failover-20261216-062317.txt`) | ✅ Met |

## Cross-cutting rows (apply to every phase)

| ID | Requirement | Status |
|---|---|---|
| R1 | Lead deployment & migration of DC, private cloud, hybrid & virtualization | 🔵 |
| R2 | Compute, storage, networking, cloud | 🔵 |
| D1 | Implementation plans | 🔵 |
