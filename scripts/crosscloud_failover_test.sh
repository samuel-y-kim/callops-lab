#!/usr/bin/env bash
# Phase 3d (H3): cross-cloud failover drill, AWS -> Azure, through Azure Traffic Manager.
# 1. Confirms both endpoints are Online and DNS points at AWS.
# 2. Sends steady requests to http://<tm-fqdn>:8000/health, logging which cloud answered.
# 3. Simulates an AWS outage: stops the app container on the AWS instance (via SSM).
# 4. Measures failover RTO = AWS outage -> first healthy answer from Azure.
# 5. Fails back: starts the AWS container again and measures the return to AWS.
# PASS = failover RTO <= 15 min (BC plan target) and Azure serves without errors after switching.
# Usage: bash scripts/crosscloud_failover_test.sh
set -uo pipefail
TARGET=900
OUT="evidence/H3"; mkdir -p "$OUT"
LOG="$OUT/crosscloud-failover-$(date +%Y%m%d-%H%M%S).txt"
# Read outputs straight from the state file (fast; no terraform process needed).
STATE="terraform/failover/terraform.tfstate"
[ -f "$STATE" ] || { echo "run from the repo root after applying terraform/failover"; exit 1; }
out() { python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["outputs"].get(sys.argv[2],{}).get("value",""))' "$STATE" "$1"; }
FQDN=$(out fqdn); AWS_IP=$(out aws_ip); AZ_IP=$(out azure_ip); IID=$(out aws_instance_id); RG=$(out resource_group)
ALERT_ID=$(out alert_rule_id)
[ -n "$FQDN" ] && [ -n "$IID" ] || { echo "ABORT: outputs missing from $STATE"; exit 1; }

resolve() { getent ahosts "$FQDN" | awk 'NR==1{print $1}'; }
cloud()   { case "$1" in "$AWS_IP") echo AWS;; "$AZ_IP") echo AZURE;; "") echo none;; *) echo "other($1)";; esac; }
status()  { az network traffic-manager endpoint list -g "$RG" --profile-name callops-tm \
              --query "[].[name,endpointMonitorStatus]" -o tsv | tr '\t\n' ': '; }
ssm()     { aws ssm send-command --region us-east-1 --instance-ids "$IID" --document-name AWS-RunShellScript \
              --parameters "commands=[\"$1\"]" --query Command.CommandId --output text >/dev/null; }
probe()   { local ip; ip=$(resolve); local code; code=$(curl -s -o /dev/null -w '%{http_code}' -m 3 "http://$FQDN:8000/health"); echo "$(cloud "$ip") $code"; }

FAILBACK_DONE=0
restore_aws() { [ "$FAILBACK_DONE" = 1 ] || { ssm "docker start callops"; FAILBACK_DONE=1; }; }
trap restore_aws EXIT

{
echo "=== Cross-cloud failover drill (AWS -> Azure) @ $(date) ==="
echo "URL: http://$FQDN:8000/health   AWS: $AWS_IP ($IID)   Azure: $AZ_IP"

echo "--- waiting for both endpoints Online (max 5 min)"
for i in $(seq 1 30); do S=$(status); echo "$(date +%T) $S"; [[ "$S" == *"aws-primary:Online"*"azure-secondary:Online"* || "$S" == *"azure-secondary:Online"*"aws-primary:Online"* ]] && break; sleep 10; done
[[ "$(status)" == *"aws-primary:Online"* && "$(status)" == *"azure-secondary:Online"* ]] || { echo "ABORT: endpoints not both Online"; FAILBACK_DONE=1; exit 2; }
read -r C CODE < <(probe); echo "$(date +%T) before: served by $C, http $CODE"
[ "$C" = AWS ] && [ "$CODE" = 200 ] || { echo "ABORT: expected AWS to serve before the drill"; FAILBACK_DONE=1; exit 3; }

echo "--- steady traffic 20 s"
for i in $(seq 1 10); do read -r C CODE < <(probe); echo "$(date +%T) $C $CODE"; sleep 2; done

T0=$(date +%s); echo "$(date +%T) OUTAGE: stopping the app on AWS ($IID)"; ssm "docker stop callops"
FAILS=0; FIRST_AZ=0
while [ $(( $(date +%s) - T0 )) -lt 1200 ]; do
  read -r C CODE < <(probe); echo "$(date +%T) $C $CODE"
  [ "$CODE" = 200 ] || FAILS=$((FAILS+1))
  if [ "$C" = AZURE ] && [ "$CODE" = 200 ]; then FIRST_AZ=$(date +%s); break; fi
  sleep 2
done
[ "$FIRST_AZ" -gt 0 ] || { echo "RESULT: FAIL (never switched to Azure in 20 min)"; exit 4; }
RTO=$((FIRST_AZ - T0))
echo "--- on Azure: keep serving while waiting for the H5 alert to fire (max 10 min)"
AZ_ERR=0; ALERT_T=0
SUB=$(az account show --query id -o tsv)
while [ $(( $(date +%s) - FIRST_AZ )) -lt 600 ]; do
  read -r C CODE < <(probe); [ "$CODE" = 200 ] || AZ_ERR=$((AZ_ERR+1))
  if [ -n "$ALERT_ID" ]; then
    FIRED=$(az rest --method get --url "https://management.azure.com/subscriptions/$SUB/providers/Microsoft.AlertsManagement/alerts?api-version=2019-05-05-preview&alertRule=$ALERT_ID&timeRange=1h" \
            --query "length(value[?properties.essentials.monitorCondition=='Fired'])" -o tsv 2>/dev/null)
    echo "$(date +%T) $C $CODE  alert fired: ${FIRED:-?}"
    if [ "${FIRED:-0}" -ge 1 ] 2>/dev/null; then ALERT_T=$(date +%s); break; fi
  else
    echo "$(date +%T) $C $CODE"; [ $(( $(date +%s) - FIRST_AZ )) -ge 30 ] && break
  fi
  sleep 10
done

echo "--- failback: starting the app on AWS"
TB=$(date +%s); ssm "docker start callops"; FAILBACK_DONE=1; BACK=0
while [ $(( $(date +%s) - TB )) -lt 600 ]; do
  read -r C CODE < <(probe); echo "$(date +%T) $C $CODE"
  if [ "$C" = AWS ] && [ "$CODE" = 200 ]; then BACK=$(( $(date +%s) - TB )); break; fi
  sleep 5
done

echo "--- result ---"
echo "failed requests during switch: $FAILS"
echo "failover RTO (AWS outage -> first healthy answer from Azure): ${RTO}s ($((RTO/60)) min $((RTO%60)) s)  target <= $((TARGET/60)) min"
echo "errors while on Azure: $AZ_ERR"
[ "$ALERT_T" -gt 0 ] && echo "H5 alert 'callops-primary-endpoint-down' fired $((ALERT_T - T0))s after the outage" || echo "H5 alert: did not fire within 10 min"
[ "$BACK" -gt 0 ] && echo "failback to AWS after app restart: ${BACK}s" || echo "failback: not back on AWS within 10 min (check endpoint status)"
if [ "$RTO" -le "$TARGET" ] && [ "$AZ_ERR" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; fi
} 2>&1 | tee "$LOG"
echo "Evidence saved: $LOG"
