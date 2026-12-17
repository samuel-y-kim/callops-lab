#!/usr/bin/env bash
# C4/N7: DC fabric host -> border leaf -> edge1 -> Azure, and on through the AWS <-> Azure VPN to EC2's private IP.
#   bash scripts/c4_dc_cloud.sh        apply vpn -> 4 tunnels UP -> edge_up.sh test -> destroy vpn
#   bash scripts/c4_dc_cloud.sh keep   leave the VPN up afterwards
# Needs edge1 built (scripts/edge_up.sh). Evidence: evidence/C4/c4-<time>.txt (+ the edge test file in evidence/N7/).
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh
RG=callops-rg-eastus; GW=callops-vpn-gw; MODE=${1:-}
mkdir -p evidence/C4; OUT=evidence/C4/c4-$(date +%Y%m%d-%H%M%S).txt
exec > >(tee "$OUT") 2>&1
LOC=$(sed -n 's/^location *= *"\(.*\)"/\1/p' terraform/azure/chosen.auto.tfvars 2>/dev/null); LOC=${LOC:-eastus}
tunnels() { aws ec2 describe-vpn-connections --no-cli-pager --filters Name=tag:Project,Values=callops-lab Name=state,Values=available \
  --query 'VpnConnections[].VgwTelemetry[].[OutsideIpAddress,Status]' --output text; }
echo "=== C4 DC -> cloud @ $(date) ==="
T0=$(date +%s)
(cd terraform/vpn && terraform init -input=false >/dev/null && terraform apply -auto-approve -input=false -var azure_location=$LOC 2>&1 | grep -E '^Apply complete|Error') || exit 1
echo "vpn apply took $(( $(date +%s)-T0 ))s"
for i in $(seq 1 40); do up=$(tunnels | grep -c UP); echo "$(date +%T) tunnels UP $up/4"; [ "$up" -ge 2 ] && break; sleep 30; done
sleep 60   # BGP routes into the VNet and the VPC route table
echo "--- effective route to AWS on pve01's NIC (DC subnet) ---"
NIC=$(az vm show -g $RG -n callops-pve01 --query 'networkProfile.networkInterfaces[0].id' -o tsv)
az network nic show-effective-route-table --ids "$NIC" --query "value[?contains(addressPrefix[0],'10.20.')].[addressPrefix[0],nextHopType,join(',',nextHopIpAddress)]" -o tsv
echo "--- fabric host tests (h2 VLAN 10, h3 VLAN 20) ---"
bash scripts/edge_up.sh test
if [ "$MODE" != keep ]; then
  echo "--- destroying the VPN stack (cost) ---"
  (cd terraform/vpn && terraform destroy -auto-approve -input=false -var azure_location=$LOC 2>&1 | grep -E '^Destroy complete|Error')
fi
echo "=== done in $(( $(date +%s)-T0 ))s ==="
