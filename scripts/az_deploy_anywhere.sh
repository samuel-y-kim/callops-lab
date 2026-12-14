#!/usr/bin/env bash
# Deploy the Azure stack to the first region + VM size that has capacity.
# Clean start per region: deletes the callops-rg resource group and Terraform's Azure state first,
# so a region change can never leave half-built leftovers.
# Usage (from the project root): bash scripts/az_deploy_anywhere.sh
set -uo pipefail
cd "$(dirname "$0")/../terraform/azure"
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)

if pgrep -af "terraform (apply|destroy)|az group delete" | grep -v pgrep; then
  echo "STOP: another terraform/az job is running (listed above). Stop it first."; exit 1
fi
terraform init -input=false >/dev/null
# Remove leftovers from earlier attempts in the background (unique names mean no collisions)
for g in $(az group list --query "[?starts_with(name,'callops-rg')].name" -o tsv); do az group delete -n "$g" --yes --no-wait; done

REGIONS="eastus eastus2 centralus westus3"
SIZES="Standard_B2ats_v2 Standard_B2als_v2 Standard_B2s_v2 Standard_B2as_v2 Standard_B2ls_v2"

for region in $REGIONS; do
  echo "===== region $region: clean start ====="
  rm -f terraform.tfstate terraform.tfstate.backup
  # Build the network once for this region
  if ! terraform apply -auto-approve -input=false -var "location=$region" -target=azurerm_subnet_network_security_group_association.app -target=azurerm_public_ip.app; then
    echo "network failed in $region, next region"; continue
  fi
  for size in $SIZES; do
    echo "--- $region / $size ---"
    if terraform apply -auto-approve -input=false -var "location=$region" -var "vm_size=$size"; then
      echo "AZURE DEPLOYED: region=$region size=$size"
      printf 'location = "%s"\nvm_size  = "%s"\n' "$region" "$size" > chosen.auto.tfvars
      terraform output app_url
      exit 0
    fi
  done
done
echo "AZURE FAILED in all regions/sizes"; exit 1
