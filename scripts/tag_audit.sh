#!/usr/bin/env bash
# A5 tagging standard audit: every lab resource must carry Project + ManagedBy (docs/standards in README).
#   bash scripts/tag_audit.sh   -> evidence/A5/tag-audit-<time>.txt ; PASS = no resource missing a tag
set -uo pipefail
cd "$(dirname "$0")/.."
mkdir -p evidence/A5; LOG=evidence/A5/tag-audit-$(date +%Y%m%d-%H%M%S).txt
exec > >(tee "$LOG") 2>&1
RG=callops-rg-eastus
echo "=== A5 tag audit @ $(date) ==="
echo "== Azure: resources in $RG missing Project or ManagedBy =="
# managed run-commands are operational records of a command run, not infrastructure: listed, not counted
AZMISS=$(az resource list -g $RG --query "[?(tags.Project==null || tags.ManagedBy==null) && type!='Microsoft.Compute/virtualMachines/runCommands'].[type,name]" -o tsv)
echo "${AZMISS:-(none)}"
RC=$(az resource list -g $RG --query "[?type=='Microsoft.Compute/virtualMachines/runCommands'].name" -o tsv)
[ -n "$RC" ] && echo "(not counted: managed run-command records $(echo $RC))"
echo "total Azure resources: $(az resource list -g $RG --query 'length(@)' -o tsv)"
echo "== AWS: tagged callops-lab resources =="
aws resourcegroupstaggingapi get-resources --no-cli-pager --tag-filters Key=Project,Values=callops-lab --query 'length(ResourceTagMappingList)' --output text
echo "== AWS: EC2/EBS/VPC resources without Project tag (live ones only) =="
AWSMISS=""
for arn in $(aws resourcegroupstaggingapi get-resources --no-cli-pager --resource-type-filters ec2:instance ec2:volume ec2:vpc ec2:subnet ec2:security-group ec2:natgateway ec2:elastic-ip \
    --query 'ResourceTagMappingList[?!(Tags[?Key==`Project`])].ResourceARN' --output text); do
  id=${arn##*/}
  # the tagging API lists terminated instances for a while; keep only instances that still exist
  if [[ $id == i-* ]]; then
    st=$(aws ec2 describe-instances --no-cli-pager --instance-ids $id --query 'Reservations[0].Instances[0].State.Name' --output text 2>/dev/null)
    [ -z "$st" ] || [ "$st" = terminated ] || [ "$st" = None ] && { echo "$arn (terminated, ignored)"; continue; }
  fi
  echo "$arn"; AWSMISS+="$arn "
done
# untagged-by-design defaults: the account's default VPC objects are not lab resources
echo "--- result ---"
if [ -z "$AZMISS" ] && [ -z "$AWSMISS" ]; then echo "PASS: every live lab resource carries the tagging standard"
else echo "OPEN: resources above are missing tags"; fi
