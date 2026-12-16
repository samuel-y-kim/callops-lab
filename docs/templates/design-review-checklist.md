# Design review checklist (SE handoff)

| Change ID / design | Reviewer (SE) | Date |
|---|---|---|

| # | Area | Question | Answer / link | OK |
|---|---|---|---|---|
| 1 | Requirements | Which matrix rows does this meet? | | ☐ |
| 2 | Addressing | CIDRs, VLANs, ASNs free and documented? | | ☐ |
| 3 | Routing | Route propagation / BGP policy; no asymmetric paths? | | ☐ |
| 4 | Redundancy | What fails over, and how fast (tested)? | | ☐ |
| 5 | Capacity | Sizing vs `capacity.md`, quota checked? | | ☐ |
| 6 | Security | Ports, identities, encryption; security sign-off needed? | | ☐ |
| 7 | Monitoring | Health checks, alerts, logs for the new parts? | | ☐ |
| 8 | Cost | Monthly estimate; teardown plan? | | ☐ |
| 9 | Operations | Runbook and handoff updated? | | ☐ |
| 10 | Change | MOP with rollback per step exists? | | ☐ |

Decision: ☐ Approved ☐ Approved with conditions ☐ Rework
