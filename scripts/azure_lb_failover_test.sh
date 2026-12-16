#!/usr/bin/env bash
# Phase 3b acceptance test (N6 Azure side): steady traffic to the Azure Load Balancer,
# power off one scale-set instance abruptly mid-test (sudden failure), then power it back on.
# PASS = customer-impact window (first -> last failed request) <= MAX_RECOVERY seconds.
# Usage: bash scripts/azure_lb_failover_test.sh <lb_ip> <resource_group> <vmss_name> [duration_seconds]
set -uo pipefail
LB="$1"; RG="$2"; VMSS="$3"; DURATION="${4:-180}"; MAX_RECOVERY=15
OUT="evidence/N6"; mkdir -p "$OUT"
LOG="$OUT/azure-lb-crash-$(date +%Y%m%d-%H%M%S).txt"   # seconds: two runs never share a file

# Guard 1: only one test at a time (a second run would "crash" an already-stopped VM).
LOCK="/tmp/azure_lb_failover_test.lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "ABORT: another failover test is already running (lock: $LOCK). Wait for it to finish."; exit 2
fi
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

instances() {
  az vmss list-instances -g "$RG" -n "$VMSS" --expand instanceView \
    --query "[].{id:instanceId, zone:zones[0], power:instanceView.statuses[1].displayStatus}" -o tsv
}

# Guard 2: every instance must be running before the test, or the result is meaningless.
not_running=$(instances | awk -F'\t' '$3 != "VM running"' | wc -l)
if [ "$not_running" -ne 0 ]; then
  echo "ABORT: not all instances are running:"; instances
  echo "Start them first: az vmss start -g $RG -n $VMSS   (then wait ~3 min for the app)"; exit 3
fi

{
echo "=== Azure LB failover test (crash) @ $(date) ==="
echo "LB: $LB   RG: $RG   VMSS: $VMSS   duration: ${DURATION}s"
echo "--- instances before ---"; instances

ok=0; fail=0; start=$(date +%s); victim=""; kill_t=0; first_fail_t=0; last_fail_t=0
while [ $(( $(date +%s) - start )) -lt "$DURATION" ]; do
  code=$(curl -s -o /dev/null -m 3 -w '%{http_code}' "http://$LB/health")
  now=$(date +%s)
  if [ "$code" = "200" ]; then ok=$((ok+1)); else
    fail=$((fail+1)); [ "$first_fail_t" -eq 0 ] && first_fail_t=$now; last_fail_t=$now; echo "$(date +%T) FAIL http=$code"; fi
  if [ -z "$victim" ] && [ $(( now - start )) -ge 20 ]; then
    victim=$(az vmss list-instances -g "$RG" -n "$VMSS" --query "[0].instanceId" -o tsv)
    kill_t=$(date +%s)
    echo "$(date +%T) CRASH: power off instance $victim (skip shutdown)"
    az vmss stop -g "$RG" -n "$VMSS" --instance-ids "$victim" --skip-shutdown --no-wait
  fi
  sleep 0.5
done

echo "--- instances after ---"; instances
echo "--- restoring instance $victim ---"
az vmss start -g "$RG" -n "$VMSS" --instance-ids "$victim" --no-wait
echo "--- result ---"
total=$((ok+fail))
echo "requests total=$total ok=$ok failed=$fail stopped_instance=$victim"
[ "$total" -gt 0 ] && awk -v o="$ok" -v t="$total" 'BEGIN{printf "availability during test: %.2f%%\n", 100*o/t}'
rec=0; since_kill=0
if [ "$first_fail_t" -gt 0 ]; then rec=$(( last_fail_t - first_fail_t )); since_kill=$(( last_fail_t - kill_t )); fi
echo "customer-impact window (first -> last failed request): ${rec}s  (target <= ${MAX_RECOVERY}s)"
echo "power-off command -> last failed request: ${since_kill}s"
if [ "$rec" -le "$MAX_RECOVERY" ] && [ "$ok" -gt 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; fi
} 2>&1 | tee "$LOG"
echo "Evidence saved: $LOG"
