#!/usr/bin/env bash
# C3b: active-active VPN failover drill (+ C5 route export with the VPN up).
#   bash scripts/c3b_failover.sh        apply vpn (gateway ~30-45 min) -> 4 tunnels/4 BGP up -> probe -> kill tunnels -> measure -> restore -> destroy
#   bash scripts/c3b_failover.sh keep   same, but leave the VPN up afterwards
# Probe: Azure callops-vm curls the AWS app's PRIVATE IP every 0.5 s (only reachable through the VPN), logged on the VM.
# Kill 1: delete the Azure connection of the tunnel BGP is using. Kill 2: delete every connection of that Azure instance
# (the whole instance gone). Result = longest gap of failed probes after each kill.
# Evidence: evidence/C3b/failover-<time>.txt, evidence/C5/routes-vpn-<time>.txt
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh; source scripts/tfout.sh
RG=callops-rg-eastus; AZVM=callops-vm; GW=callops-vpn-gw; MODE=${1:-}
mkdir -p evidence/C3b evidence/C5; TS=$(date +%Y%m%d-%H%M%S)
OUT=evidence/C3b/failover-$TS.txt; ROUTES=evidence/C5/routes-vpn-$TS.txt
exec > >(tee "$OUT") 2>&1
LOC=$(sed -n 's/^location *= *"\(.*\)"/\1/p' terraform/azure/chosen.auto.tfvars 2>/dev/null); LOC=${LOC:-eastus}
vm() { az vm run-command invoke -g $RG -n $AZVM --command-id RunShellScript --scripts "$1" --query "value[0].message" -o tsv; }
tunnels() { aws ec2 describe-vpn-connections --no-cli-pager --filters Name=tag:Project,Values=callops-lab Name=state,Values=available \
  --query 'VpnConnections[].VgwTelemetry[].[OutsideIpAddress,Status,StatusMessage]' --output text; }
bgp() { az network vnet-gateway list-bgp-peer-status -g $RG -n $GW --query "value[].[neighbor,state,routesReceived]" -o tsv; }

echo "=== C3b active-active VPN failover @ $(date) ==="
T0=$(date +%s)
(cd terraform/vpn && terraform init -input=false >/dev/null && terraform apply -auto-approve -input=false -var azure_location=$LOC 2>&1 | grep -E '^Apply complete|Error') || exit 1
echo "apply took $(( $(date +%s)-T0 ))s"
echo "--- waiting for 4 tunnels UP and 4 BGP peers Connected ---"
for i in $(seq 1 40); do
  up=$(tunnels | grep -c UP); conn=$(bgp | grep -c Connected)
  echo "$(date +%T) tunnels UP $up/4, BGP Connected $conn/4"; [ "$up" -eq 4 ] && [ "$conn" -ge 4 ] && break; sleep 30
done
tunnels; bgp
AWSIP=$(aws ec2 describe-instances --no-cli-pager --filters Name=tag:Name,Values=callops-app Name=instance-state-name,Values=running --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)
echo "AWS app private IP $AWSIP"

{ echo "=== C5 route export with the VPN up @ $(date) ==="
  echo "--- AWS callops-public-rt (VGW-propagated routes) ---"
  aws ec2 describe-route-tables --no-cli-pager --filters Name=tag:Name,Values=callops-public-rt --query 'RouteTables[].Routes[].[DestinationCidrBlock,GatewayId,Origin,State]' --output text
  echo "--- Azure callops-vm NIC effective routes ---"
  az network nic show-effective-route-table -g $RG -n callops-nic --query "value[].[source,state,join(',',addressPrefix),nextHopType,join(',',nextHopIpAddress)]" -o tsv
  echo "--- Azure gateway learned routes ---"
  az network vnet-gateway list-learned-routes -g $RG -n $GW --query "value[].[network,origin,sourcePeer,asPath]" -o tsv
} | tee "$ROUTES"

echo "--- start probe on $AZVM ---"
vm "systemctl stop c3probe 2>/dev/null; rm -f /var/tmp/c3probe.log; systemd-run --unit c3probe bash -c 'while true; do if curl -s -m 1 -o /dev/null http://$AWSIP:8000/health; then r=ok; else r=FAIL; fi; echo \"\$(date +%s.%N) \$r\" >> /var/tmp/c3probe.log; sleep 0.5; done'; sleep 20; tail -3 /var/tmp/c3probe.log"

# Which tunnel is AWS using? The route AWS installs for 10.30.0.0/16 comes from one BGP peer; Azure shows which peer carries
# routes it receives. Kill 1 = the connection of the AWS tunnel whose outside IP the active VGW telemetry lists first with routes.
ACTIVE=$(aws ec2 describe-vpn-connections --no-cli-pager --filters Name=tag:Project,Values=callops-lab Name=state,Values=available \
  --query 'VpnConnections[].VgwTelemetry[?AcceptedRouteCount>`0`].OutsideIpAddress' --output text | tr '\t' '\n' | head -1)
KILL1=$(az network local-gateway list -g $RG --query "[?gatewayIpAddress=='$ACTIVE'].name" -o tsv | sed 's/callops-lng-aws-//')
echo "AWS tunnel with accepted routes: $ACTIVE -> Azure connection callops-conn-aws-$KILL1"
sleep 30
K1=$(date +%s.%N); echo "$(date +%T) KILL 1: delete connection callops-conn-aws-$KILL1 (one tunnel)"
az network vpn-connection delete -g $RG -n callops-conn-aws-$KILL1
echo "$(date +%T) deleted"; sleep 120; tunnels; bgp
INST=${KILL1:0:2}
K2=$(date +%s.%N); echo "$(date +%T) KILL 2: delete the other connection of Azure instance $INST (instance $INST has no tunnels left)"
for c in ${INST}t1 ${INST}t2; do [ "$c" = "$KILL1" ] || az network vpn-connection delete -g $RG -n callops-conn-aws-$c; done
echo "$(date +%T) deleted"; sleep 120; tunnels; bgp
echo "--- probe results ---"
LOG=$(vm "systemctl stop c3probe; cat /var/tmp/c3probe.log")
echo "$LOG" | awk -v k1=$K1 -v k2=$K2 '
  $2=="ok"||$2=="FAIL" { n++; if($2=="FAIL"){f++; if(!s) s=$1; e=$1} else if(s){ g=e-s+0.5; if(g>mg){mg=g; ms=s}; s=0 } }
  END { if(s){g=e-s+0.5; if(g>mg){mg=g; ms=s}}
        printf "probes %d, failed %d (%.1f%%)\n", n, f, 100*f/(n?n:1)
        if(mg>0) printf "longest outage %.1f s, starting %.1f s after kill 1 / %.1f s after kill 2\n", mg, ms-k1, ms-k2; else print "no failed probe: zero downtime" }'
echo "$LOG" | awk '$2=="FAIL"' | head -20
echo "--- restore: terraform re-creates the deleted connections ---"
(cd terraform/vpn && terraform apply -auto-approve -input=false -var azure_location=$LOC 2>&1 | grep -E '^Apply complete|Error')
for i in $(seq 1 20); do up=$(tunnels | grep -c UP); echo "$(date +%T) tunnels UP $up/4"; [ "$up" -eq 4 ] && break; sleep 30; done
if [ "$MODE" != keep ]; then
  echo "--- destroy vpn stack (gateway ~\$0.36/h) ---"
  (cd terraform/vpn && terraform destroy -auto-approve -input=false -var azure_location=$LOC 2>&1 | grep -E '^Destroy complete|Error')
fi
echo "total $(( $(date +%s)-T0 ))s. Evidence: $OUT, $ROUTES"
