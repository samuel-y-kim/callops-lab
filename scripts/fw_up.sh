#!/usr/bin/env bash
# Phase 7: deploy FortiGate + Palo Alto (terraform/firewalls), configure the Palo Alto over its API, wait for tunnels + BGP.
#   bash scripts/fw_up.sh          deploy + configure      (marketplace terms must already be accepted)
#   bash scripts/fw_up.sh down     destroy the firewall stack
# Evidence: evidence/F1/fw-up-<time>.txt
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh; source scripts/tfout.sh
VF=(-var-file=../aws/terraform.tfvars -var-file=../azure/terraform.tfvars)
if [ "${1:-}" = down ]; then
  (cd terraform/firewalls && terraform destroy -auto-approve -input=false "${VF[@]}" 2>&1 | grep -E 'Destroy complete|Error'); exit
fi
mkdir -p evidence/F1; OUT=evidence/F1/fw-up-$(date +%Y%m%d-%H%M%S).txt
exec > >(tee "$OUT") 2>&1
T0=$(date +%s); echo "=== phase 7 firewalls up @ $(date) ==="
for u in fortinet:fortinet_fortigate-vm_v5:fortinet_fg-vm_payg_2023 paloaltonetworks:vmseries-flex:bundle1; do
  echo "terms $u accepted: $(az vm image terms show --urn $u:latest --query accepted -o tsv)"
done
(cd terraform/firewalls && terraform init -input=false >/dev/null && terraform apply -auto-approve -input=false "${VF[@]}" 2>&1 | grep -E 'Apply complete|Error|error') || exit 1
echo "apply took $(( $(date +%s)-T0 ))s"
FGT=$(tfout firewalls fgt_public_ip); PAM=$(tfout firewalls pa_mgmt_ip)
PW=$(tfout firewalls fw_password); PSK=$(tfout firewalls pa_psk)
echo "FortiGate $FGT, Palo Alto mgmt $PAM"
echo "--- Palo Alto configuration over the XML API ---"
python3 scripts/pa_config.py "$PAM" paadmin "$PW" "$FGT" "$PSK"
unset PW PSK
fgt() { ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR callops-cli@$FGT "$@"; }
echo "--- FortiGate: wait for tunnels + BGP ---"
for i in $(seq 1 30); do
  up=$(fgt "get vpn ipsec tunnel summary" 2>/dev/null | grep -c "selectors(total,up): 1/1")
  bgp=$(fgt "get router info bgp summary" 2>/dev/null | grep -cE '^169\.254\.[0-9.]+ +4 +[0-9]+ .* [0-9]+$')
  echo "$(date +%T) tunnels up $up/3, BGP established $bgp/3"; [ "$up" -ge 3 ] && [ "$bgp" -ge 3 ] && break; sleep 30
done
fgt "get system status" | grep -E 'Version|Serial|License'
fgt "get vpn ipsec tunnel summary"
fgt "get router info bgp summary"
fgt "get router info routing-table bgp"
echo "total $(( $(date +%s)-T0 ))s"
