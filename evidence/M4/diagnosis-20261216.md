# M4 blue/green cutover: diagnosis of the 2026-12-16 run (window 14:30–14:39 ET)

Result of the run: **FAIL**. The probe counted 4 failed requests, so M4 stays open. This note records why, so the re-run targets the right cause.

## What AWS saw (CloudWatch, ALB + both target groups, 14:30–14:39 ET)

| Metric | Value |
|---|---|
| ELB 5xx (`HTTPCode_ELB_5XX_Count`) | 0 |
| Target 5xx (`HTTPCode_Target_5XX_Count`) | 0 |
| Target connection errors (`TargetConnectionErrorCount`) | 0 |
| Requests counted by the ALB (`RequestCount`) | 275 |
| Requests the probe counted as OK | 275 |

The ALB answered every request it received. The 4 failed attempts never reached it, so they failed on the client side, most likely slow DNS lookups of the ALB name inside WSL hitting the probe's 3-second `curl -m 3` timeout.

## The 19-second "rollback"

The script times rollback as wall time around `weights 100 0`, which is one `aws elbv2 modify-listener` call. That call took 15–24 s on the laptop (AWS CLI start-up and API round trip under WSL). So the 19 s is mostly CLI time, not ALB convergence: the ALB applies a new weighted forward action within about a second of the API call returning.

## What M4 still needs

- A re-run of `scripts/bluegreen_cutover.sh` with **0 failed requests** through canary, cutover, rollback and roll-forward.
- For a clean client: resolve the ALB name once (or probe from a host outside WSL) so DNS time is not counted as an app failure, and time the rollback from the API response, not from before the CLI starts.
- Evidence of the passing run in `evidence/M4/`.
