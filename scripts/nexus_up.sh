#!/usr/bin/env bash
# Phase 6: 2-spine / 2-leaf Nexus 9300v fabric on pve01 (N1-N5). Configs: network/nexus/configs/.
#   bash scripts/nexus_up.sh          build + boot switches and test hosts (~2 min, then ~15 min boot)
#   bash scripts/nexus_up.sh check    collect show-command evidence
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
RG=callops-rg-eastus; VM=callops-pve01; MODE=${1:-build}
mkdir -p evidence/N1; out=evidence/N1/nexus-$MODE-$(date +%Y%m%d-%H%M%S).txt
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
{ echo '#!/bin/bash'
  printf 'export NXPW=%q\n' "$(tfout proxmox root_password)"
  [ "$MODE" = build ] && printf 'CFG_B64=%q\n' "$(tar -czf - -C network/nexus configs | base64 -w0)"
  cat scripts/proxmox/nexus_$MODE.sh; } > "$tmp"
az vm run-command invoke -g $RG -n $VM --command-id RunShellScript --scripts @"$tmp" --query "value[0].message" -o tsv | tee "$out"
echo "Saved: $out"
