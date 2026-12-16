# shellcheck shell=bash
# Source this, then:  pve_run <local-script>
# Runs a script on pve01 through Azure run-command and prints its WHOLE output, returning the script's exit code.
# run-command only returns the last 4 KB of stdout, so the script's output is written to a log on pve01
# (/root/callops-run/) and fetched back gzip+base64 in 3000-character chunks (one run-command call each).
PVE_RG=${PVE_RG:-callops-rg-eastus}; PVE_VM=${PVE_VM:-callops-pve01}
_pve_rc() { az vm run-command invoke -g "$PVE_RG" -n "$PVE_VM" --command-id RunShellScript --scripts "$1" --query "value[0].message" -o tsv; }
_pve_stdout() { sed -n '/^\[stdout\]$/,/^\[stderr\]$/{/^\[std\(out\|err\)\]$/!p;}'; }
pve_run() {
  local id log w meta rc n off=0 b64=""
  id=$(basename "$1" .sh)-$(date +%Y%m%d-%H%M%S)-$$; log=/root/callops-run/$id.log
  w=$(mktemp)
  { echo '#!/bin/bash'
    echo 'mkdir -p /root/callops-run && chmod 700 /root/callops-run && cd /root/callops-run'
    printf 'echo %s | base64 -d > %s.sh\n' "$(base64 -w0 < "$1")" "$id"
    printf 'bash %s.sh > %s 2>&1; rc=$?; rm -f %s.sh\n' "$id" "$log" "$id"
    printf 'echo "PVE_RC=$rc PVE_B64=$(gzip -cn %s | base64 -w0 | wc -c)"\n' "$log"; } > "$w"
  meta=$(_pve_rc @"$w" | _pve_stdout); rm -f "$w"
  rc=$(sed -n 's/.*PVE_RC=\([0-9]*\).*/\1/p' <<<"$meta"); n=$(sed -n 's/.*PVE_B64=\([0-9]*\).*/\1/p' <<<"$meta")
  if [ -z "$n" ]; then echo "pve_run: no result from run-command (script still running past the 90-min limit, or the VM agent is down):"; echo "$meta"; return 1; fi
  while [ "$off" -lt "$n" ]; do
    b64+=$(_pve_rc "gzip -cn $log | base64 -w0 | cut -c $((off+1))-$((off+3000))" | _pve_stdout | tr -d '\n')
    off=$((off+3000))
  done
  base64 -d <<<"$b64" | gunzip
  echo "(full log on pve01: $log, exit code ${rc:-?})"
  return "${rc:-1}"
}
