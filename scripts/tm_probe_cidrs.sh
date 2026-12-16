#!/usr/bin/env bash
# Writes the IPv4 ranges of Azure's AzureTrafficManager service tag into
# terraform/failover/tm_probes.auto.tfvars.json (Terraform loads *.auto.tfvars.json automatically).
# Adjacent ranges are merged exactly (no extra addresses). An AWS security group allows 60 rules,
# so the stack splits them into up to 4 groups of 53 (212 max).
set -euo pipefail
OUT="terraform/failover/tm_probes.auto.tfvars.json"
az network list-service-tags --location eastus \
  --query "values[?name=='AzureTrafficManager'].properties.addressPrefixes[]" -o json \
| python3 -c '
import json,sys,ipaddress
raw=[p for p in json.load(sys.stdin) if ":" not in p]
merged=[str(n) for n in ipaddress.collapse_addresses(ipaddress.ip_network(p) for p in raw)]
json.dump({"tm_probe_cidrs":merged}, open(sys.argv[1],"w"), indent=1)
print(len(raw),"IPv4 ranges ->",len(merged),"after exact merge, written to",sys.argv[1])
if len(merged)>212: print("TOO MANY: more than 4 security groups x 53 rules. Tell Claude this number.")
' "$OUT"
