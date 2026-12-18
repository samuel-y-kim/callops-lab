# Terraform modules

| Module | Inputs | Outputs | Used by |
|---|---|---|---|
| `lab-network` | `vpc_name`, subnet names | `vpc_id`, `public_subnet_id`, `private_subnet_id` (read-only lookups) | `migration`, `natdemo` |
| `customer-vpc` | `name`, `cidr`, `region`, `flow_log_retention_days` | `vpc_id`, `public_subnet_ids`, `private_subnet_ids` | `customer` |
| `app-server` | `name`, `vpc_id`, `subnet_id`, `admin_cidrs`, `instance_type`, `repo_url`, `app_ref`, `app_port` | `instance_id`, `public_ip`, `app_url` | `customer` |

`customer-vpc`: VPC with public + private subnets in two AZs, internet gateway, locked default security group,
VPC flow logs to a KMS-encrypted CloudWatch log group (365 days).
`app-server`: Amazon Linux 2023, SSM role instead of SSH, IMDSv2 only, encrypted root disk, app port open to
`admin_cidrs` only; builds the app at `app_ref` (pin a release tag outside dev).
