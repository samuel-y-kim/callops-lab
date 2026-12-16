#!/usr/bin/env bash
# Phase 5 (V2): build pve01 (Terraform), finish Proxmox (stage 2), template/clone/snapshots (stage 3).
# Evidence -> evidence/V2/. Safe to re-run.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh; source scripts/tfout.sh
RG=callops-rg-eastus; VM=callops-pve01
run() { az vm run-command invoke -g $RG -n $VM --command-id RunShellScript --scripts @"$1" ${2:+--parameters "$2"} --query "value[0].message" -o tsv; }
(cd terraform/proxmox && cp -n ../onprem/.terraform.lock.hcl . 2>/dev/null; terraform fmt >/dev/null && terraform init -input=false >/dev/null && terraform apply -var-file=../azure/terraform.tfvars)
echo "== waiting for stage 1 (Proxmox kernel + reboot, ~8-12 min) =="
for i in $(seq 1 40); do
  k=$(az vm run-command invoke -g $RG -n $VM --command-id RunShellScript --scripts "uname -r" --query "value[0].message" -o tsv 2>/dev/null | grep -o '[0-9.]*-[0-9]*-pve' || true)
  [ -n "$k" ] && { echo "Proxmox kernel up: $k"; break; }; echo "stage 1 not done ($i/40)"; sleep 30
done
mkdir -p evidence/V2
out=evidence/V2/proxmox-$(date +%Y%m%d-%H%M%S).txt
PW=$(tfout proxmox root_password)
{ echo "== stage 2: proxmox-ve, ZFS, VLAN bridge =="; run scripts/proxmox/stage2.sh "$PW"; } | tee "$out"
unset PW
{ echo "== stage 3: template, clone, snapshots =="; run scripts/proxmox/stage3.sh; } | tee -a "$out"
echo "Saved: $out"
echo "UI: $(tfout proxmox pve_ui)"
