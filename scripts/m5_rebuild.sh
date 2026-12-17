#!/usr/bin/env bash
# M5: tear the hybrid stack down and rebuild it from code in one run; every step timed.
#   bash scripts/m5_rebuild.sh            full run (~3 h): pre-check -> teardown -> rebuild -> checks
#   bash scripts/m5_rebuild.sh rebuild [from-step]   skip the teardown; optionally skip rebuild steps until one whose name contains from-step
# Scope: aws, azure (all but the resource group), onprem (DCHOST01: Hyper-V, AD, SRV01), proxmox (pve01:
# Proxmox, ZFS, VLANs, Nexus fabric, nested ESXi). Not torn down, re-applied afterwards: ai (the OpenAI account name is soft-deleted for 48 h and other stacks pin it; its role assignment follows the new VM identity), backup (recovery points
# are kept), compliance (audit history), state-backend (prevent_destroy). The resource group stays because the
# backup vault and policy assignments live in it. Evidence: evidence/M5/rebuild-<time>.txt
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh; source scripts/tfout.sh
export TF_CLI_ARGS_apply="-auto-approve -input=false" TF_CLI_ARGS_destroy="-auto-approve -input=false"
VF=(-var-file=../aws/terraform.tfvars -var-file=../azure/terraform.tfvars)
mkdir -p evidence/M5; LOG=evidence/M5/rebuild-$(date +%Y%m%d-%H%M%S).txt
exec > >(tee "$LOG") 2>&1
T0=$(date +%s); FAILED=()
FROM=${2:-}
step() { local name=$1; shift; local t=$(date +%s)
  if [ -n "$FROM" ]; then [[ $name == *"$FROM"* ]] && FROM= || { echo "[skip] $name"; return 0; }; fi
  echo; echo "######## $(date +%T) $name"
  "$@" < /dev/null; local rc=$?
  printf '[step] %-34s rc=%s  %4ss  (t+%ss)\n' "$name" $rc $(( $(date +%s)-t )) $(( $(date +%s)-T0 ))
  [ $rc -eq 0 ] || FAILED+=("$name"); return $rc; }
tfs() { local s=$1; shift; (cd terraform/$s && terraform init -input=false >/dev/null && terraform "$@" 2>&1 | grep -E '^(Apply|Destroy) complete|Error|error:' ); }
smoke() { local url; url=$(tfout $1 app_url 2>/dev/null) || { echo "no $1 app_url"; return 1; }; url=${url%/health}
  for i in $(seq 1 60); do curl -fs -m 5 "$url/health" >/dev/null && { echo "$1 $url healthy after ${i}0 s"; return 0; }; sleep 10; done
  echo "$1 $url NOT healthy"; return 1; }
# Azure refuses to delete VM extensions (incl. the policy-deployed AzurePolicyfor* ones) while the VM is deallocated: start it first
vm_destroy() { az vm start -g callops-rg-eastus -n $2 -o none 2>/dev/null; echo "$2 started for clean extension delete"
  (cd terraform/$1 && terraform init -input=false >/dev/null && terraform destroy "${VF[@]}" 2>&1 | grep -E '^Destroy complete|Error|error:' ); }
azure_destroy_keep_rg() { (cd terraform/azure && terraform init -input=false >/dev/null &&
  T=$(terraform state list | grep -v '^azurerm_resource_group\.main$' | sed 's/^/-target=/') &&
  { [ -z "$T" ] && echo "azure: nothing to destroy"; } || terraform destroy $T 2>&1 | grep -E '^Destroy complete|Error' ); }

echo "=== M5 full hybrid rebuild @ $(date) ==="
if [ "${1:-}" != rebuild ]; then
  echo "--- pre-check (what we are about to destroy works) ---"
  step "pre: smoke AWS" smoke aws; step "pre: smoke Azure" smoke azure
  [ ${#FAILED[@]} -eq 0 ] || { echo "STOP: pre-check failed, nothing torn down"; exit 1; }
  TD=$(date +%s)
  step "teardown proxmox" vm_destroy proxmox callops-pve01 || exit 1
  step "teardown onprem" vm_destroy onprem callops-dchost || exit 1
  step "teardown azure (keep RG)" azure_destroy_keep_rg || exit 1
  step "teardown aws" tfs aws destroy
  echo "TEARDOWN total $(( $(date +%s)-TD ))s"
fi
TR=$(date +%s)
step "rebuild aws" tfs aws apply
step "rebuild azure" tfs azure apply
step "re-apply ai (new VM identity)" tfs ai apply -var azure_location=eastus
step "rebuild onprem host + roles" bash scripts/onprem_up.sh
step "rebuild AD + net + SRV01" bash scripts/onprem_ad.sh
step "rebuild proxmox stages 1-3" bash scripts/proxmox_up.sh
step "stage vendor images" bash scripts/stage_images.sh
step "rebuild nexus fabric" bash scripts/nexus_up.sh
step "rebuild nested esxi" bash scripts/esxi_up.sh
step "re-apply compliance" tfs compliance apply "${VF[@]}"
(cd terraform/backup && terraform init -input=false >/dev/null && terraform plan -input=false -no-color "${VF[@]}" 2>&1 | grep -E 'must be replaced|will be destroyed|Plan:') > /tmp/m5-backup-plan.txt
cat /tmp/m5-backup-plan.txt
if grep -q 'azurerm_backup_protected_vm.*\(must be replaced\|will be destroyed\)' /tmp/m5-backup-plan.txt; then
  echo "backup: plan would replace the protected VM item (deletes recovery points) -> not applied, left for review"
else step "re-apply backup" tfs backup apply "${VF[@]}"; fi
echo "REBUILD total $(( $(date +%s)-TR ))s"
echo "--- checks ---"
step "smoke AWS" smoke aws
step "smoke Azure" smoke azure
step "AD member verify" bash scripts/onprem_verify.sh
echo "waiting for the switches and ESXi to finish booting (15 min)"; sleep 900
step "nexus summary" bash scripts/nexus_up.sh summary
step "esxi check" bash scripts/esxi_up.sh check
echo; echo "--- result ---"
echo "total $(( $(date +%s)-T0 ))s; failed steps: ${FAILED[*]:-none}"
[ ${#FAILED[@]} -eq 0 ] && echo "PASS: hybrid stack torn down and rebuilt from code" || echo "PARTIAL: see failed steps"
