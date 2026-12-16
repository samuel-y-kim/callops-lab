#!/usr/bin/env bash
# Phase 6: 2-spine / 2-leaf Nexus 9300v fabric on pve01 (N1-N5). Configs: network/nexus/configs/.
#   bash scripts/nexus_up.sh          build + boot switches and test hosts (~2 min, then ~15 min boot)
#   bash scripts/nexus_up.sh check    collect show-command evidence (full output, see scripts/pverun.sh)
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh; source scripts/pverun.sh
MODE=${1:-build}
case $MODE in build|check) ;; *) echo "usage: $0 [build|check]"; exit 2;; esac
mkdir -p evidence/N1; out=evidence/N1/nexus-$MODE-$(date +%Y%m%d-%H%M%S).txt
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
{ echo '#!/bin/bash'
  printf 'export NXPW=%q\n' "$(tfout proxmox root_password)"
  if [ "$MODE" = build ]; then printf 'CFG_B64=%q\n' "$(tar -czf - -C network/nexus configs | base64 -w0)"; fi
  cat "scripts/proxmox/nexus_$MODE.sh"; } > "$tmp"
rc=0; pve_run "$tmp" | tee "$out" || rc=$?
echo "Saved: $out"; exit $rc
