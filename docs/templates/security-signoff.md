# Security sign-off

| Change ID / design | Security reviewer | Date |
|---|---|---|

| # | Control | Check | Evidence | OK |
|---|---|---|---|---|
| 1 | Exposure | Only required ports open; external nmap attached (K2) | | ☐ |
| 2 | Identity | Least privilege; MFA on admins; no long-lived keys | | ☐ |
| 3 | Encryption | In transit (TLS/IPsec) and at rest (EBS/disk/KMS) | | ☐ |
| 4 | Segmentation | Zone/VLAN policy deny-by-default; logged denies | | ☐ |
| 5 | Logging | Flow logs, firewall logs, audit logs retained | | ☐ |
| 6 | Scans | Checkov / Trivy clean or accepted in `risk-register.md` | | ☐ |
| 7 | Hardening | CIS baseline applied (Z4) | | ☐ |
| 8 | Compliance | No new NIST / ISO findings after change | | ☐ |

Accepted risks (ID from risk register): ______
Decision: ☐ Approved ☐ Approved with conditions ☐ Rejected
