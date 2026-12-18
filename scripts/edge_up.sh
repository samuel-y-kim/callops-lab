#!/usr/bin/env bash
# N3/N7: DC edge on pve01 - leaf2 (border leaf) eBGP to edge1 (FRR + nftables), path to the clouds.
#   bash scripts/edge_up.sh          build edge1 + border link, print BGP evidence   (~20 min incl. leaf2 reboot)
#   bash scripts/edge_up.sh test     host traceroute / app / deny tests from the fabric hosts
#   bash scripts/edge_up.sh down     remove edge1 (leaf2 config stays; session just goes idle)
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
RG=callops-rg-eastus; VM=callops-pve01; MODE=${1:-build}
mkdir -p evidence/N7; out=evidence/N7/edge-$MODE-$(date +%Y%m%d-%H%M%S).txt
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
{ echo '#!/bin/bash'
  printf 'export NXPW=%q\n' "$(tfout proxmox root_password)"
  case $MODE in
    build) printf 'CFG_B64=%q\n' "$(tar -czf - -C network nexus/configs edge | base64 -w0)"; cat scripts/proxmox/edge_build.sh ;;
    test)  printf 'AZ_APP=%q\nAWS_APP=%q\n' \
             "$(az vm list-ip-addresses -g $RG -n callops-vm --query '[0].virtualMachine.network.privateIpAddresses[0]' -o tsv)" \
             "$(aws ec2 describe-instances --no-cli-pager --filters Name=tag:Name,Values=callops-app Name=instance-state-name,Values=running \
                 --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)"
           cat scripts/proxmox/edge_test.sh ;;
    down)  echo 'qm stop 320 >/dev/null 2>&1; qm destroy 320 --purge && echo "edge1 removed"' ;;
  esac; } > "$tmp"
az vm run-command invoke -g $RG -n $VM --command-id RunShellScript --scripts @"$tmp" --query "value[0].message" -o tsv | tee "$out"
echo "Saved: $out"
