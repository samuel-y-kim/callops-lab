#!/usr/bin/env bash
# Phase 4 (A2, S2, Z4): apply the Ansible CIS baseline on both Linux servers, then re-run in
# --check mode to prove idempotence (changed=0). No SSH: AWS via SSM, Azure via run-command.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
mkdir -p evidence/A2
out=evidence/A2/ansible-cis-$(date +%Y%m%d-%H%M%S).txt
REMOTE='set -e
command -v ansible-playbook >/dev/null || { (dnf install -y ansible-core || (apt-get update -qq && (apt-get install -y -qq ansible-core || apt-get install -y -qq ansible))) >/dev/null 2>&1; }
cd /opt/callops && git fetch -q origin && git checkout -q -f -B main origin/main
echo "--- APPLY ---"; ansible-playbook -i localhost, -c local ansible/cis-baseline.yml 2>&1 | tail -8
echo "--- IDEMPOTENCE (2nd run, expect changed=0) ---"; ansible-playbook -i localhost, -c local ansible/cis-baseline.yml 2>&1 | grep -A2 "PLAY RECAP"
echo "--- VERIFY ---"; sshd -T 2>/dev/null | grep -Ei "^(permitrootlogin|passwordauthentication|maxauthtries|x11forwarding) "
sysctl net.ipv4.conf.all.send_redirects net.ipv4.tcp_syncookies kernel.randomize_va_space
systemctl is-active auditd; auditctl -l | wc -l | sed "s/^/audit rules: /"
curl -s -m 5 localhost:8000/health; echo'

IID=$(tfout aws instance_id)
{
echo "### AWS callops-app ($IID, Amazon Linux 2023) via SSM"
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
echo "### Azure callops-vm (Ubuntu 22.04) via run-command"
az vm run-command invoke -g callops-rg-eastus -n callops-vm --command-id RunShellScript --scripts "$REMOTE" --query "value[0].message" -o tsv
} | tee "$out"
echo "Saved: $out"
