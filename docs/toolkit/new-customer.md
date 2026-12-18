# Deploy a new customer with the CallOps toolkit

The toolkit turns the lab into something repeatable: one command scaffolds a customer, a pull request shows
exactly what will change, and an approved merge deploys dev → staging → prod. Network devices are configured
from one YAML file instead of by hand.

| Piece | Where | What it does |
|---|---|---|
| Customer stack | `terraform/customer` + modules `customer-vpc`, `app-server` | VPC (2 AZs, flow logs, locked default SG) + hardened app server (SSM only, IMDSv2, encrypted disk) |
| Customer folders | `toolkit/customers/<name>/` | `dev/staging/prod.tfvars` + `backend-<env>.hcl` (own S3 state key, locked) |
| Scaffold | `scripts/new_customer.sh` | Creates a customer folder with non-overlapping CIDRs |
| Change control | `.github/workflows/deploy.yml`, `apply.yml` | PR: Checkov gate + toolkit tests + `terraform plan` posted on the PR. Merge: apply dev, then staging and prod after approval, then a smoke test |
| Credentials | `terraform/cicd-oidc` | GitHub OIDC → short-lived AWS roles (plan = read-only for PRs; deploy = only in the dev/staging/prod environments). No stored keys |
| Network devices | `toolkit/network/` | `sot.yml` source of truth → Ansible roles render and push Nexus, FortiGate and Palo Alto configs |
| Tests | `toolkit/tests/test_toolkit.py` | Customer files complete, CIDRs never overlap, rendered Nexus configs match what ran in the lab, firewall renders contain the tested policies |

## One-time setup (per AWS account)

1. `cd terraform/cicd-oidc && terraform init && terraform apply` (creates the OIDC provider and two roles).
2. In GitHub → Settings → Variables: `AWS_PLAN_ROLE_ARN`, `AWS_DEPLOY_ROLE_ARN` = the two outputs.
3. In GitHub → Settings → Environments: create `dev`, `staging`, `prod`; add yourself (or the change board)
   as required reviewer on `staging` and `prod`.

Until step 2 is done the workflow runs only the offline checks (policy gate + tests), so nothing can deploy by accident.

## Add a customer

```bash
scripts/new_customer.sh acme 40 203.0.113.10/32      # dev 10.40/16, staging 10.41/16, prod 10.42/16
git switch -c customer/acme && git add toolkit/customers/acme && git commit -m "Customer acme" && git push -u origin customer/acme
```

Open a pull request. CI posts one plan per environment. Review it like a MOP step: resources added,
nothing destroyed. Merge → dev deploys → approve staging → approve prod. Each apply ends with a health check
over SSM.

## Change a customer

Edit its tfvars (e.g. `instance_type`, `admin_cidrs`, or `app_ref` to roll a new release to staging) and
open a pull request; same flow. To roll back, revert the commit: the plan shows the way back.

## Network devices

```bash
cd toolkit/network
ansible-playbook -i inventory.yml site.yml -e render_only=true   # configs to build/, no device access
ansible-playbook -i inventory.yml site.yml --check --diff --limit leaf2
ansible-playbook -i inventory.yml site.yml --limit leaf2         # in the change window, then verify
```

Add a VLAN or a leaf by editing `sot.yml` only; the templates do the rest. The Nexus role verifies
OSPF and BGP after the push and fails the run if they do not come back.

## Remove a customer

`terraform destroy -var-file=../../toolkit/customers/<name>/<env>.tfvars` per environment (prod last), then
delete the folder in a pull request.
