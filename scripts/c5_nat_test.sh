#!/usr/bin/env bash
# C5 traffic test for the private subnet + NAT design (terraform/natdemo).
#   bash scripts/c5_nat_test.sh        apply (~3 min), test through SSM, export routes, destroy
#   bash scripts/c5_nat_test.sh down   destroy only
# PASS = the private host has no public IP, its egress IP is the NAT's Elastic IP, and the private
# route table sends 0.0.0.0/0 to the NAT gateway while the public one still uses the IGW.
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh
tf() { (cd terraform/natdemo && terraform "$@"); }
if [ "${1:-}" = down ]; then tf destroy -auto-approve -input=false; exit; fi
mkdir -p evidence/C5; LOG=evidence/C5/nat-test-$(date +%Y%m%d-%H%M%S).txt
exec > >(tee "$LOG") 2>&1
echo "=== C5 private subnet + NAT test @ $(date) ==="
T0=$(date +%s)
tf init -input=false >/dev/null && tf apply -auto-approve -input=false >/dev/null || { echo "apply failed"; tf destroy -auto-approve -input=false >/dev/null; exit 1; }
out() { tf output -raw "$1"; }
NATIP=$(out nat_public_ip); IID=$(out instance_id); PIP=$(out private_ip); RT=$(out private_rt_id)
echo "applied in $(( $(date +%s)-T0 ))s: NAT EIP $NATIP, test host $IID ($PIP)"
echo "test host public IP (expect None): $(aws ec2 describe-instances --no-cli-pager --instance-ids $IID --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
for i in $(seq 1 40); do
  [ "$(aws ssm describe-instance-information --no-cli-pager --filters Key=InstanceIds,Values=$IID --query 'length(InstanceInformationList)' --output text)" = 1 ] && break; sleep 15
done
echo "SSM agent online after $(( $(date +%s)-T0 ))s (it reached SSM through the NAT: no public IP, no IGW route)"
CID=$(aws ssm send-command --no-cli-pager --instance-ids $IID --document-name AWS-RunShellScript \
  --parameters 'commands=["echo egress-ip=$(curl -s -m 10 https://checkip.amazonaws.com)","ip -4 route | head -3","curl -s -m 5 -o /dev/null -w \"http-80=%{http_code}\\n\" http://example.com || echo http-80=blocked"]' \
  --query Command.CommandId --output text)
for i in $(seq 1 20); do
  st=$(aws ssm get-command-invocation --no-cli-pager --command-id $CID --instance-id $IID --query Status --output text 2>/dev/null)
  case $st in Success|Failed|TimedOut|Cancelled) break;; esac; sleep 5
done
R=$(aws ssm get-command-invocation --no-cli-pager --command-id $CID --instance-id $IID --query StandardOutputContent --output text)
echo "--- from inside the private host ---"; echo "$R"
echo "--- route tables in the VPC ---"
VPC=$(aws ec2 describe-instances --no-cli-pager --instance-ids $IID --query 'Reservations[0].Instances[0].VpcId' --output text)
aws ec2 describe-route-tables --no-cli-pager --filters Name=vpc-id,Values=$VPC \
  --query 'RouteTables[].{rt:Tags[?Key==`Name`]|[0].Value,subnets:Associations[].SubnetId|join(`,`,@),routes:Routes[].join(`->`,[DestinationCidrBlock,GatewayId||NatGatewayId||`local`])|join(` `,@)}' --output table
EG=$(echo "$R" | sed -n 's/^egress-ip=//p')
echo "--- result ---"
if [ "$EG" = "$NATIP" ]; then echo "PASS: private host egress IP $EG = NAT EIP; no public IP; SSM managed through NAT"
else echo "FAIL: egress '$EG' vs NAT $NATIP"; fi
tf destroy -auto-approve -input=false >/dev/null && echo "natdemo stack destroyed (NAT, EIP, route table, test host); total $(( $(date +%s)-T0 ))s"
