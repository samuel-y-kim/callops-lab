#!/usr/bin/env bash
# Z4 Linux half: Lynis hardening index, "before" = a fresh stock Amazon Linux 2023 instance (same AMI,
# same subnet/SG/role, never hardened, terminated after), "after" = the CIS-hardened callops-app and callops-vm.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
mkdir -p evidence/Z4
out=evidence/Z4/linux-lynis-$(date +%Y%m%d-%H%M%S).txt
LYNIS='set -e; cd /tmp; [ -d lynis ] || { curl -sL https://github.com/CISOfy/lynis/archive/refs/heads/master.tar.gz | tar xz && mv lynis-master lynis; }
cd lynis && ./lynis audit system --quick --no-colors --no-log >/tmp/lynis.out 2>&1 || true
grep -E "Hardening index|Tests performed" /tmp/lynis.out | sed "s/^ *//"; grep -c "^  [*] " /tmp/lynis.out | sed "s/^/Suggestions: /"'
ssm() {  # $1 instance-id, $2 script -> stdout
  local cid; cid=$(aws ssm send-command --instance-ids "$1" --document-name AWS-RunShellScript \
    --parameters "$(python3 -c 'import json,sys; print(json.dumps({"commands":[sys.argv[1]]}))' "$2")" --query Command.CommandId --output text)
  for i in $(seq 1 60); do s=$(aws ssm get-command-invocation --command-id "$cid" --instance-id "$1" --query Status --output text 2>/dev/null || echo Pending)
    case $s in Success|Failed|TimedOut|Cancelled) break;; esac; sleep 5; done
  aws ssm get-command-invocation --command-id "$cid" --instance-id "$1" --query StandardOutputContent --output text
}
APP=$(tfout aws instance_id)
read -r AMI SUBNET SG PROFILE < <(aws ec2 describe-instances --instance-ids "$APP" --query "Reservations[0].Instances[0].[ImageId,SubnetId,SecurityGroups[0].GroupId,IamInstanceProfile.Arn]" --output text)
{
echo "=== Lynis hardening index $(date -Is) ==="
echo "--- BEFORE: stock Amazon Linux 2023 ($AMI), never hardened ---"
REF=$(aws ec2 run-instances --image-id "$AMI" --instance-type t3.micro --subnet-id "$SUBNET" --security-group-ids "$SG" \
  --iam-instance-profile Arn="$PROFILE" --metadata-options HttpTokens=required \
  --block-device-mappings 'DeviceName=/dev/xvda,Ebs={Encrypted=true,VolumeSize=8}' \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=callops-lynis-reference},{Key=Project,Value=callops-lab}]' \
  --query 'Instances[0].InstanceId' --output text)
echo "reference instance $REF"
for i in $(seq 1 40); do [ "$(aws ssm describe-instance-information --filters Key=InstanceIds,Values=$REF --query 'length(InstanceInformationList)' --output text)" = 1 ] && break; sleep 10; done
ssm "$REF" "$LYNIS"
aws ec2 terminate-instances --instance-ids "$REF" --query 'TerminatingInstances[0].CurrentState.Name' --output text | sed "s/^/reference instance: /"
echo "--- AFTER: callops-app ($APP), Amazon Linux 2023 + Ansible CIS baseline ---"
ssm "$APP" "$LYNIS"
echo "--- AFTER: callops-vm, Ubuntu 22.04 + Ansible CIS baseline ---"
az vm run-command invoke -g callops-rg-eastus -n callops-vm --command-id RunShellScript --scripts "$LYNIS" --query "value[0].message" -o tsv | grep -vE '^\[(stdout|stderr)\]|^Enable succeeded'
} | tee "$out"
echo "Saved: $out"
