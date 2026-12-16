#!/usr/bin/env bash
# Checkov scan of all Terraform stacks; prints passed/failed and the failed checks. Usage: bash scripts/scan.sh
cd "$(dirname "$0")/.." || exit 1
mkdir -p evidence/K
OUT="evidence/K/checkov-$(date +%Y%m%d-%H%M%S).txt"
docker run --rm -v "$PWD/terraform:/tf" bridgecrew/checkov -d /tf --framework terraform --skip-path .terraform --quiet --compact -o json 2>/dev/null | python3 -c '
import json,sys,collections
d=json.load(sys.stdin); d=d if isinstance(d,list) else [d]; o=collections.OrderedDict(); p=0
for r in d:
  p+=r["summary"]["passed"]
  for f in r["results"]["failed_checks"]:
    o.setdefault(f["check_id"]+" "+f["check_name"],[]).append(f["resource"]+" ["+f["file_path"].split("/")[1]+"]")
print(p,"passed,",sum(map(len,o.values())),"failed")
for k,v in o.items(): print("-",k,"->",", ".join(v))' | tee "$OUT"
echo "Saved: $OUT"
