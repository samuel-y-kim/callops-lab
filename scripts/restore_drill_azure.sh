#!/usr/bin/env bash
# Phase 3d (H3, Azure side): restore drill.
# Restores the newest recovery point of callops-vm as a NEW VM (callops-vm-restore) in the
# same VNet/subnet, then measures:
#   RTO = restore started -> restored app answers /health (checked from callops-vm over the VNet)
#   Recovery-point age = restore started - recovery point time (RPO target <= 24 h)
# The original VM is never touched. The restored VM, its NIC and disks are deleted at the end
# unless KEEP=1 is set. Evidence: evidence/H3/azure-restore-<timestamp>.txt
# Usage: bash scripts/restore_drill_azure.sh
set -uo pipefail
RG="callops-rg-eastus"; VNET="callops-vnet"; SUBNET="callops-app-subnet"; NEWVM="callops-vm-restore"
RTO_TARGET=900; RPO_TARGET=86400
OUT="evidence/H3"; mkdir -p "$OUT"
LOG="$OUT/azure-restore-$(date +%Y%m%d-%H%M%S).txt"
source scripts/tfout.sh || { echo "run from the repo root"; exit 1; }
VAULT=$(tfout backup azure_vault); SRC=$(tfout backup azure_protected_vm)
SA=$(tfout backup azure_restore_staging_sa)
B="-g $RG -v $VAULT -c $SRC -i $SRC"                 # item selector (restore-disks takes only this)
BL="$B --backup-management-type AzureIaasVM"          # listing commands also need the type

{
echo "=== Azure restore drill @ $(date) ==="
if az vm show -g "$RG" -n "$NEWVM" >/dev/null 2>&1; then echo "ABORT: $NEWVM already exists (delete it first)"; exit 2; fi
RP=$(az backup recoverypoint list $BL --query "reverse(sort_by([], &properties.recoveryPointTime))[0].name" -o tsv)
RP_TIME=$(az backup recoverypoint list $BL --query "reverse(sort_by([], &properties.recoveryPointTime))[0].properties.recoveryPointTime" -o tsv)
[ -z "$RP" ] && { echo "ABORT: no recovery point"; exit 3; }
[ -z "$RP_TIME" ] && { echo "ABORT: could not read recovery point time"; exit 3; }
echo "Recovery point: $RP (time $RP_TIME)   staging storage: $SA"

T0=$(date +%s); echo "$(date +%T) RESTORE START (new VM $NEWVM)"
JOB=$(az backup restore restore-disks $B --rp-name "$RP" --storage-account "$SA" \
  --restore-mode AlternateLocation --target-resource-group "$RG" --target-vm-name "$NEWVM" \
  --target-vnet-name "$VNET" --target-vnet-resource-group "$RG" --target-subnet-name "$SUBNET" \
  --query name -o tsv) || { echo "ABORT: restore request failed"; exit 4; }
echo "Restore job: $JOB"
while :; do
  ST=$(az backup job show -g "$RG" -v "$VAULT" -n "$JOB" --query properties.status -o tsv)
  echo "$(date +%T) job: $ST"
  case "$ST" in Completed|CompletedWithWarnings) break;; Failed|Cancelled) echo "RESULT: FAIL (job $ST)"; exit 5;; esac
  sleep 30
done

IP=$(az vm list-ip-addresses -g "$RG" -n "$NEWVM" --query "[0].virtualMachine.network.privateIpAddresses[0]" -o tsv)
echo "$(date +%T) restored VM up, private IP $IP; checking the app from $SRC over the VNet"
OK=0
while [ $(( $(date +%s) - T0 )) -lt 3600 ]; do
  BODY=$(az vm run-command invoke -g "$RG" -n "$SRC" --command-id RunShellScript \
    --scripts "curl -s -m 5 http://$IP:8000/health" --query "value[0].message" -o tsv 2>/dev/null | grep -o '{.*}' || true)
  if echo "$BODY" | grep -q '"status":"ok"'; then OK=1; break; fi
  echo "$(date +%T) app not answering yet"; sleep 15
done
T1=$(date +%s)

RTO=$((T1 - T0)); AGE=$((T0 - $(date -d "$RP_TIME" +%s)))   # recoveryPointTime carries its own UTC offset/Z
echo "--- result ---"
[ "$OK" -eq 1 ] && echo "restored app /health: $BODY" || echo "restored app never answered /health within 60 min"
echo "RTO (restore start -> app healthy): ${RTO}s ($((RTO/60)) min $((RTO%60)) s)  target <= $((RTO_TARGET/60)) min"
echo "recovery point age at restore: $((AGE/3600)) h $(((AGE%3600)/60)) min  (RPO target <= 24 h)"
if [ "$OK" -eq 1 ] && [ "$RTO" -le "$RTO_TARGET" ] && [ "$AGE" -le "$RPO_TARGET" ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; fi

if [ "${KEEP:-0}" != 1 ]; then
  IDS=$(az vm show -g "$RG" -n "$NEWVM" --query "[networkProfile.networkInterfaces[].id, storageProfile.osDisk.managedDisk.id, storageProfile.dataDisks[].managedDisk.id][]" -o tsv)
  # public IPs the restore attached to the NIC (found by the Dec 16 compliance scan as an orphan)
  PIPS=$(for id in $IDS; do case $id in */networkInterfaces/*) az network nic show --ids "$id" --query "ipConfigurations[].publicIPAddress.id" -o tsv;; esac; done)
  az vm delete -g "$RG" -n "$NEWVM" --yes
  for id in $IDS $PIPS; do az resource delete --ids "$id" >/dev/null && echo "deleted ${id##*/}"; done
  echo "Restored VM $NEWVM and its NIC/disks/public IP deleted (set KEEP=1 to keep them)"
fi
} 2>&1 | tee "$LOG"
echo "Evidence saved: $LOG"
