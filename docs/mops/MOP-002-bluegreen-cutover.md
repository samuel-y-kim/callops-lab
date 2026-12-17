# MOP-002: Blue/green cutover v1 → v2 behind the ALB (M4)

| Field | Value |
|---|---|
| Requirement(s) | M4, D2, D3, P1 |
| Window | 30 min, go/no-go at T0 + 15 min |
| Risk | Medium: user-facing; rollback is one listener change |
| Customer impact | None if healthy; < 1 min if rolled back |

## Pre-checks
| # | Check | Command | Expected |
|---|---|---|---|
| P1 | Green target group healthy | `aws elbv2 describe-target-health --target-group-arn <green>` | all healthy |
| P2 | Green smoke test | `bash scripts/smoke_test.sh http://<green-instance>:8000` | PASS, reports v2 commit |
| P3 | Notice sent | `templates/change-notification.md` filled | sent T-1 day |

## Steps
| # | Step | Command | Verify | Rollback |
|---|---|---|---|---|
| 1 | Shift 10% | `aws elbv2 modify-listener ... weighted 90/10` | error rate unchanged 5 min | set 100/0 blue |
| 2 | Shift 100% | `... weighted 0/100` | `/version` = v2, errors normal | set 100/0 blue |
| 3 | Hold blue | keep blue ASG at min 1 for 24 h | blue still healthy | n/a |
| 4 | Retire blue | scale blue ASG to 0 after hypercare | — | scale back to 2 |

## Executed
2026-12-16 15:10–15:16 ET, CHG-20261216-02, by `scripts/bluegreen_cutover.sh` (`evidence/M4/bluegreen-20261216-151042.txt`): pre-checks P1–P2 (2 healthy targets in each group), step 1 at 90/10, step 2 at 0/100, then the step 1–2 rollback **actually run** in the window (100/0 blue: API call 3.8 s, all traffic on blue after 16.7 s), then rolled forward. 672 requests, 0 failed. Steps 3–4 (24 h hold, retire blue) replaced by an immediate teardown in the lab to stop cost. First attempt 14:31 stopped with 4 failed requests caused by the test client's DNS, not the ALB; fixed and re-run (see the post-change report).
