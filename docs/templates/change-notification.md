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

---

## Filled example: CHG-20261216-02 (M4 blue/green release v1 → v2)

**Subject:** [Planned change] CallOps API release v2 – Wed Dec 16, 15:00–16:00 ET

| | |
|---|---|
| Change ID | CHG-20261216-02 (MOP-002) |
| What | Move CallOps API traffic from release feea544 (blue) to 3ec8ead (green) behind the AWS load balancer, 10 % canary first |
| Why | Ships release v2 with no downtime; blue stays up as the instant way back |
| When | Wed Dec 16, 15:00–16:00 ET |
| Expected impact | None expected. Both versions serve during the switch; no sessions are dropped |
| Rollback | Load balancer weights back to 100 % blue: under 20 s (rehearsed in the window) |
| Contact | Sam Kim, deployment lead |
