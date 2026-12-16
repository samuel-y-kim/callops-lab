# CallOps Lab — Risk Register (accepted security findings)

Phase 4 process: **scan → remediate → accept the rest with a reason → re-scan.**
Source scan: Checkov 3.4.15 on all Terraform stacks, 2026-12-16 baseline **118 passed / 39 failed**.
26 findings are being fixed in code (see `docs/requirements-matrix.md`, K rows). The 13 below are
accepted (12 entries; R5 covers two subnets) with a documented reason, a compensating control and a planned fix where one exists.
Accepted checks are also suppressed in code with `#checkov:skip=<ID>:<reason>` so CI can enforce the rest.

| # | Check | Resource | Risk | Why accepted (lab) | Compensating control | Planned fix | Owner | Review |
|---|---|---|---|---|---|---|---|---|
| R1 | CKV_AWS_2 ALB protocol HTTPS | aws_lb_listener.http (ha) | Traffic to ALB is unencrypted | No domain, so no public certificate | Listener reachable only from admin /32; no customer data in the lab | ACM certificate + HTTPS listener (phase 9 toolkit) | Sam Kim | Phase 9 |
| R2 | CKV_AWS_103 TLS ≥ 1.2 | aws_lb_listener.http (ha) | Same as R1 | Depends on R1 | Same as R1 | TLS 1.2+ security policy with R1 | Sam Kim | Phase 9 |
| R3 | CKV2_AWS_20 HTTP → HTTPS redirect | aws_lb.app (ha) | Same as R1 | Depends on R1 | Same as R1 | Redirect rule with R1 | Sam Kim | Phase 9 |
| R4 | CKV_AWS_378 Target group uses HTTP | aws_lb_target_group.app (ha) | ALB → instance hop unencrypted | Hop stays inside the VPC | App SG accepts 8000 only from the ALB SG | End-to-end TLS if required by a customer | Sam Kim | Phase 9 |
| R5 | CKV_AWS_130 Subnet assigns public IPs | aws_subnet.public (aws), public_b (ha) | Instances get public IPs | Public subnets by design for the lab | SGs: app port from admin /32 / ALB only; no SSH (SSM) | Private subnets + NAT/ALB only (phase 9) | Sam Kim | Phase 9 |
| R6 | CKV_AZURE_119 NIC has public IP | azurerm_network_interface.app (azure) | VM directly addressable | Admin access and drills in the lab | NSG: 8000 from admin /32 and Traffic Manager tag only; SSH key only | Azure Bastion / firewall DNAT (phase 7) | Sam Kim | Phase 7 |
| R7 | CKV2_AZURE_33 Storage private endpoint | restore_staging (backup) | Storage reachable over public endpoint | Staging only used during restores | Public access blocked (fix), TLS 1.2, Azure Backup as trusted service | Private endpoint with phase 7 network | Sam Kim | Phase 7 |
| R8 | CKV_AZURE_134 OpenAI public network access | azurerm_cognitive_account.openai (ai) | Endpoint reachable from internet | App calls it from the internet-facing VM | API keys removed (fix: Entra ID auth only), DLP outbound restriction (fix) | Private endpoint with phase 7 network | Sam Kim | Phase 7 |
| R9 | CKV_AZURE_50 VM extensions installed | azurerm_linux_virtual_machine.app (azure) | Extensions run code on the VM | Azure Backup **requires** its VM extension | Only Microsoft-signed backup extension | None (required by design) | Sam Kim | Annual |
| R10 | CKV_AZURE_206 Storage replication | restore_staging (backup) | Staging data lost if the datacenter fails | Temporary restore staging; the vault holds the real copies | Recovery Services vault keeps the backups | None needed | Sam Kim | Annual |
| R11 | CKV2_AZURE_1 Storage customer-managed key | restore_staging (backup) | Microsoft-managed keys, not ours | Key Vault + rotation adds cost/complexity for transient data | Platform encryption (AES-256) always on | CMK in Key Vault if a customer requires it | Sam Kim | Annual |
| R12 | CKV2_AZURE_22 OpenAI customer-managed key | azurerm_cognitive_account.openai (ai) | Same as R11 | Same as R11 | Platform encryption always on; no stored customer data | CMK in Key Vault if required | Sam Kim | Annual |
| R13 | Encryption at host off (Azure rejects it for D8_v4) | azurerm_windows_virtual_machine.host (onprem) | Disk encryption at rest | Medium | OS disk still encrypted at rest with platform-managed keys (SSE); lab host destroyed after phase 5 | Use a size that supports it (e.g. Dsv5) in production | Sam Kim | End of phase 5 |

## Rules
- An accepted risk needs: the exact check, the reason, a compensating control, an owner and a review date.
- Review at the date shown, after any architecture change, or when a customer requirement changes.
- New findings in CI fail the build once the remediation pass is merged; acceptances go through a pull request that edits this file.
| R14 | CKV_AWS_18 / 144 / 145, CKV2_AWS_62 on the ALB log bucket | aws_s3_bucket.alb_logs (ha) | Log bucket not itself logged, not replicated, SSE-S3 not KMS, no event notifications | Low | ALB access logs only support SSE-S3; public access blocked, TLS-only policy, versioning, 30-day lifecycle | Central log archive account in production | Sam Kim | Phase 9 |
| R15 | CKV_AZURE_59, CKV2_AZURE_40 on restore staging | azurerm_storage_account.restore_staging (backup) | Public endpoint and shared key enabled | Low | Azure Backup restore-disks writes over the public endpoint with the account key; no nested public access, TLS 1.2, 1-hour SAS, soft delete 7 d | Private endpoint + trusted-service access in phase 7 | Sam Kim | Phase 7 |
| R16 | CKV_AWS_394 availability zone data source not pinned | data.aws_availability_zones.available (aws, ha) | New AZ could change the zone list | Low | Only names[0] and names[1] are used; new zones sort after them | Pin zone IDs if subnets ever use an index above 1 | Sam Kim | Annual |
| R17 | Checkov false positives (CKV_AZURE_33, CKV2_AZURE_41, CKV2_AWS_5, CKV2_AWS_76) | restore_staging (backup), tm_probes (failover), aws_lb.app (ha) | None: the control is in place | None | Queue logging via azurerm_storage_account_queue_properties; sas_policy set; SGs attached via aws_network_interface_sg_attachment; KnownBadInputs (Log4j) rule group attached | Re-check after each Checkov upgrade | Sam Kim | Each Checkov upgrade |
| R18 | CKV_AWS_18 / 144 / 145, CKV2_AWS_62 on the Config bucket; CKV2_AWS_45 / 48 recorder scope | aws_s3_bucket.config, aws_config_configuration_recorder (compliance) | Config bucket not logged/replicated/KMS; recorder covers only lab resource types | Low | Public access blocked, TLS-only, versioning, 90-day expiry; recorded types cover every resource the lab deploys | Record all types + org-level aggregator in production | Sam Kim | Phase 9 |
| R19 | CKV_AZURE_93 | azurerm_managed_disk.zfs (proxmox) | Data disk uses platform-managed keys, not a customer-managed key | Encrypted at rest (SSE); a disk encryption set + Key Vault adds cost and key operations with no real data in the lab | Disk network access DenyAll, no public export (CKV_AZURE_251 fixed) | Disk encryption set if real data lands on pve01 | Sam | 2026-12-16 |
