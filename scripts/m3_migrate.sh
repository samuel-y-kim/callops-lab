#!/usr/bin/env bash
# Phase 8 (M3) cloud migration: the DC VM m1-app (Debian 13 on Proxmox, the M1 VM) is lifted to both clouds.
#   AWS:   VMDK -> S3 -> ec2 import-snapshot -> register-image (HVM, ENA) -> t3.micro -> app check on :8080
#   Azure: fixed VHD -> managed-disk upload -> VM from the specialized disk -> app check from pve01 (same VNet)
# App check = the same "callops-app-ok" page M1 used. Test machines are deleted afterwards.
#   bash scripts/m3_migrate.sh [aws|azure]   run both clouds or one (pve01 is started if needed)
#   bash scripts/m3_migrate.sh down          delete leftovers + the import bucket/role stack
set -uo pipefail
ONLY=${1:-all}
cd "$(dirname "$0")/.."
source scripts/tfenv.sh; source scripts/tfout.sh
RG=callops-rg-eastus; PVE=callops-pve01; LOC=eastus; DISK=m3-app-osdisk; AZVM=m3-app
S=$(mktemp -d); trap 'rm -rf "$S"' EXIT
tfm() { (cd terraform/migration && terraform "$@"); }
if [ "${1:-}" = down ]; then
  az vm delete -g $RG -n $AZVM --yes -o none 2>/dev/null
  az network nic delete -g $RG -n ${AZVM}VMNic -o none 2>/dev/null
  az disk delete -g $RG -n $DISK --yes -o none 2>/dev/null
  tfm destroy -var-file=../aws/terraform.tfvars -auto-approve -input=false | tail -1; exit
fi
mkdir -p evidence/M3; LOG=evidence/M3/m3-migrate-$(date +%Y%m%d-%H%M%S).txt
exec > >(tee "$LOG") 2>&1
echo "=== M3 cloud migration @ $(date) ==="
tfm init -input=false >/dev/null && tfm apply -var-file=../aws/terraform.tfvars -auto-approve -input=false >/dev/null || { echo "migration stack apply failed"; exit 1; }
BUCKET=$(tfout migration bucket); SG=$(tfout migration sg_id); SUBNET=$(tfout migration subnet_id)

# --- upload targets: S3 presigned PUT (stdlib SigV4, no boto3) and an Azure managed disk in upload state
S3URL=; SASURL=
if [ "$ONLY" != azure ]; then
  S3URL=$(eval "$(aws configure export-credentials --format env)"; python3 scripts/s3_presign_put.py "$BUCKET" m1-app.vmdk us-east-1 7200)
  [ -n "$S3URL" ] || { echo "could not presign the S3 upload"; exit 1; }
fi
if [ "$ONLY" != aws ]; then
  SIZE=$(( 3 * 1024 * 1024 * 1024 + 512 ))
  # a disk left by an interrupted run is reusable only while it still waits for its upload
  # (revoking the SAS finalizes the disk, after which it can never be written again)
  case "$(az disk show -g $RG -n $DISK --query diskState -o tsv 2>/dev/null)" in
    ReadyToUpload|"") ;;
    *) az disk revoke-access -g $RG -n $DISK -o none 2>/dev/null; az disk delete -g $RG -n $DISK --yes -o none ;;
  esac
  az disk show -g $RG -n $DISK -o none 2>/dev/null || az disk create -g $RG -n $DISK -l $LOC --upload-type Upload --upload-size-bytes $SIZE --sku Standard_LRS --os-type Linux --hyper-v-generation V1 -o none
  SASURL=$(az disk grant-access -g $RG -n $DISK --access-level Write --duration-in-seconds 7200 --query accessSAS -o tsv)
  [ -n "$SASURL" ] || { echo "could not get the disk upload SAS"; exit 1; }
fi

# --- export from Proxmox and upload both images (on pve01: disks never cross the laptop link)
[ "$(az vm get-instance-view -g $RG -n $PVE --query 'instanceView.statuses[1].code' -o tsv)" = PowerState/running ] || { az vm start -g $RG -n $PVE -o none; sleep 120; }
{ echo '#!/bin/bash'; printf 'export S3URL=%q SASURL=%q\n' "$S3URL" "$SASURL"; cat scripts/proxmox/m3_export.sh; } > $S/body.sh
az vm run-command invoke -g $RG -n $PVE --command-id RunShellScript --scripts @$S/body.sh --query 'value[0].message' -o tsv
[ -n "$SASURL" ] && az disk revoke-access -g $RG -n $DISK -o none   # finalizes the uploaded disk

T0=$(date +%s)
if [ "$ONLY" != azure ]; then
# --- AWS: import the disk as a snapshot, register an AMI, launch, app check
TASK=$(aws ec2 import-snapshot --no-cli-pager --description m1-app --disk-container "Format=VMDK,UserBucket={S3Bucket=$BUCKET,S3Key=m1-app.vmdk}" --query ImportTaskId --output text)
while :; do
  read -r st snap msg <<< "$(aws ec2 describe-import-snapshot-tasks --no-cli-pager --import-task-ids $TASK --query 'ImportSnapshotTasks[0].SnapshotTaskDetail.[Status,SnapshotId,StatusMessage]' --output text)"
  [ "$st" = completed ] && break; [ "$st" = deleted ] || [ "$st" = deleting ] && { echo "AWS import failed: $msg"; break; }
  sleep 30
done
echo "AWS: import-snapshot $TASK -> $snap in $(( $(date +%s)-T0 ))s"
AMI=$(aws ec2 register-image --no-cli-pager --name "callops-m1-app-$(date +%s)" --architecture x86_64 --virtualization-type hvm --ena-support \
  --root-device-name /dev/xvda --block-device-mappings "DeviceName=/dev/xvda,Ebs={SnapshotId=$snap,VolumeType=gp3,DeleteOnTermination=true}" --query ImageId --output text)
IID=$(aws ec2 run-instances --no-cli-pager --image-id $AMI --instance-type t3.micro --subnet-id $SUBNET --security-group-ids $SG \
  --associate-public-ip-address --metadata-options HttpTokens=required --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=callops-m3-app},{Key=Project,Value=callops-lab}]' \
  --query 'Instances[0].InstanceId' --output text)
aws ec2 wait instance-running --instance-ids $IID; PIP=$(aws ec2 describe-instances --no-cli-pager --instance-ids $IID --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
r=none; T1=$(date +%s); for i in $(seq 1 60); do r=$(curl -s -m 4 http://$PIP:8080/ || true); [ "$r" = callops-app-ok ] && break; sleep 10; done
echo "AWS: $AMI -> $IID ($PIP), app check = ${r:-none} ($(( $(date +%s)-T1 ))s after running)"
aws ec2 get-console-output --no-cli-pager --instance-id $IID --latest --query Output --output text 2>/dev/null | tr -d '\r' | grep -E 'Debian|cloud-init.*(finished|Datasource)' | tail -3
aws ec2 terminate-instances --no-cli-pager --instance-ids $IID >/dev/null; aws ec2 wait instance-terminated --instance-ids $IID
aws ec2 deregister-image --image-id $AMI; aws ec2 delete-snapshot --snapshot-id $snap; echo "AWS: test instance, AMI and snapshot deleted"
fi
[ "$ONLY" = aws ] && { echo "--- result ---"; echo "window $(( $(date +%s)-T0 ))s"; exit 0; }

# --- Azure: VM from the uploaded (specialized) disk; app check from callops-vm inside the VNet
T2=$(date +%s)
az network nic delete -g $RG -n ${AZVM}VMNic -o none 2>/dev/null   # left behind by a refused create
# sizes in order: the lab's Dv4 vCPU quota (10) is used by dchost + callops-vm, so use a family with free quota
# (A2_v2 / D2_v2 / B2s were refused for capacity in eastus on 2026-12-16; E2bds_v5 shares pve01's family)
for SZ in Standard_E2bds_v5 Standard_D2s_v4 Standard_D2s_v3 Standard_A2_v2; do
  az vm create -g $RG -n $AZVM --attach-os-disk $DISK --os-type linux --size $SZ --vnet-name callops-vnet --subnet callops-app-subnet \
    --public-ip-address "" --nsg "" --nic-delete-option Delete -o none 2>$S/vmerr && { echo "Azure: VM $AZVM ($SZ) created from $DISK in $(( $(date +%s)-T2 ))s"; break; }
  echo "Azure: $SZ refused: $(grep -iE 'message|code' $S/vmerr | tail -1 | cut -c1-200)"
  az network nic delete -g $RG -n ${AZVM}VMNic -o none 2>/dev/null
done
AIP=$(az vm list-ip-addresses -g $RG -n $AZVM --query '[0].virtualMachine.network.privateIpAddresses[0]' -o tsv)
r=$(az vm run-command invoke -g $RG -n $PVE --command-id RunShellScript --scripts "for i in \$(seq 1 60); do r=\$(curl -s -m 4 http://$AIP:8080/) && [ \"\$r\" = callops-app-ok ] && break; sleep 5; done; echo \"\$r\"" --query 'value[0].message' -o tsv | grep -o 'callops-app-ok' | head -1)
echo "Azure: $AZVM ($AIP) app check from pve01 (same VNet) =${r:-none} ($(( $(date +%s)-T2 ))s after create)"
az vm delete -g $RG -n $AZVM --yes -o none; az disk delete -g $RG -n $DISK --yes -o none; echo "Azure: test VM and disk deleted"
echo "--- result ---"
echo "window $(( $(date +%s)-T0 ))s. Tear down the import bucket/role: bash scripts/m3_migrate.sh down"
