#!/usr/bin/env bash
# Phase 8 preview (D3 Rollback, SOC 2 CC8.1): push a known-bad release, deploy it with the Ansible
# playbook to AWS + Azure, and prove the playbook detects the failed health check and rolls back
# on its own. Measures downtime per host. Your working tree and branch are never touched.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
BR=drill/bad-release
mkdir -p evidence/D3
out=evidence/D3/rollback-drill-$(date +%Y%m%d-%H%M%S).txt

# Build the bad commit with git plumbing (main + a crash at import time), push it to a drill branch.
tmpidx=$(mktemp); trap 'rm -f "$tmpidx"' EXIT
GIT_INDEX_FILE=$tmpidx git read-tree origin/main
blob=$({ git show origin/main:app/main.py; printf '\nraise SystemExit("rollback drill: known-bad release")\n'; } | git hash-object -w --stdin)
GIT_INDEX_FILE=$tmpidx git update-index --cacheinfo 100644,"$blob",app/main.py
tree=$(GIT_INDEX_FILE=$tmpidx git write-tree)
bad=$(git commit-tree "$tree" -p origin/main -m "DRILL: known-bad release for rollback test (never merge)")
git push -q -f origin "$bad:refs/heads/$BR"

REMOTE="set -e; cd /opt/callops && git fetch -q origin && git checkout -q -f -B main origin/main
before=\$(curl -s -m 2 localhost:8000/health); echo \"before: \$before\"
( while :; do if curl -s -m 1 -o /dev/null -w '%{http_code}' localhost:8000/health | grep -q 200; then echo \"\$(date +%s) up\"; else echo \"\$(date +%s) down\"; fi; sleep 1; done ) > /tmp/drill.log 2>&1 &
mon=\$!
t0=\$(date +%s)
ansible-playbook -i localhost, -c local ansible/deploy-app.yml -e ref=$BR 2>&1 | grep -E 'TASK \\[|FAILED - RETRYING: \\[localhost\\]: Health check \\(1 |fatal|msg|PLAY RECAP|localhost +:' || true
t1=\$(date +%s); sleep 5; kill \$mon
echo \"after:  \$(curl -s -m 2 localhost:8000/health)\"
echo \"playbook wall time: \$((t1-t0)) s\"
echo \"health down: \$(grep -c down /tmp/drill.log) s of \$(wc -l < /tmp/drill.log) s monitored\"
git checkout -q -f -B main origin/main"

IID=$(tfout aws instance_id)
{
echo "=== Rollback drill $(date -Is) ==="
echo "Bad release: $bad (branch $BR) = origin/main + SystemExit at import (container cannot start)"
echo "Expected: health check fails 12x5s, rescue re-runs the previous image, play fails with rollback message, app serves the previous version."
echo
echo "### AWS callops-app ($IID)"
CID=$(aws ssm send-command --instance-ids "$IID" --document-name AWS-RunShellScript \
  --parameters "$(python3 -c 'import json,sys; print(json.dumps({"commands":[sys.argv[1]],"executionTimeout":["1800"]}))' "$REMOTE")" \
  --query Command.CommandId --output text)
for i in $(seq 1 60); do
  S=$(aws ssm get-command-invocation --command-id "$CID" --instance-id "$IID" --query Status --output text 2>/dev/null || echo Pending)
  case $S in Success|Failed|TimedOut|Cancelled) break;; esac; sleep 10
done
aws ssm get-command-invocation --command-id "$CID" --instance-id "$IID" --query "[StandardOutputContent,StandardErrorContent]" --output text
echo
echo "### Azure callops-vm"
az vm run-command invoke -g callops-rg-eastus -n callops-vm --command-id RunShellScript --scripts "$REMOTE" --query "value[0].message" -o tsv
echo
echo "Note: single-host in-place deploy, so downtime ~= health-check window. Zero-downtime path is the HA stack (ALB/ASG, LB/VMSS rolling)."
} | tee "$out"
git push -q origin --delete "$BR" && echo "drill branch deleted"
echo "Saved: $out"
