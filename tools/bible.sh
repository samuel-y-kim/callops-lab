#!/usr/bin/env bash
# Look up Recovery Version verses live via LSM's official API (no text is stored).
# Usage:  bash tools/bible.sh "John 3:16"      bash tools/bible.sh "Rom. 8:2; Eph. 1:22-23"
# Credentials: ~/.lsm-verse.env (outside the repo, never committed), containing:
#   LSM_APPID=your_app_id
#   LSM_TOKEN=your_token
set -euo pipefail
CRED="$HOME/.lsm-verse.env"
[ -f "$CRED" ] || { echo "Missing $CRED. Create it with LSM_APPID=... and LSM_TOKEN=... (from api.lsm.org)"; exit 1; }
# shellcheck disable=SC1090
source "$CRED"
[ -n "${LSM_APPID:-}" ] && [ -n "${LSM_TOKEN:-}" ] || { echo "LSM_APPID / LSM_TOKEN not set in $CRED"; exit 1; }
REF="${*:?usage: bash tools/bible.sh \"John 3:16\"}"
curl -s -u "$LSM_APPID:$LSM_TOKEN" -H 'Accept: application/json' \
  --data-urlencode "String=$REF" -d Lang=eng -d Out=json \
  https://api.lsm.org/recver/txo.php \
| python3 -c '
import json,sys
d=json.load(sys.stdin)
if d.get("message"): print("API:", d["message"])
for v in d.get("verses", []):
    print(f"{v[\"ref\"]}  {v[\"text\"]}")
print()
print(d.get("copyright",""))'
