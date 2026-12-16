# Implementation plan: Phase 9, Productize as toolkit

Scope rows: R9, R10, R11, K6, M5, D4, A1, A5, P2. Code: terraform modules, CI, docs.

## Steps

1. Reusable modules + remote state.
2. Tag/naming policy + CI gate.
3. Teardown → rebuild timed.
4. Docs current.

## Risks and mitigations

State migration mistakes (backup state first); rebuild cost.

## Exit tests

Module used twice; CI green; rebuild time recorded.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| R9 | Implementation plans, MOPs, rollback, documentation | Per-row tests | 🔵 |
| R10 | Work with SE, Security, PMO, customers, Global Ops | Per-row tests | 🔵 |
| R11 | Automation & standardization | Per-row tests | 🔵 |
| K6 | Compliance evidence | Folder complete | 🔵 |
| M5 | Complex deployments | Teardown → rebuild time recorded | ⬜ |
| D4 | Documentation | Reviewed and current | 🔵 |
| A1 | Terraform | `terraform validate` in CI; module used twice | 🔵 |
| A5 | Standardization / IaC | CI green; tag policy enforced | 🔵 |
| P2 | PMO | Documents in `docs/`. | ✅ |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
