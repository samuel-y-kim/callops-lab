#!/usr/bin/env bash
# Phase 3d (H3, AWS side): restore drill.
# Restores the newest AWS Backup recovery point of the app instance as a NEW instance
# (same subnet, security group and IAM profile as the original), then measures:
#   RTO = restore started -> restored app answers /health
#   Recovery-point age = restore started - recovery point creation time (RPO target: <= 24 h)
# The original instance is never touched. The restored instance is terminated at the end
# unless KEEP=1 is set. Evidence: evidence/H3/aws-restore-<timestamp>.txt
# Usage: bash scripts/restore_drill_aws.sh
set -uo pipefail
REGION="us-east-1"; RTO_TARGET=900; RPO_TARGET=86400
OUT="evidence/H3"; mkdir -p "$OUT"
LOG="$OUT/aws-restore-$(date +%Y%m%d-%H%M%S).txt"
cd terraform/backup || { echo "run from the repo root"; exit 1; }
VAULT=$(terraform output -raw aws_vault); SRC=$(terraform output -raw aws_protected_instance)
cd - >/dev/null
A="--region $REGION"

{
echo "=== AWS restore drill @ $(date) ==="
# newest completed recovery point for the source instance
read -r RP_ARN RP_CREATED < <(aws backup list-recovery-points-by-backup-vault $A --backup-vault-name "$VAULT" \
  --query "reverse(sort_by(RecoveryPoints[?Status=='COMPLETED' && ends_with(ResourceArn,'$SRC')], &CreationDate))[0].[RecoveryPointArn,CreationDate]" --output text)
[ -z "$RP_ARN" ] || [ "$RP_ARN" = "None" ] && { echo "ABORT: no completed recovery point for $SRC"; exit 3; }
AMI="${RP_ARN##*/}"
echo "Recovery point: $RP_ARN (created $RP_CREATED)"

# copy placement from the original instance (read-only)
read -r SUBNET SG PROFILE TYPE < <(aws ec2 describe-instances $A --instance-ids "$SRC" \
  --query "Reservations[0].Instances[0].[SubnetId,SecurityGroups[0].GroupId,IamInstanceProfile.Arn,InstanceType]" --output text)
echo "Placement: subnet=$SUBNET sg=$SG type=$TYPE"

T0=$(date +%s); echo "$(date +%T) RESTORE START (launch from recovery point $AMI)"
NEW=$(aws ec2 run-instances $A --image-id "$AMI" --instance-type "$TYPE" --subnet-id "$SUBNET" \
  --security-group-ids "$SG" --iam-instance-profile Arn="$PROFILE" \
  --metadata-options HttpTokens=required \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=callops-restore-drill},{Key=Project,Value=callops-lab},{Key=Phase,Value=3d-dr}]' \
  --query "Instances[0].InstanceId" --output text) || { echo "ABORT: launch failed"; exit 4; }
echo "Restored instance: $NEW"
aws ec2 wait instance-running $A --instance-ids "$NEW"
IP=$(aws ec2 describe-instances $A --instance-ids "$NEW" --query "Reservations[0].Instances[0].PublicIpAddress" --output text)
echo "$(date +%T) running, public IP $IP; waiting for the app"

OK=0
while [ $(( $(date +%s) - T0 )) -lt 1800 ]; do
  BODY=$(curl -s -m 3 "http://$IP:8000/health" || true)
  if echo "$BODY" | grep -q '"status":"ok"'; then OK=1; break; fi
  sleep 5
done
T1=$(date +%s)

RTO=$((T1 - T0))
RP_EPOCH=$(date -d "$RP_CREATED" +%s)
AGE=$((T0 - RP_EPOCH))
echo "--- result ---"
[ "$OK" -eq 1 ] && echo "restored app /health: $BODY" || echo "restored app never answered /health within 30 min"
echo "RTO (restore start -> app healthy): ${RTO}s ($((RTO/60)) min $((RTO%60)) s)  target <= $((RTO_TARGET/60)) min"
echo "recovery point age at restore: $((AGE/3600)) h $(((AGE%3600)/60)) min  (RPO target <= 24 h; daily schedule bounds worst case at 24 h)"
if [ "$OK" -eq 1 ] && [ "$RTO" -le "$RTO_TARGET" ] && [ "$AGE" -le "$RPO_TARGET" ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; fi

if [ "${KEEP:-0}" != 1 ]; then
  aws ec2 terminate-instances $A --instance-ids "$NEW" --query "TerminatingInstances[0].CurrentState.Name" --output text
  echo "Restored instance $NEW terminated (set KEEP=1 to keep it)"
fi
} 2>&1 | tee "$LOG"
echo "Evidence saved: $LOG"
