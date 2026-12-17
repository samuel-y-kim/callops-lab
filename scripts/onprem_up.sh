#!/usr/bin/env bash
# Phase 5: build the on-prem host and install Hyper-V + AD DS roles.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh
(cd terraform/onprem && cp -n ../azure/.terraform.lock.hcl . 2>/dev/null || true; terraform fmt && terraform init -input=false && terraform apply -var-file=../aws/terraform.tfvars)
echo "== installing roles (5-10 min, VM reboots at the end) =="
az vm run-command invoke -g callops-rg-eastus -n callops-dchost --command-id RunPowerShellScript \
  --scripts @scripts/onprem/01-host-roles.ps1 --query "value[].message" -o tsv
echo "== waiting for the role-install reboot (ADDSDeployment module present after it) =="
sleep 60
for i in $(seq 1 30); do
  az vm run-command invoke -g callops-rg-eastus -n callops-dchost --command-id RunPowerShellScript \
    --scripts "if ((Get-WindowsFeature AD-Domain-Services).InstallState -eq 'Installed' -and (Get-Module -ListAvailable ADDSDeployment)) { 'ROLES-READY' }" \
    --query "value[0].message" -o tsv 2>/dev/null | grep -q ROLES-READY && { echo "roles ready after reboot"; break; }
  echo "host not ready yet ($i/30)"; sleep 20
done
echo "RDP: $(source scripts/tfout.sh; tfout onprem rdp)"
echo "Password: source scripts/tfout.sh; tfout onprem admin_password"
