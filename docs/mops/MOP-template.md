# MOP-<ID>: <change title>

| Field | Value |
|---|---|
| Change ID | CHG-YYYYMMDD-NN |
| Requirement(s) | e.g. M4, C3b |
| Owner / implementer | |
| Reviewer (SE) / Security sign-off | see `templates/design-review-checklist.md`, `templates/security-signoff.md` |
| Window (ET) | start – end, go/no-go at T0 + 30 min |
| Risk | Low / Medium / High, with reason |
| Customer impact | expected downtime, who is notified (`templates/change-notification.md`) |

## Pre-checks (T-1 day)
| # | Check | Command / evidence | Expected | Result |
|---|---|---|---|---|
| P1 | Backups current | `bash scripts/backup_ondemand.sh` | both clouds COMPLETED | |
| P2 | Baseline health | `bash scripts/smoke_test.sh <url>` | 200, ai_mode reported | |

## Steps (T0)
Every step has its own rollback. Run them in order, record the time and result of each.

| # | Step | Command | Verify | Rollback | Time | Result |
|---|---|---|---|---|---|---|
| 1 | | | | | | |

## Validation (T0 + 30 min) and go / no-go
- Health check, error rate, latency vs baseline; owner decides GO or ROLLBACK.

## Rollback (full)
Reverse order of completed steps; then re-run pre-check P2.

## Post-change
- Post-change report (`templates/post-change-report.md`) within 24 h; evidence in `evidence/<ID>/`; hypercare 24 h; Global Ops handoff (`handoff-template.md`).
