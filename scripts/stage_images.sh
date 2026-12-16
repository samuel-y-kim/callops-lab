#!/usr/bin/env bash
# Copy the vendor images from your Downloads folder to pve01 (no public IP):
# laptop -> Azure Blob (private container) -> pve01 pulls with a 55-minute read-only SAS (inside the account's 1-hour SAS policy) -> blob deleted.
# Checks SHA-256 on both ends. Usage: bash scripts/stage_images.sh
set -euo pipefail
cd "$(dirname "$0")/.."
RG=callops-rg-eastus; VM=callops-pve01; SA=callopsrstyauyf9; C=vendor-images
DL=/mnt/c/Users/samyo/Downloads
declare -A FILES=(
  [nexus9300v64.10.4.8.M.qcow2]=/var/lib/vz/template/qcow
  [VMware-VMvisor-Installer-8.0U3e-24677879.x86_64.iso]=/var/lib/vz/template/iso
)
ESXI_SHA=9782c96ffd01cc56da17ec31573da69f4cba2f9402e67c8b55d05d9472c7376a
mkdir -p evidence/V1
out=evidence/V1/stage-images-$(date +%Y%m%d-%H%M%S).txt
{
az storage container create --account-name $SA -n $C --auth-mode key -o none
for f in "${!FILES[@]}"; do
  [ -f "$DL/$f" ] || { echo "MISSING: $DL/$f (download not finished?)"; exit 1; }
  sum=$(sha256sum "$DL/$f" | cut -d' ' -f1); echo "$f  local sha256 $sum"
  [[ $f == VMware-* ]] && { [ "$sum" = "$ESXI_SHA" ] && echo "  matches Broadcom's published SHA-256" || { echo "  SHA-256 MISMATCH vs Broadcom"; exit 1; }; }
  echo "  uploading $(du -h "$DL/$f" | cut -f1) ..."; t0=$(date +%s)
  az storage blob upload --account-name $SA -c $C -n "$f" -f "$DL/$f" --auth-mode key --overwrite -o none
  echo "  uploaded in $(( $(date +%s)-t0 ))s"
  exp=$(date -u -d '+55 minutes' +%Y-%m-%dT%H:%MZ)
  url=$(az storage blob generate-sas --account-name $SA -c $C -n "$f" --permissions r --expiry "$exp" --https-only --full-uri -o tsv)
  az vm run-command invoke -g $RG -n $VM --command-id RunShellScript \
    --scripts "set -e; mkdir -p ${FILES[$f]}; wget -q -O ${FILES[$f]}/$f \"\$1\"; echo \"pve01: \$(sha256sum ${FILES[$f]}/$f)\"" \
    --parameters "$url" --query "value[0].message" -o tsv | grep -v '^\[std'
  az storage blob delete --account-name $SA -c $C -n "$f" --auth-mode key -o none && echo "  blob deleted"
done
az storage container delete --account-name $SA -n $C --auth-mode key -o none && echo "container deleted"
} | tee "$out"
echo "Saved: $out"
