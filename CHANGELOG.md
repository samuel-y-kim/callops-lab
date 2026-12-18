# Changelog

## v1.0.0 (2026-12-18): deployment toolkit

- Customer stack `terraform/customer` built from modules `customer-vpc` and `app-server`; one folder of
  dev/staging/prod tfvars per customer (`scripts/new_customer.sh`), one locked S3 state key per environment.
- Change control: pull request → Checkov gate + toolkit tests + `terraform plan` on the PR → merge →
  apply dev, staging and prod behind GitHub environment approvals → SSM health check.
- Credentials: GitHub OIDC roles (`terraform/cicd-oidc`), no stored keys.
- Network devices: Ansible roles for Nexus, FortiGate and Palo Alto from one YAML source of truth;
  CI proves the rendered Nexus configs match the configs that ran in the lab.
- Guide: `docs/toolkit/new-customer.md`.

## Lab (2026-12-14 → 2026-12-18)

69 of 69 requirements met: hybrid DC (Proxmox, ESXi, Hyper-V, Nexus 9300v EVPN-VXLAN), AWS + Azure,
active-active VPN, FortiGate + Palo Alto, HA/DR drills, NIST/ISO compliance, migrations, full rebuild from
code in ~94 min. See `docs/requirements-matrix.md`.
