# Implementation plan: Phase 2, Hybrid VPN + AI

Scope rows: R4, C3, N3, F4. Code: terraform/vpn, terraform/ai.

## Steps

1. AWS VGW + Azure VPN gateway, IPsec + BGP.
2. Azure OpenAI with managed identity.

## Risks and mitigations

VPN gateway hourly cost (deploy only for tests); BGP ASN clash.

## Exit tests

BGP Established; private-IP ping across clouds; app calls AI with no API key.

## Rows

| Row | Requirement | Done when | Status |
|---|---|---|---|
| R4 | AWS, Azure, hybrid connectivity | Per-row tests | 🔵 |
| C3 | Hybrid: cloud ↔ cloud | Tunnel UP, BGP Connected, routes learned both sides, private ping + curl. | ✅ |
| N3 | BGP | `show bgp l2vpn evpn summary` Established; cloud BGP up (cloud eBGP ✅ 2026-12-15) | 🔵 |
| F4 | VPNs | See C3 (✅), C4 | 🔵 |

Rollback for every change: see the phase's MOP in `docs/mops/` and `docs/templates/`.
