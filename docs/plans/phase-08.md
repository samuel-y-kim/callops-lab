# Implementation plan: Phase 8, Migrations & cutovers

Scope rows: R7, R9, M1, M2, M3, M4, D2, D3, P1, P4. Code: docs/mops, ALB blue/green, AWS MGN / VHD upload.

## Steps

1. ESXi → Proxmox move.
2. DC VM → AWS/Azure.
3. Blue/green cutover with MOP + customer notice.

## Risks and mitigations

Downtime during cutover (rollback rehearsed first); import service permissions.

## Exit tests

Migrated VMs pass smoke test; cutover in window; rollback run once.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| R7 | DC migrations, hardware refresh, cloud migrations, cutovers | Per-row tests | ⬜ |
| R9 | Implementation plans, MOPs, rollback, documentation | Per-row tests | 🔵 |
| M1 | DC migration | VM runs on Proxmox, same app check passes | ⬜ |
| M2 | Hardware refresh | Zero app downtime during move (log) | ⬜ |
| M3 | Cloud migration | Migrated VMs boot and pass smoke test in cloud | ⬜ |
| M4 | Cutovers | Cutover in window, rollback rehearsed, timings logged | ⬜ |
| D2 | MOPs | Each MOP executed as written. | 🔵 |
| D3 | Rollback | Rollback log. | 🔵 |
| P1 | Customer communication | Filled examples. | 🔵 |
| P4 | Global Ops | Template exists; used after cutover | 🔵 |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
