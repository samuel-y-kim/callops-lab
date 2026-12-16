#!/usr/bin/env bash
# Phase 4 (K1 OS scans): count pending OS security updates on both Linux servers, apply them,
# count again. AL2023: dnf updateinfo (ALAS advisories). Ubuntu: apt -security pocket. No SSH.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
mkdir -p evidence/K
out=evidence/K/os-patch-scan-$(date +%Y%m%d-%H%M%S).txt
REMOTE='set -e
. /etc/os-release; echo "OS: $PRETTY_NAME, kernel $(uname -r)"
if command -v dnf >/dev/null; then
  cnt() { dnf -q updateinfo list --security "$@" 2>/dev/null | grep -c . || true; }
  echo "BEFORE: $(cnt) security advisories pending ($(cnt --sec-severity=Critical --sec-severity=Important) critical/important)"
  dnf -y -q upgrade --security >/dev/null 2>&1
  echo "AFTER:  $(cnt) pending"
  needs-restarting -r >/dev/null 2>&1 && echo "reboot needed: no" || echo "reboot needed: yes (kernel/core libs)"
else
  apt-get update -qq
  cnt() { apt-get -s upgrade 2>/dev/null | grep -c "^Inst.*-security" || true; }
  echo "BEFORE: $(cnt) packages with pending security updates"
  DEBIAN_FRONTEND=noninteractive apt-get -y -qq -o Dpkg::Options::=--force-confold upgrade >/dev/null 2>&1
  echo "AFTER:  $(cnt) pending"
  [ -f /var/run/reboot-required ] && echo "reboot needed: yes (kernel/core libs)" || echo "reboot needed: no"
fi
sleep 5; echo "app: $(curl -s -m 5 localhost:8000/health)"'
IID=$(tfout aws instance_id)
{
echo "=== OS patch scan $(date -Is) ==="
echo "### AWS callops-app ($IID)"
CID=$(aws ssm send-command --instance-ids "$IID" --document-name AWS-RunShellScript \
  --parameters "$(python3 -c 'import json,sys; print(json.dumps({"commands":[sys.argv[1]],"executionTimeout":["1800"]}))' "$REMOTE")" \
  --query Command.CommandId --output text)
for i in $(seq 1 90); do
  S=$(aws ssm get-command-invocation --command-id "$CID" --instance-id "$IID" --query Status --output text 2>/dev/null || echo Pending)
  case $S in Success|Failed|TimedOut|Cancelled) break;; esac; sleep 10
done
aws ssm get-command-invocation --command-id "$CID" --instance-id "$IID" --query "[StandardOutputContent,StandardErrorContent]" --output text
echo
echo "### Azure callops-vm"
az vm run-command invoke -g callops-rg-eastus -n callops-vm --command-id RunShellScript --scripts "$REMOTE" --query "value[0].message" -o tsv
} | tee "$out"
echo "Saved: $out"
