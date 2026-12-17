# Post-change report

| Field | Value |
|---|---|
| Change ID | |
| Result | Successful / Successful with issues / Rolled back |
| Actual window | |
| Customer impact | measured, with evidence |
| Issues and fixes | |
| Follow-ups | owner + date |
| Evidence | `evidence/<ID>/...` |

---

## Filled example: CHG-20261216-01 (phase 4 hardening)

| Field | Value |
|---|---|
| Result | Successful with issues |
| Actual window | Dec 16, 08:00–10:45 ET |
| Customer impact | None. HA re-test after hardening: graceful 153/153, crash impact 7 s (`evidence/H1/`) |
| Issues and fixes | (1) AWS root MFA missing → enabled, Config rule COMPLIANT 10:15. (2) Proxmox host grub-pc failed on UEFI → fixed with debconf, rebooted. (3) Image staging passed an unquoted SAS URL → script fixed, SHA-256 verified on both ends. (4) Unused AWS default VPC failed default-SG/flow-log rules → deleted |
| Results | Lynis 69 → 75; Windows CIS 3.63 → 3.76; Azure ISO 12 → 36 compliant, NIST 14 → 31; AWS Config 2 → 9 |
| Follow-ups | Re-scan Azure guest config (Sam, Dec 16); finish Proxmox stages 2–3 (Sam, Dec 16) |
| Evidence | `evidence/K/compliance-20261216-*.txt`, `evidence/Z4/`, `evidence/V1/`, `evidence/V2/` |

---

## Filled example: CHG-20261216-02 (M4 blue/green release v1 → v2)

| Field | Value |
|---|---|
| Change ID | CHG-20261216-02 (MOP-002) |
| Result | Successful (second attempt; first attempt stopped with issues, see below) |
| Actual window | Dec 16, 15:10:42–15:16:47 ET (340 s of traffic steps) |
| Customer impact | None. 672 requests through baseline, 10 % canary, cutover, rollback rehearsal and roll-forward: 0 failed |
| Rollback | Rehearsed in the window: weight API call 3.8 s, all traffic back on blue after 16.7 s, then rolled forward |
| Issues and fixes | 14:31 attempt logged 4 failed requests. Cause: the test client's DNS lookups timed out (laptop WSL resolver, 1–7 s per lookup), not the load balancer. Fix: probe resolves the ALB once per step and pins the IP; re-run clean |
| Follow-ups | Hold blue 24 h in production; lab stack torn down at once to stop cost (done, Sam, Dec 16) |
| Evidence | `evidence/M4/bluegreen-20261216-151042.txt` (pass), `evidence/M4/bluegreen-20261216-143133.txt` (first attempt) |
