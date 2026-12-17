#!/usr/bin/env bash
# V1/S3: nested ESXi 8 on pve01 (unattended kickstart), VLAN 10/20 port groups, NFS datastore from ZFS.
#   bash scripts/esxi_up.sh          build (~2 min) then ~15 min unattended install
#   bash scripts/esxi_up.sh check    collect evidence over SSH from pve01
#   bash scripts/esxi_up.sh vm       V1: VM cloned from the golden image on VLAN 10, ping, snapshot + revert
#   bash scripts/esxi_up.sh move     M1: cold-move that VM to Proxmox, same app check before and after
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
RG=callops-rg-eastus; VM=callops-pve01; MODE=${1:-build}
ROW=V1; [ "$MODE" = move ] && ROW=M1
mkdir -p evidence/$ROW; out=evidence/$ROW/esxi-$MODE-$(date +%Y%m%d-%H%M%S).txt
BODY=scripts/proxmox/esxi_build.sh; [ -f scripts/proxmox/esxi_$MODE.sh ] && BODY=scripts/proxmox/esxi_$MODE.sh
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
{ echo '#!/bin/bash'
  printf 'export ESXPW=%q MODE=%q\n' "$(tfout proxmox root_password)" "$MODE"
  cat "$BODY"; } > "$tmp"
az vm run-command invoke -g $RG -n $VM --command-id RunShellScript --scripts @"$tmp" --query "value[0].message" -o tsv | sed 's/rootpw .*/rootpw ***/' | tee "$out"
echo "Saved: $out"
