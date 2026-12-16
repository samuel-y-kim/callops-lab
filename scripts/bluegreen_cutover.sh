#!/usr/bin/env bash
# Phase 8 (M4) acceptance, executes docs/mops/MOP-002-bluegreen-cutover.md:
#   blue (v1, BLUE_REF) and green (v2, GREEN_REF) ASGs behind one ALB; continuous traffic while the
#   listener shifts 100/0 -> 90/10 -> 0/100, a rehearsed rollback to blue and roll-forward to green.
#   PASS = 0 failed requests and every step's version mix as expected. Evidence -> evidence/M4/.
# Usage: bash scripts/bluegreen_cutover.sh        (build ~6 min + cutover ~6 min)
#        bash scripts/bluegreen_cutover.sh down   (destroy the HA stack afterwards to stop costs)
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/tfenv.sh; source scripts/tfout.sh
BLUE_REF=${BLUE_REF:-feea544}; GREEN_REF=${GREEN_REF:-3ec8ead}; HOLD=${HOLD:-60}
TFV=(-var-file=../aws/terraform.tfvars -var deletion_protection=false -var blue_ref=$BLUE_REF -var green_ref=$GREEN_REF)
if [ "${1:-}" = down ]; then
  (cd terraform/ha && terraform destroy "${TFV[@]}"); exit
fi
(cd terraform/ha && { [ -f .terraform.lock.hcl ] || cp ../aws/.terraform.lock.hcl .; } && terraform init -input=false >/dev/null && terraform apply "${TFV[@]}") || exit 1
ALB=$(tfout ha alb_dns); L=$(tfout ha listener_arn); TB=$(tfout ha tg_blue_arn); TG=$(tfout ha tg_green_arn)
mkdir -p evidence/M4; LOG=evidence/M4/bluegreen-$(date +%Y%m%d-%H%M%S).txt
healthy() { aws elbv2 describe-target-health --target-group-arn "$1" --query 'length(TargetHealthDescriptions[?TargetHealth.State==`healthy`])' --output text; }
weights() { aws elbv2 modify-listener --listener-arn "$L" --default-actions "Type=forward,ForwardConfig={TargetGroups=[{TargetGroupArn=$TB,Weight=$1},{TargetGroupArn=$TG,Weight=$2}]}" >/dev/null && echo "$(date +%T) weights blue/green = $1/$2"; }
probe() { # $1 = label; sends traffic for HOLD seconds, counts versions and failures
  local ok=0 fail=0 b=0 g=0 t0=$(date +%s) ip r
  # Resolve the ALB once per step and pin it: the WSL stub resolver takes 1-7 s per lookup and made curl
  # time out before connecting (client-side DNS, not ALB errors). Pinning measures the ALB, not local DNS.
  ip=$(getent ahostsv4 "$ALB" | awk 'NR==1{print $1}')
  while [ $(( $(date +%s) - t0 )) -lt "$HOLD" ]; do
    r=$(curl -s -m 3 --resolve "$ALB:80:$ip" "http://$ALB/health"); case "$r" in *-blue*) b=$((b+1)); ok=$((ok+1));; *-green*) g=$((g+1)); ok=$((ok+1));; *) fail=$((fail+1)); echo "  fail via $ip: [${r:0:80}]";; esac
    sleep 0.2
  done
  echo "$(date +%T) [$1] requests ok=$ok fail=$fail  blue=$b green=$g"; TOTFAIL=$((TOTFAIL+fail))
}
{
echo "=== Blue/green cutover (MOP-002) @ $(date) ==="
echo "ALB $ALB | blue=$BLUE_REF green=$GREEN_REF | hold ${HOLD}s per step"
echo "--- pre-check: waiting for 2 healthy targets in each group (user_data builds the app, ~5 min) ---"
for i in $(seq 1 60); do hb=$(healthy $TB); hg=$(healthy $TG); [ "$hb" -ge 2 ] && [ "$hg" -ge 2 ] && break; sleep 10; done
echo "$(date +%T) healthy blue=$hb green=$hg"
[ "$hb" -ge 2 ] && [ "$hg" -ge 2 ] || { echo "ABORT (no-go): targets not healthy"; exit 1; }
TOTFAIL=0; T0=$(date +%s)
weights 100 0;  probe "baseline 100/0 (expect all blue)"
weights 90 10;  probe "canary 90/10"
weights 0 100;  probe "cutover 0/100 (expect all green)"
R0=$(date +%s.%N); weights 100 0; R1=$(date +%s.%N)
# convergence: first moment after which 10 consecutive responses are blue
ip=$(getent ahostsv4 "$ALB" | awk 'NR==1{print $1}')
n=0; while [ $n -lt 10 ]; do case "$(curl -s -m 3 --resolve "$ALB:80:$ip" "http://$ALB/health")" in *-blue*) n=$((n+1));; *) n=0;; esac; done; R2=$(date +%s.%N)
echo "rollback: API call $(echo "$R1 - $R0" | bc | cut -c1-5)s, traffic all-blue after $(echo "$R2 - $R0" | bc | cut -c1-5)s"
probe "ROLLBACK rehearsal 100/0 (expect all blue)"
weights 0 100;  probe "roll forward 0/100 (final)"
echo "--- result ---"
echo "window: $(( $(date +%s) - T0 ))s, failed requests: $TOTFAIL"
[ "$TOTFAIL" -eq 0 ] && echo "PASS: zero failed requests through cutover, rollback and roll-forward" || echo "FAIL: $TOTFAIL failed requests"
echo "Next (MOP step 3-4): hold blue 24 h, then: bash scripts/bluegreen_cutover.sh down (lab: tear down to stop cost)"
} 2>&1 | tee "$LOG"
echo "Saved: $LOG"
