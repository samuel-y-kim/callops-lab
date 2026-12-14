#!/usr/bin/env bash
# Find VM sizes that pass BOTH Azure gates in a region, then deploy the first that works:
#   gate 1: size not restricted for this subscription
#   gate 2: the size's VM family has core quota > 0
# Usage: bash scripts/az_pick_and_deploy.sh [region]   (default: eastus)
set -uo pipefail
REGION="${1:-eastus}"
cd "$(dirname "$0")/../terraform/azure"
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)

echo "Checking which 2-vCPU x86 sizes pass both gates in $REGION ..."
QUOTA_FAMILIES=$(az vm list-usage -l "$REGION" --query "[?limit!='0'].name.value" -o tsv | tr '[:upper:]' '[:lower:]')
CANDIDATES=$(az vm list-skus -l "$REGION" --resource-type virtualMachines \
  --query "[?length(restrictions)==\`0\` && capabilities[?name=='vCPUs' && value=='2'] && capabilities[?name=='CpuArchitectureType' && value=='x64']].[name,family]" -o tsv \
  | while read -r name family; do
      if echo "$QUOTA_FAMILIES" | grep -qx "$(echo "$family" | tr '[:upper:]' '[:lower:]')"; then echo "$name"; fi
    done | sort -u)

if [ -z "$CANDIDATES" ]; then echo "NO size passes both gates in $REGION. Try another region or request quota."; exit 1; fi
echo "Candidates:"; echo "$CANDIDATES"

for size in $CANDIDATES; do
  echo "--- trying $size ---"
  if terraform apply -auto-approve -input=false -var "location=$REGION" -var "vm_size=$size"; then
    printf 'location = "%s"\nvm_size  = "%s"\n' "$REGION" "$size" > chosen.auto.tfvars
    echo "AZURE DEPLOYED: region=$REGION size=$size"
    terraform output app_url
    exit 0
  fi
done
echo "All candidates failed (likely live capacity). Try: bash scripts/az_pick_and_deploy.sh eastus2"; exit 1
