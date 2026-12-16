# Implementation plan: Phase 3, HA, backup, DR

Scope rows: R6, S3, C5, N6, H1, H2, H3, H4, H5. Code: terraform/ha, azure-ha, backup, failover.

## Steps

1. ALB/ASG and Azure LB.
2. AWS Backup + Recovery Services vault.
3. DNS failover drill.

## Risks and mitigations

Backup vault deletion lock; failover test causing real downtime.

## Exit tests

Instance kill → traffic continues; restore from backup; failover timed.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| R6 | HA, backup, DR, business continuity | Per-row tests | ✅ |
| S3 | Storage | ESXi mounts NFS from Proxmox; disk snapshot restored in each cloud. | 🔵 |
| C5 | Cloud networking | Route table exports + traffic tests | 🔵 |
| N6 | Load balancing | Stop one backend → impact window ≤ 15 s. | ✅ |
| H1 | HA | Graceful: 0 failed requests. Crash: customer-impact window ≤ 15 s + healthy replacement. | ✅ |
| H2 | Backup | Successful backup job reports for both clouds. | ✅ |
| H3 | DR | Measured RTO and RPO vs targets (15 min / 24 h). | ✅ |
| H4 | Business continuity | BC plan document reviewed against a DR drill. | ✅ |
| H5 | Monitoring | Alert fires when the primary goes down. | ✅ |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
