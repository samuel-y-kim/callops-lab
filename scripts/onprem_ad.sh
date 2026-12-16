#!/usr/bin/env bash
# Phase 5: create callops.lab, then network/DHCP/GPOs. Saves evidence to evidence/S1/.
set -euo pipefail
cd "$(dirname "$0")/.."
RG=callops-rg-eastus; VM=callops-dchost
run() { az vm run-command invoke -g $RG -n $VM --command-id RunPowerShellScript --scripts @"$1" "${@:2}" --query "value[].message" -o tsv; }
PW=$(source scripts/tfout.sh; tfout onprem admin_password)
echo "== step 2: AD forest (reboots) =="
run scripts/onprem/02-ad-forest.ps1 --parameters "dsrm=$PW"
unset PW
echo "== waiting for DC reboot =="
sleep 90
for i in $(seq 1 20); do az vm run-command invoke -g $RG -n $VM --command-id RunPowerShellScript --scripts "(Get-ADDomain).DNSRoot" --query "value[0].message" -o tsv 2>/dev/null | grep -q callops.lab && break; echo "AD not up yet ($i/20)"; sleep 20; done
echo "== step 3: network, DHCP, GPOs =="
mkdir -p evidence/S1
out=evidence/S1/ad-net-dhcp-gpo-$(date +%Y%m%d-%H%M%S).txt
run scripts/onprem/03-net-dhcp-gpo.ps1 | tee "$out"
echo "Saved: $out"
echo "== step 4: Hyper-V VM by PowerShell, joined to AD (download ~10 GB, 20-40 min) =="
mkdir -p evidence/V3
PW=$(source scripts/tfout.sh; tfout onprem admin_password)
out=evidence/V3/hyperv-vm-$(date +%Y%m%d-%H%M%S).txt
run scripts/onprem/04-hyperv-vm.ps1 --parameters "pw=$PW" | tee "$out"
unset PW
echo "Saved: $out"
