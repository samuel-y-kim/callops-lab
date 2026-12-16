# Implementation plan: Phase 7, Firewalls & Zero Trust

Scope rows: R4, R5, C3b, C4, N7, N8, F1, F2, F3, F4, Z1, Z2, Z3, K2, P3. Code: FortiGate-VM / VM-Series (eval), SG/NSG.

## Steps

1. FortiGate ⇄ AWS IPsec.
2. Palo Alto ⇄ Azure IPsec.
3. VLAN 10↔20 deny-by-default.
4. External nmap.

## Risks and mitigations

Firewall eval licence limits; marketplace VM cost; locking out management.

## Exit tests

Policy hit counts, IPS blocks EICAR, App-ID logs, nmap shows only :8000 to admin IP.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| R4 | AWS, Azure, hybrid connectivity | Per-row tests | 🔵 |
| R5 | NGFW, VPNs, segmentation, Zero Trust | Per-row tests (Z2 ✅, Z4 ✅) | 🔵 |
| C3b | Hybrid redundancy | Kill one tunnel → traffic continues; failover time measured | ⬜ |
| C4 | Hybrid: DC ↔ cloud | VM on DC VLAN 10 reaches EC2 and the Azure VM by private IP | ⬜ |
| N7 | DC interconnects | Traceroute DC → cloud via border leaf + firewall | ⬜ |
| N8 | Firewalls / VPNs | Per-row tests | ⬜ |
| F1 | Fortinet | Policy hit counts; IPS blocks test signature (EICAR / test URL) | ⬜ |
| F2 | Palo Alto | App-ID log shows app-based allow/deny | ⬜ |
| F3 | NGFW segmentation | Allowed port passes, disallowed port blocked and logged | ⬜ |
| F4 | VPNs | See C3 (✅), C4 | 🔵 |
| Z1 | Zero Trust | nmap from internet shows only app port to admin IP; no SSH/RDP open | 🔵 |
| Z2 | IAM | IAM policy review; MFA enforced screenshot. | ✅ |
| Z3 | Segmentation | Covered by F3 + SG/NSG tests | 🔵 |
| K2 | Security validation | Signed checklist per change | ⬜ |
| P3 | SE & Security handoffs | Filled for C4 / F1–F2. | 🔵 |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
