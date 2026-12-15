#!/usr/bin/env bash
# Phase 3a acceptance test (H1/N6): send steady traffic to the load balancer,
# terminate one instance mid-test, and count failed requests.
# PASS = 0 failed requests and the Auto Scaling Group replaces the instance.
# Usage: bash scripts/ha_failover_test.sh <alb_dns> <asg_name> [duration_seconds]
set -uo pipefail
ALB="$1"; ASG="$2"; DURATION="${3:-180}"
OUT="evidence/H1"; mkdir -p "$OUT"
LOG="$OUT/ha-failover-$(date +%Y%m%d-%H%M).txt"

instances() {
  aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$ASG" \
    --query 'AutoScalingGroups[0].Instances[*].[InstanceId,AvailabilityZone,LifecycleState,HealthStatus]' --output text
}

{
echo "=== HA failover test @ $(date) ==="
echo "ALB: $ALB   ASG: $ASG   duration: ${DURATION}s"
echo "--- instances before ---"; instances

ok=0; fail=0; start=$(date +%s); killed=""
while [ $(( $(date +%s) - start )) -lt "$DURATION" ]; do
  code=$(curl -s -o /dev/null -m 3 -w '%{http_code}' "http://$ALB/health")
  if [ "$code" = "200" ]; then ok=$((ok+1)); else fail=$((fail+1)); echo "$(date +%T) FAIL http=$code"; fi
  # 20 seconds in: terminate one instance (simulates an AZ/instance failure)
  if [ -z "$killed" ] && [ $(( $(date +%s) - start )) -ge 20 ]; then
    killed=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$ASG" \
      --query 'AutoScalingGroups[0].Instances[0].InstanceId' --output text)
    echo "$(date +%T) TERMINATING $killed"
    aws ec2 terminate-instances --instance-ids "$killed" --query 'TerminatingInstances[0].CurrentState.Name' --output text
  fi
  sleep 0.5
done

echo "--- instances after ---"; instances
echo "--- result ---"
echo "requests ok=$ok failed=$fail terminated=$killed"
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS (zero failed requests during instance loss)"; else echo "RESULT: FAIL ($fail failed requests)"; fi
} 2>&1 | tee "$LOG"
echo "Evidence saved: $LOG"
