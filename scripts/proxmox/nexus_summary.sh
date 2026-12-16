# Phase 6 compact evidence (N1-N3): version, OSPF and EVPN BGP per switch. Kept short because
# run-command (v1) returns only the last 4 KB of output; nexus_check.sh covers N4/N5.
set -uo pipefail
nx() { timeout 45 sshpass -p "$NXPW" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
  -o ServerAliveInterval=5 -o ServerAliveCountMax=3 -o LogLevel=ERROR admin@$1 "$2" 2>&1 || echo "(no answer from $1)"; }
for sw in "spine1 192.168.120.11" "spine2 192.168.120.12" "leaf1 192.168.120.21" "leaf2 192.168.120.22"; do
  set -- $sw; echo "## $1"
  nx $2 "show version" | grep -E 'NXOS: version|uptime' | sed 's/^ *//'
  nx $2 "show ip ospf neighbors" | awk '/FULL/{print "  ospf", $1, $2, $NF}'
  nx $2 "show bgp l2vpn evpn summary" | awk '$1 ~ /^10\./ && NF>=10 {print "  bgp ", $1, "AS"$3, "up", $(NF-1), "pfx", $NF}'
done
