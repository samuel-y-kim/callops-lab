#!/usr/bin/env bash
# Phase 8 (M2) hardware refresh: every app host in the HA ASG is replaced by a new instance on new
# "hardware" (t3.micro -> t3.small) through an ASG instance refresh (launch new, wait healthy, drain old
# from the ALB, terminate old) while continuous traffic runs. PASS = 0 failed requests.
#   bash scripts/hw_refresh.sh        build HA stack (~6 min), refresh (~15 min), evidence -> evidence/M2/
#   bash scripts/hw_refresh.sh down   destroy the HA stack
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh; source scripts/tfout.sh
OLD=${OLD:-t3.micro}; NEW=${NEW:-t3.small}; REF=${REF:-feea544}
TFV=(-var-file=../aws/terraform.tfvars -var deletion_protection=false -var blue_ref=$REF -var green_ref= -auto-approve -input=false)
tf() { (cd terraform/ha && terraform "$@"); }
if [ "${1:-}" = down ]; then tf destroy "${TFV[@]}"; exit; fi
tf init -input=false >/dev/null
tf apply "${TFV[@]}" -var instance_type=$OLD >/dev/null || { echo "apply failed"; exit 1; }
ALB=$(tfout ha alb_dns); TB=$(tfout ha tg_blue_arn); ASG=$(tfout ha asg_name)
mkdir -p evidence/M2; LOG=evidence/M2/hw-refresh-$(date +%Y%m%d-%H%M%S).txt
healthy() { aws elbv2 describe-target-health --no-cli-pager --target-group-arn "$TB" --query 'length(TargetHealthDescriptions[?TargetHealth.State==`healthy`])' --output text; }
hosts() { aws ec2 describe-instances --no-cli-pager --filters "Name=tag:aws:autoscaling:groupName,Values=$ASG" "Name=instance-state-name,Values=pending,running" \
  --query 'Reservations[].Instances[].[InstanceId,InstanceType,Placement.AvailabilityZone]' --output text | sort | tr '\t' ' ' | paste -sd ';'; }
{
echo "=== M2 hardware refresh @ $(date) : $OLD -> $NEW (ASG $ASG) ==="
for i in $(seq 1 60); do [ "$(healthy)" -ge 2 ] && break; sleep 10; done
echo "$(date +%T) healthy=$(healthy) old hosts: $(hosts)"
[ "$(healthy)" -ge 2 ] || { echo "ABORT: targets not healthy"; exit 1; }
# continuous traffic, ALB IP pinned (the local WSL resolver is slow, see M4)
ip=$(getent ahostsv4 "$ALB" | awk 'NR==1{print $1}'); P=$(mktemp)
( while :; do c=$(curl -s -o /dev/null -m 3 -w '%{http_code}' --resolve "$ALB:80:$ip" "http://$ALB/health"); echo "$(date +%T) $c"; sleep 0.2; done ) > "$P" &
PID=$!; T0=$(date +%s)
tf apply "${TFV[@]}" -var instance_type=$NEW >/dev/null && echo "$(date +%T) launch template -> $NEW; instance refresh started"
while :; do
  s=$(aws autoscaling describe-instance-refreshes --no-cli-pager --auto-scaling-group-name "$ASG" --max-records 1 \
    --query 'InstanceRefreshes[0].[Status,PercentageComplete]' --output text)
  echo "$(date +%T) refresh $s | healthy=$(healthy) | $(hosts)"
  case "$s" in Successful*|Failed*|Cancelled*) break;; esac
  [ $(( $(date +%s) - T0 )) -gt 2400 ] && { echo "timeout"; break; }
  sleep 60
done
sleep 30; kill $PID
tot=$(wc -l < "$P"); bad=$(grep -vc ' 200$' "$P")
echo "--- result ---"
echo "window $(( $(date +%s) - T0 ))s, requests $tot, failed $bad"; grep -v ' 200$' "$P" | head -5
echo "new hosts: $(hosts)"
[ "$bad" -eq 0 ] && echo "PASS: all hosts replaced ($OLD -> $NEW) with zero failed requests" || echo "FAIL: $bad failed requests"
rm -f "$P"
} 2>&1 | tee "$LOG"
echo "Saved: $LOG  (tear down: bash scripts/hw_refresh.sh down)"
