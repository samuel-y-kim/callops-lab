#!/usr/bin/env bash
# Phase 4 (A2): roll the app out to both clouds with the Ansible deploy playbook, then run it again
# to prove idempotence (no rebuild/restart when nothing changed). Usage: deploy_app.sh [git-ref]
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
REF=${1:-main}
mkdir -p evidence/A2
out=evidence/A2/ansible-deploy-$(date +%Y%m%d-%H%M%S).txt
REMOTE="set -e; cd /opt/callops && git fetch -q origin && git checkout -q -f -B main origin/main
for run in 1 2; do echo \"--- run \$run ---\"; ansible-playbook -i localhost, -c local ansible/deploy-app.yml -e ref=$REF 2>&1 | grep -E 'msg|PLAY RECAP|localhost +:|FAILED|fatal' ; done
curl -s -m 5 localhost:8000/health; echo"
IID=$(tfout aws instance_id)
{
echo "### AWS callops-app ($IID)"
CID=$(aws ssm send-command --instance-ids "$IID" --document-name AWS-RunShellScript \
  --parameters "$(python3 -c 'import json,sys; print(json.dumps({"commands":[sys.argv[1]],"executionTimeout":["1800"]}))' "$REMOTE")" \
  --query Command.CommandId --output text)
for i in $(seq 1 60); do
  S=$(aws ssm get-command-invocation --command-id "$CID" --instance-id "$IID" --query Status --output text 2>/dev/null || echo Pending)
  case $S in Success|Failed|TimedOut|Cancelled) break;; esac; sleep 10
done
echo "status: $S"
aws ssm get-command-invocation --command-id "$CID" --instance-id "$IID" --query "[StandardOutputContent,StandardErrorContent]" --output text
echo
echo "### Azure callops-vm"
az vm run-command invoke -g callops-rg-eastus -n callops-vm --command-id RunShellScript --scripts "$REMOTE" --query "value[0].message" -o tsv
} | tee "$out"
echo "Saved: $out"
