# Phase 6 acceptance (N1, N2, N3, N4, N5): show commands from every switch + host pings.
set -uo pipefail
# hard timeout per command: a half-booted NX-OS accepts TCP 22 and then never answers, which hung the whole
# run-command (and with it pve01's VM agent) for 90 min on 2026-12-16
nx() { timeout 45 sshpass -p "$NXPW" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
  -o ServerAliveInterval=5 -o ServerAliveCountMax=3 -o LogLevel=ERROR admin@$1 "$2" 2>&1 || { echo "(no answer from $1 in 45 s)"; return 1; }; }
for sw in "spine1 192.168.120.11" "spine2 192.168.120.12" "leaf1 192.168.120.21" "leaf2 192.168.120.22"; do
  set -- $sw; echo; echo "######## $1 ($2) ########"
  nx $2 "show version | include 'NXOS: version|uptime'" || { echo "$1 not reachable yet; serial console tail:"
    id=$(qm list | awk -v n=$1 '$2==n{print $1}')
    (printf '\r'; sleep 3) | timeout 5 socat - UNIX-CONNECT:/var/run/qemu-server/$id.serial0 2>/dev/null | tr -d '\r' | tail -8; continue; }
  nx $2 "show ip ospf neighbors"
  nx $2 "show bgp l2vpn evpn summary | begin Neighbor"
  case $1 in leaf*) nx $2 "show nve peers"; nx $2 "show nve vni"; nx $2 "show ip arp vrf TENANT";; esac
done
echo; echo "######## host tests ########"
L1=192.168.120.21; L2=192.168.120.22
echo "leaf1 -> h1 172.16.10.11 (local VLAN 10, N4):"; nx $L1 "ping 172.16.10.11 vrf TENANT count 3" | tail -2
echo "leaf2 -> h2 172.16.10.12 (local VLAN 10, N4):"; nx $L2 "ping 172.16.10.12 vrf TENANT count 3" | tail -2
echo "leaf2 -> h3 172.16.20.13 (local VLAN 20, N4):"; nx $L2 "ping 172.16.20.13 vrf TENANT count 3" | tail -2
echo; echo "leaf1 learned leaf2's hosts over EVPN (type-2 MAC/IP, next hop = leaf2 VTEP 10.0.1.12, N5):"
nx $L1 "show l2route evpn mac-ip all"
nx $L1 "show mac address-table vlan 10"
echo; echo "leaf1 (src 10.99.0.11) -> h2 on leaf2 through the VXLAN fabric (N5):"
nx $L1 "ping 172.16.10.12 vrf TENANT source 10.99.0.11 count 5" | tail -2
