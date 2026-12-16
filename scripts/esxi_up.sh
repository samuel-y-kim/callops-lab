#!/usr/bin/env bash
# Phase 5 (V1 + the NFS half of S3) and Phase 8 (M1): nested ESXi 8 on pve01, driven through run-command.
#   ACCEPT_VMWARE_EULA=yes bash scripts/esxi_up.sh build   kickstart ISO + VM 401 esxi01; unattended install ~15-30 min
#   bash scripts/esxi_up.sh check   V1 + S3: NFS datastore from pve01, VM from template on VLAN 10, snapshot + revert
#   bash scripts/esxi_up.sh m1      M1 (MOP-003): move app02 from ESXi to Proxmox, same app check before and after
# Evidence -> evidence/V1/ (check also copied to evidence/S3/), evidence/M1/. Safe to re-run.
# RAM: ESXi takes 12 GB; stop it (qm stop 401 on pve01) before scripts/nexus_up.sh build (4 x 10 GB).
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh; source scripts/pverun.sh
MODE=${1:-}
case $MODE in
  build) dir=V1
         [ "${ACCEPT_VMWARE_EULA:-}" = yes ] || { echo "The kickstart's 'vmaccepteula' line accepts VMware's ESXi end user license agreement for you."
           echo "Read it (the ESXi installer shows it), then re-run: ACCEPT_VMWARE_EULA=yes bash scripts/esxi_up.sh build"; exit 2; };;
  check) dir=V1;;
  m1)    dir=M1;;
  *) echo "usage: $0 build|check|m1"; exit 2;;
esac
mkdir -p "evidence/$dir"; out=evidence/$dir/esxi-$MODE-$(date +%Y%m%d-%H%M%S).txt
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
{ echo '#!/bin/bash'
  printf 'export NXPW=%q\n' "$(tfout proxmox root_password)"
  cat scripts/proxmox/esxi_common.sh "scripts/proxmox/esxi_$MODE.sh"; } > "$tmp"
rc=0; pve_run "$tmp" | tee "$out" || rc=$?
if [ "$MODE" = check ]; then mkdir -p evidence/S3; cp "$out" evidence/S3/; fi
echo "Saved: $out"; exit $rc
