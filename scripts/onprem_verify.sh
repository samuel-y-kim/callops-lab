#!/usr/bin/env bash
# Phase 5 step 5: member-server proof (gpresult, GPO firewall rule, host ping) -> evidence/V3/
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
mkdir -p evidence/V3
out=evidence/V3/member-verify-$(date +%Y%m%d-%H%M%S).txt
PW=$(tfout onprem admin_password)
az vm run-command invoke -g callops-rg-eastus -n callops-dchost --command-id RunPowerShellScript \
  --scripts @scripts/onprem/05-member-verify.ps1 --parameters "pw=$PW" --query "value[].message" -o tsv | tee "$out"
unset PW
echo "Saved: $out"
