# CallOps Lab — Business Continuity Plan (H4)

| | |
|---|---|
| Owner | Sam Kim (deployment lead) |
| Version | 1.0 — 2026-12-16 |
| Scope | CallOps API (call summaries + sentiment), its AWS and Azure hosting, hybrid link, backups |
| Review | After every DR drill and every architecture change; at least quarterly |
| Related | `docs/requirements-matrix.md` (H1–H5), `evidence/H1`, `evidence/N6`, `evidence/H2`, `evidence/H3`, runbook |

## 1. Purpose
Keep the CallOps API available to call-center users during an outage, and bring it back within
agreed limits when it does go down. This plan says what matters most, who decides, how we
communicate, and the order in which we recover.

## 2. Critical services and targets

| Priority | Service | Why it matters | RTO target | RPO target | Recovery method | Tested result |
|---|---|---|---|---|---|---|
| P1 | CallOps API on AWS (primary) | Agents cannot get call summaries without it | 15 min | 24 h | Multi-AZ ALB + ASG; restore from AWS Backup | Failover 13 s (H1); restore 42 s (H3) |
| P1 | CallOps API on Azure (secondary) | Standby path if AWS is down | 15 min | 24 h | Zone-redundant LB + scale set; restore from Recovery Services | Failover 10 s (N6); restore 3 min 45 s (H3) |
| P2 | Azure OpenAI summaries | Better summaries; app falls back to rule-based mode | 4 h | n/a (stateless) | Redeploy model with Terraform `ai` stack; app keeps serving rule-based results | Fallback mode verified (ai_mode: rule-based) |
| P2 | AWS ⇄ Azure IPsec + BGP link | Private path between clouds | 4 h | n/a (config in code) | Rebuild with Terraform `vpn` stack (~35 min) | Built and verified 2026-12-15 |
| P3 | Monitoring (Prometheus/Grafana) | Visibility, alerting | 8 h | 24 h | Redeploy from repo | — |
| P3 | CI/CD (GitHub Actions) | Deploys and tests changes | 24 h | n/a (GitHub-hosted) | Wait for GitHub; deploy manually with `run.sh` | — |

RTO = time from declaring an incident to service healthy again. RPO = maximum data age we accept
losing; the daily backup schedule bounds the worst case at 24 h.

## 3. Roles

| Role | Responsibility | Lab assignment |
|---|---|---|
| Incident commander | Declares the incident, owns decisions, approves failover/restore | Deployment lead |
| Technical lead | Runs the MOP/runbook, executes recovery | Deployment lead / on-shift engineer |
| Communications | Status updates to stakeholders on a fixed cadence | PMO / account manager |
| Security | Joins if cause may be malicious (ransomware, credential misuse) | Security team |
| Global Ops (US ⇄ India) | Takes over at shift change using the handoff template | Next-shift engineer |

## 4. Declaring an incident
Declare when any of these is true:
- `/health` fails from outside for more than 5 minutes on the primary path;
- an availability-zone or regional outage is announced by the provider;
- backups fail two days in a row;
- suspected compromise (unknown changes, encrypted files, unexpected IAM activity).

Severity: **SEV1** = P1 service down for users. **SEV2** = degraded (one zone down, AI fallback active).
**SEV3** = no user impact (backup failure, monitoring down).

## 5. Communications

| When | Who | Message |
|---|---|---|
| Within 15 min of declaring | Stakeholders, PMO, customer contact | What is affected, current impact, next update time |
| Every 30 min (SEV1) / 2 h (SEV2) | Same | Progress, ETA, any decision needed |
| On recovery | Same | Service restored, time of impact, data loss (if any) |
| Within 5 business days | Same + Security | Post-incident review: cause, fix, follow-up actions |

Template: *"[SEV1] CallOps API unavailable since HH:MM ET. Cause under investigation. Recovery
in progress via <method>. Next update HH:MM ET."*

## 6. Recovery order
1. **Protect first:** if compromise is suspected, isolate (security groups / NSG deny-all) before restoring.
2. **Restore the user path (P1):** fail traffic to the healthy cloud or zone; if neither is healthy, restore from the newest clean recovery point (`scripts/restore_drill_aws.sh`, `scripts/restore_drill_azure.sh` use the same steps).
3. **Validate:** `/health` OK, a test call summary works, error rate normal for 15 min.
4. **Restore P2 services:** AI deployment, hybrid VPN.
5. **Restore P3 services:** monitoring, CI.
6. **Back to normal:** fail back in a planned change window with a MOP and rollback.

## 7. Scenarios

| Scenario | Expected impact | Response | Evidence it works |
|---|---|---|---|
| One instance/VM crashes | ≤ 15 s of errors | Automatic: LB health probe removes it; ASG / repair replaces it | H1 (13 s), N6 (10 s) |
| One availability zone fails | ≤ 15 s of errors | Automatic: instances in the other zone keep serving | Instances spread across 2 zones in both clouds |
| Whole region / cloud down | ~35 s | Automatic: Azure Traffic Manager health-checks both clouds and moves DNS to Azure; alert pages on-call | H3 drill: 35 s, 0 errors on Azure; alert fired in 4 min 50 s |
| Bad deployment | Until rollback | Roll back to previous image/commit; blue/green in phase 8 | — |
| Data corruption / ransomware | Up to RPO (24 h) of data | Isolate, restore newest clean recovery point to a new instance | H3 restore drills; Azure soft delete keeps deleted backups 14 days |
| Credential leak | Varies | Rotate keys, review CloudTrail / Activity Log, restore if changed | Rotated an exposed AWS key during the build |

## 8. Dependencies and single points of failure
- **Single region per cloud** (us-east-1, East US): a regional outage is covered by the automatic cross-cloud failover (tested: 35 s). Traffic Manager itself is a global Azure service.
- **One VPN tunnel up** (tunnel 2 down by design in the lab): redundant tunnel planned (C3b, phase 7).
- **Daily backups only:** RPO is 24 h. Lower RPO would need more frequent backups or replication.
- **Person dependency:** one engineer in the lab. Mitigated by runbooks, MOPs and the shift handoff template.

## 9. Testing schedule

| Test | Frequency | Last run | Result |
|---|---|---|---|
| Instance crash failover (both clouds) | Quarterly and after LB changes | 2026-12-15 / 16 | PASS (13 s / 10 s) |
| Backup job success | Daily (automatic) + monthly review | 2026-12-16 | PASS (both clouds) |
| Restore to new instance | Quarterly | 2026-12-16 | PASS: AWS 42 s, Azure 3 min 45 s |
| Cross-cloud failover | Twice a year | 2026-12-16 | PASS: 35 s to Azure, failback 16 s, alert 4 min 50 s |
| Tabletop walkthrough of this plan | Twice a year | Planned | — |

## 10. Changes to this plan
Update after every drill (results into section 9), after any incident (lessons into sections 6–8),
and when services or targets change. Record the version and date at the top.
