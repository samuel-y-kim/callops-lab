# Phase sign-off log (R1)

R1 asks for **plan → build → test → sign-off** for each phase, with me (Sam) as deployment lead. This log is the
sign-off record. Plan = `docs/plans/phase-NN.md` (D1), build = Terraform/scripts in git, test = the row evidence in
`evidence/` indexed in `docs/evidence-index.md` (K6), status per row = `docs/phases/phase-NN.md` (generated from the matrix).

Rule: a phase is **signed off** when every own row is met; **signed off with exceptions** when the only open rows
depend on another phase (listed, with that phase as owner); otherwise it stays **open**. Cross-cutting rows (R1–R11, D1)
are not counted per phase.

Status 2026-12-17, 41 of 69 rows met.

| Phase | Plan | Rows met | Open rows | Exception owner | Sign-off |
|---|---|---|---|---|---|
| 1 Cloud foundation + CI | [plan](../plans/phase-01.md) | 10 / 14 | C5 (route export with VPN up), Z3 (firewall zones) | phase 7 window | Signed off with exceptions · Sam ☑ 2026-12-18 |
| 2 Hybrid VPN + AI | [plan](../plans/phase-02.md) | 1 / 5 (C3 met) | C5, N3 (eBGP to firewalls), F4 (DC ↔ cloud IPsec) | phase 7 | Signed off with exceptions · Sam ☑ 2026-12-18 |
| 3 HA, backup, DR | [plan](../plans/phase-03.md) | 8 / 9 | C5 | phase 7 window | Signed off with exceptions · Sam ☑ 2026-12-18 |
| 4 Hardening & compliance | [plan](../plans/phase-04.md) | 8 / 11 | K2 (firewall rule tests) | phase 7 | Signed off with exceptions · Sam ☑ 2026-12-18 |
| 5 Virtualization & servers | [plan](../plans/phase-05.md) | 7 / 9 | V1 (guests in nested ESXi) | decision G5 | Signed off with exceptions · Sam ☑ 2026-12-18 ("approve G4 and G5", project chat); G5 = nesting limit accepted as documented (R23) |
| 6 Nexus fabric | [plan](../plans/phase-06.md) | 5 / 7 | N3 (eBGP to firewalls), N7 (border leaf → firewall) | phase 7 | Signed off with exceptions · Sam ☑ 2026-12-18 |
| 7 Firewalls & Zero Trust | [plan](../plans/phase-07.md) | 3 / 16 | C3b, C4, N7, N8, F1–F4, Z3, K2, P3 | — | Signed off with exceptions (R25 one-arm PA; F3 Mgmt-host gateway follow-up) · Sam ☑ 2026-12-18 · `docs/reviews/phase7-firewall-design-review.md` |
| 8 Migrations & cutovers | [plan](../plans/phase-08.md) | 7 / 11 | M1 (ESXi-side check), D2 (MOP-003 as written) | decision G5 | Signed off with exceptions · Sam ☑ 2026-12-18 ("approve G4 and G5", project chat); G5 = nesting limit accepted as documented (R23) |
| 9 Productize as toolkit | [plan](../plans/phase-09.md) | 4 / 9 | M5 (full rebuild), D4 (final docs pass) | G4 approved (M5 rebuild 2026-12-17) | Signed off with exceptions · Sam ☑ 2026-12-18 ("approve G4 and G5", project chat) |
| 10 Docs, demo, teardown | — | — | final README/deck, demo, teardown of everything | after phase 9 | ☐ Open |

"Signed off with exceptions" is how a phase closes in production when an item depends on a later change: the open
row moves to that change's plan with an owner, and the phase's own build and tests are accepted. Proposals above are prepared by Claude; a phase counts as signed off when Sam ticks ☐ → ☑.
