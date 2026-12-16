# Change notification

**Subject:** [Planned change] <service> – <date> <start>–<end> ET

| | |
|---|---|
| Change ID | CHG-YYYYMMDD-NN |
| What | one sentence in plain language |
| Why | the benefit to the customer |
| When | date, window, time zone |
| Expected impact | "none expected" or the exact downtime |
| Rollback | how fast service is restored if something goes wrong |
| Contact | name, channel, on-call number |

We will confirm completion within 30 minutes of the window closing.

---

## Filled example: CHG-20261216-01 (phase 4 hardening)

**Subject:** [Planned change] CallOps API – Wed Dec 16, 08:00–11:00 ET

| | |
|---|---|
| What | Security hardening of the CallOps servers and cloud accounts (CIS baseline, MFA, encryption by default, compliance monitoring) |
| Why | Meets NIST 800-53 / ISO 27001 controls; reduces attack surface |
| When | Wed Dec 16, 08:00–11:00 ET |
| Expected impact | None expected. The app stays behind the load balancer; each server is hardened one at a time |
| Rollback | Previous configuration re-applied by Ansible in under 2 minutes |
| Contact | Sam Kim, deployment lead |
