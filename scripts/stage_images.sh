#!/usr/bin/env bash
# Copy vendor images from Downloads to pve01 (no public IP): laptop -> private blob -> pve01 pulls with a 55-min read-only SAS.
# SHA-256 checked on both ends. The blobs are KEPT as an image cache (~3.3 GB, ~$0.07/month, private, key/SAS only),
# so a rebuild (M5) skips the 30-min laptop upload and the local hash. Usage: bash scripts/stage_images.sh   (purge: ... purge)
set -euo pipefail
cd "$(dirname "$0")/.."
RG=callops-rg-eastus; VM=callops-pve01; SA=callopsrstyauyf9; C=vendor-images
DL=/mnt/c/Users/samyo/Downloads
export AZURE_STORAGE_AUTH_MODE=key
declare -A FILES=(
  [nexus9300v64.10.4.8.M.qcow2]=/var/lib/vz/template/qcow
  [VMware-VMvisor-Installer-8.0U3e-24677879.x86_64.iso]=/var/lib/vz/template/iso
)
ESXI_SHA=9782c96ffd01cc56da17ec31573da69f4cba2f9402e67c8b55d05d9472c7376a
if [ "${1:-}" = purge ]; then az storage container delete --account-name $SA -n $C --auth-mode key -o none && echo "image cache deleted"; exit 0; fi
mkdir -p evidence/V1
out=evidence/V1/stage-images-$(date +%Y%m%d-%H%M%S).txt
{
az storage container create --account-name $SA -n $C --auth-mode key -o none 2>/dev/null
for f in "${!FILES[@]}"; do
  dir=${FILES[$f]}
  sum=$(az storage blob metadata show --account-name $SA -c $C -n "$f" --auth-mode key --query sha256 -o tsv 2>/dev/null || true)
  if [ -n "$sum" ]; then
    echo "$f  in the blob cache (sha256 $sum), no upload"
  else
    [ -f "$DL/$f" ] || { echo "MISSING: $DL/$f"; exit 1; }
    sum=$(sha256sum "$DL/$f" | cut -d' ' -f1); echo "$f  local sha256 $sum"
    echo "  uploading $(du -h "$DL/$f" | cut -f1) ..."; t0=$(date +%s)
    az storage blob upload --account-name $SA -c $C -n "$f" -f "$DL/$f" --auth-mode key --overwrite -o none --only-show-errors --metadata sha256=$sum
    echo "  uploaded in $(( $(date +%s)-t0 ))s"
  fi
  [[ $f == VMware-* ]] && { [ "$sum" = "$ESXI_SHA" ] && echo "  matches Broadcom's published SHA-256" || { echo "  SHA-256 MISMATCH vs Broadcom"; exit 1; }; }
  exp=$(date -u -d '+55 minutes' +%Y-%m-%dT%H:%MZ)
  url=$(az storage blob generate-sas --account-name $SA -c $C -n "$f" --permissions r --expiry "$exp" --https-only --full-uri --auth-mode key -o tsv 2>/dev/null)
  res=$(az vm run-command invoke -g $RG -n $VM --command-id RunShellScript \
    --scripts "set -e; mkdir -p $dir; wget -nv -O '$dir/$f' '$url'; echo REMOTE_SHA=\$(sha256sum '$dir/$f' | cut -d' ' -f1)" \
    --query "value[0].message" -o tsv)
  remote=$(grep -o 'REMOTE_SHA=[0-9a-f]*' <<<"$res" | cut -d= -f2 || true)
  echo "  pve01 sha256 ${remote:-<none>}"
  if [ "$remote" = "$sum" ]; then
    echo "  MATCH: $dir/$f on pve01"
  else
    echo "  FAILED on pve01. "; echo "$res" | sed 's/^/    /'; exit 1
  fi
done
} 2>&1 | tee "$out"
echo "Saved: $out"
