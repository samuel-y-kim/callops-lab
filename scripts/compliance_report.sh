#!/usr/bin/env bash
# Phase 4 (K2-K4): compliance posture snapshot from Azure Policy (NIST 800-53 r5, ISO 27001) and AWS Config.
# First run after apply: Azure evaluation takes up to ~30 min; this triggers a scan and waits.
set -euo pipefail
cd "$(dirname "$0")/.."
RG=callops-rg-eastus
mkdir -p evidence/K
out=evidence/K/compliance-$(date +%Y%m%d-%H%M%S).txt
{
echo "=== Azure Policy: compliance for $RG ($(date -Is)) ==="
az policy state trigger-scan -g $RG --no-wait >/dev/null 2>&1 || true   # async; results below are the latest completed evaluation
for a in callops-nist-800-53-r5 callops-iso-27001; do
  echo "--- $a ---"
  az policy state summarize -g $RG --filter "policyAssignmentName eq '$a'" \
    --query "value[0].results.{nonCompliantResources:nonCompliantResources, nonCompliantPolicies:nonCompliantPolicies}" -o json || true
  echo "  policy states: $(az policy state list -g $RG --filter "policyAssignmentName eq '$a'" --query "length([?complianceState=='Compliant'])" -o tsv 2>/dev/null) compliant, $(az policy state list -g $RG --filter "policyAssignmentName eq '$a'" --query "length([?complianceState=='NonCompliant'])" -o tsv 2>/dev/null) non-compliant"
  az policy state list -g $RG --filter "policyAssignmentName eq '$a' and complianceState eq 'NonCompliant'" \
    --query "[].{policy:policyDefinitionReferenceId, resource:resourceId}" -o tsv | awk -F'\t' '{n=split($2,a,"/"); print "  NonCompliant  " $1 "  ->  " a[n]}' | sort -u | head -40
done
echo
echo "=== AWS Config rules (NIST 800-53 r5 mapping in rule description) ==="
aws configservice start-config-rules-evaluation --config-rule-names $(aws configservice describe-config-rules --query "ConfigRules[?starts_with(ConfigRuleName,'callops-')].ConfigRuleName" --output text) >/dev/null 2>&1 || true
sleep 60
aws configservice describe-compliance-by-config-rule --query "ComplianceByConfigRules[?starts_with(ConfigRuleName,'callops-')].[ConfigRuleName,Compliance.ComplianceType]" --output table
aws configservice describe-config-rules --query "ConfigRules[?starts_with(ConfigRuleName,'callops-')].[ConfigRuleName,Description]" --output table
} | tee "$out"
echo "Saved: $out"
