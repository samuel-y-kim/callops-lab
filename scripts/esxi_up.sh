#!/usr/bin/env bash
# V1/S3: nested ESXi 8 on pve01 (unattended kickstart), VLAN 10/20 port groups, NFS datastore from ZFS.
#   bash scripts/esxi_up.sh          build (~2 min) then ~15 min unattended install
#   bash scripts/esxi_up.sh check    collect evidence over SSH from pve01
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
RG=callops-rg-eastus; VM=callops-pve01; MODE=${1:-build}
mkdir -p evidence/V1; out=evidence/V1/esxi-$MODE-$(date +%Y%m%d-%H%M%S).txt
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
{ echo '#!/bin/bash'
  printf 'export ESXPW=%q MODE=%q\n' "$(tfout proxmox root_password)" "$MODE"
  cat scripts/proxmox/esxi_build.sh; } > "$tmp"
az vm run-command invoke -g $RG -n $VM --command-id RunShellScript --scripts @"$tmp" --query "value[0].message" -o tsv | sed 's/rootpw .*/rootpw ***/' | tee "$out"
echo "Saved: $out"
