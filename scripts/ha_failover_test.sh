#!/usr/bin/env bash
# Phase 3a acceptance test (H1/N6). Sends steady traffic to the load balancer and removes one instance mid-test.
#   graceful: ASG-initiated termination -> target is drained first (planned maintenance / scale-in).
#             PASS = 0 failed requests and 2 healthy instances at the end.
#   crash:    instance killed abruptly (sudden failure).
#             PASS = traffic recovers within MAX_RECOVERY seconds and the ASG brings a replacement to InService/Healthy.
# Usage: bash scripts/ha_failover_test.sh <alb_dns> <asg_name> <graceful|crash> [duration_seconds]
set -uo pipefail
ALB="$1"; ASG="$2"; MODE="${3:-graceful}"; DURATION="${4:-180}"; MAX_RECOVERY=15
OUT="evidence/H1"; mkdir -p "$OUT"
LOG="$OUT/ha-${MODE}-$(date +%Y%m%d-%H%M).txt"

instances() {
  aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$ASG" \
    --query 'AutoScalingGroups[0].Instances[*].[InstanceId,AvailabilityZone,LifecycleState,HealthStatus]' --output text
}

{
echo "=== HA failover test ($MODE) @ $(date) ==="
echo "ALB: $ALB   ASG: $ASG   duration: ${DURATION}s"
echo "--- instances before ---"; instances

ok=0; fail=0; start=$(date +%s); killed=""; kill_t=0; first_fail_t=0; last_fail_t=0
while [ $(( $(date +%s) - start )) -lt "$DURATION" ]; do
  code=$(curl -s -o /dev/null -m 3 -w '%{http_code}' "http://$ALB/health")
  now=$(date +%s)
  if [ "$code" = "200" ]; then ok=$((ok+1)); else fail=$((fail+1)); [ "$first_fail_t" -eq 0 ] && first_fail_t=$now; last_fail_t=$now; echo "$(date +%T) FAIL http=$code"; fi
  if [ -z "$killed" ] && [ $(( now - start )) -ge 20 ]; then
    killed=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$ASG" \
      --query 'AutoScalingGroups[0].Instances[0].InstanceId' --output text)
    kill_t=$(date +%s)  # after the lookup, right before the terminate call
    if [ "$MODE" = "graceful" ]; then
      echo "$(date +%T) GRACEFUL TERMINATE (ASG drains target first) $killed"
      aws autoscaling terminate-instance-in-auto-scaling-group --instance-id "$killed" \
        --no-should-decrement-desired-capacity --query 'Activity.StatusCode' --output text
    else
      echo "$(date +%T) CRASH (abrupt EC2 terminate) $killed"
      aws ec2 terminate-instances --instance-ids "$killed" --query 'TerminatingInstances[0].CurrentState.Name' --output text
    fi
  fi
  sleep 0.5
done

echo "--- instances after ---"; instances
echo "--- result ---"
total=$((ok+fail))
echo "requests total=$total ok=$ok failed=$fail removed=$killed"
if [ "$total" -gt 0 ]; then awk -v o="$ok" -v t="$total" 'BEGIN{printf "availability during test: %.2f%%\n", 100*o/t}'; fi
healthy=$(instances | awk '$3=="InService" && $4=="Healthy"' | wc -l)
if [ "$MODE" = "graceful" ]; then
  if [ "$fail" -eq 0 ] && [ "$healthy" -ge 2 ]; then echo "RESULT: PASS (zero failed requests; $healthy healthy instances)"
  else echo "RESULT: FAIL (failed=$fail, healthy=$healthy)"; fi
else
  # Pass metric = customer-impact window (first failed request -> last failed request).
  # kill -> last failure is also reported: it includes the seconds the instance keeps serving while it shuts down.
  rec=0; since_kill=0
  if [ "$first_fail_t" -gt 0 ]; then rec=$(( last_fail_t - first_fail_t )); since_kill=$(( last_fail_t - kill_t )); fi
  echo "customer-impact window (first -> last failed request): ${rec}s  (target <= ${MAX_RECOVERY}s)"
  echo "kill command -> last failed request: ${since_kill}s (includes instance shutdown time)"
  if [ "$rec" -le "$MAX_RECOVERY" ] && [ "$healthy" -ge 2 ]; then echo "RESULT: PASS (recovered in ${rec}s; replacement healthy)"
  else echo "RESULT: FAIL (recovery ${rec}s, healthy=$healthy)"; fi
fi
} 2>&1 | tee "$LOG"
echo "Evidence saved: $LOG"
