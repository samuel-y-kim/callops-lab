#!/usr/bin/env bash
# Phase 5: build the on-prem host and install Hyper-V + AD DS roles.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh
(cd terraform/onprem && cp -n ../azure/.terraform.lock.hcl . 2>/dev/null || true; terraform fmt && terraform init -input=false && terraform apply -var-file=../aws/terraform.tfvars)
echo "== installing roles (5-10 min, VM reboots at the end) =="
az vm run-command invoke -g callops-rg-eastus -n callops-dchost --command-id RunPowerShellScript \
  --scripts @scripts/onprem/01-host-roles.ps1 --query "value[].message" -o tsv
echo "RDP: $(source scripts/tfout.sh; tfout onprem rdp)"
echo "Password: (cd terraform/onprem && terraform output -raw admin_password)"
