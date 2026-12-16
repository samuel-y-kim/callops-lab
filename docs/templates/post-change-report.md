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
