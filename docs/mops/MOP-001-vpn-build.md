# MOP-001: Build AWS ⇄ Azure IPsec + eBGP (C3 / C3b)

| Field | Value |
|---|---|
| Requirement(s) | C3, C3b, F4 |
| Window | 60 min (gateway build ~35 min) |
| Risk | Low: new resources only, no change to the app path |
| Customer impact | None expected |

## Pre-checks
| # | Check | Command | Expected |
|---|---|---|---|
| P1 | Address space free | `az network vnet show -g callops-rg-eastus -n callops-vnet --query addressSpace` | 10.30.0.0/16, GatewaySubnet 10.30.255.0/27 free |
| P2 | Quota / SKU | VpnGw1AZ available in eastus | allowed |

## Steps
| # | Step | Command | Verify | Rollback |
|---|---|---|---|---|
| 1 | Plan | `cd terraform/vpn && terraform plan -out vpn.plan` | only `+` actions | none needed |
| 2 | Apply | `terraform apply vpn.plan` | VGW, CGW, Azure VNG, LNG, connection created | `terraform destroy -target` of the created resources |
| 3 | Tunnel up | `aws ec2 describe-vpn-connections --query 'VpnConnections[0].VgwTelemetry'` | tunnel 1 UP | step 2 rollback |
| 4 | BGP | `az network vnet-gateway list-bgp-peer-status ...` | Connected, routes 10.20/16 learned | step 2 rollback |
| 5 | Data path | ping + curl from Azure VM to EC2 private IP | 4/4, HTTP 200 | step 2 rollback |

## Executed
2026-12-15 (C3 PASS, `evidence/C3/`). C3b (second tunnel, active-active) runs this MOP again with `active_active = true` in phase 7.
