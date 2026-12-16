#!/usr/bin/env bash
# Phase 3d step 1: take an on-demand backup of the protected machine in each cloud and
# record when each recovery point became available (this timestamp is the RPO anchor
# for the restore drill). Evidence: evidence/H2/backup-ondemand-<timestamp>.txt
# Usage: bash scripts/backup_ondemand.sh [aws|azure|both]   (default: both)
set -uo pipefail
WHICH="${1:-both}"
OUT="evidence/H2"; mkdir -p "$OUT"
LOG="$OUT/backup-ondemand-$(date +%Y%m%d-%H%M%S).txt"
cd terraform/backup || { echo "run from the repo root"; exit 1; }
AWS_VAULT=$(terraform output -raw aws_vault)
AWS_ROLE=$(terraform output -raw aws_backup_role_arn)
AWS_INST=$(terraform output -raw aws_protected_instance)
AZ_VAULT=$(terraform output -raw azure_vault)
AZ_VM=$(terraform output -raw azure_protected_vm)
cd - >/dev/null
RG="callops-rg-eastus"
REGION="us-east-1"

{
echo "=== On-demand backup @ $(date) ==="

if [ "$WHICH" = aws ] || [ "$WHICH" = both ]; then
  ARN="arn:aws:ec2:${REGION}:$(aws sts get-caller-identity --query Account --output text):instance/${AWS_INST}"
  echo "--- AWS: start backup of $AWS_INST into $AWS_VAULT"
  JOB=$(aws backup start-backup-job --region "$REGION" --backup-vault-name "$AWS_VAULT" \
        --resource-arn "$ARN" --iam-role-arn "$AWS_ROLE" \
        --lifecycle DeleteAfterDays=7 --query BackupJobId --output text)
  echo "AWS job: $JOB  started $(date +%T)"
  while :; do
    STATE=$(aws backup describe-backup-job --region "$REGION" --backup-job-id "$JOB" --query State --output text)
    echo "$(date +%T) AWS state: $STATE"
    case "$STATE" in COMPLETED|FAILED|ABORTED|EXPIRED) break;; esac
    sleep 30
  done
  aws backup describe-backup-job --region "$REGION" --backup-job-id "$JOB" \
    --query "{state:State,recoveryPoint:RecoveryPointArn,created:CreationDate,completed:CompletionDate,bytes:BackupSizeInBytes}" --output table
fi

if [ "$WHICH" = azure ] || [ "$WHICH" = both ]; then
  echo "--- Azure: start backup of $AZ_VM in $AZ_VAULT"
  RETAIN=$(date -u -d "+7 days" +%d-%m-%Y)
  az backup protection backup-now -g "$RG" -v "$AZ_VAULT" -c "$AZ_VM" -i "$AZ_VM" \
     --backup-management-type AzureIaasVM --retain-until "$RETAIN" --query name -o tsv \
     && echo "Azure job started $(date +%T)"
  while :; do
    STATE=$(az backup job list -g "$RG" -v "$AZ_VAULT" --operation Backup \
            --query "sort_by([?properties.entityFriendlyName=='$AZ_VM'], &properties.startTime)[-1].properties.status" -o tsv)
    echo "$(date +%T) Azure state: $STATE"
    case "$STATE" in Completed|CompletedWithWarnings|Failed|Cancelled) break;; esac
    sleep 30
  done
  az backup recoverypoint list -g "$RG" -v "$AZ_VAULT" -c "$AZ_VM" -i "$AZ_VM" \
     --backup-management-type AzureIaasVM --query "[].{name:name,time:properties.recoveryPointTime,type:properties.recoveryPointType}" -o table
fi

echo "=== done @ $(date) ==="
} 2>&1 | tee "$LOG"
echo "Evidence saved: $LOG"
