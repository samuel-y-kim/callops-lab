# N3/N7/F3 body, run on pve01 by `bash scripts/edge_up.sh`. Prepended: NXPW, CFG_B64 (tar of network/nexus/configs
# + network/edge). Builds the DC edge:
#   leaf2 Eth1/5    (VRF TENANT = App VLAN 10, 172.31.255.1/30) <-> edge1 eth0    172.31.255.2/30
#   leaf2 Eth1/5.20 (VRF MGMT   = Mgmt VLAN 20, 172.31.255.5/30) <-> edge1 eth0.20 172.31.255.6/30
#   edge1 = Debian + FRR (AS 65100) + nftables. It advertises the cloud prefixes and a 172.16/16 summary, so
#   App <-> Mgmt and DC -> cloud traffic all cross its zone policy (default drop + log). Uplink: vmbr1 VLAN 20
#   192.168.120.30 -> pve01 MASQUERADE -> Azure DC subnet (AWS via the Azure VPN gateway when the vpn stack is up).
# Switch configs are applied by rebooting the leaf with a fresh bootstrap ISO (NX-OS reads nxos_config.txt at boot).
# Idempotent.
set -uo pipefail
EDGE=320
nxs() { timeout 60 sshpass -p "$NXPW" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
  -o LogLevel=ERROR admin@$1 "$2" 2>&1; }
E() { timeout 40 ssh -i /root/.ssh/id_rsa -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 \
  -o LogLevel=ERROR callops@192.168.120.30 "$1" 2>&1; }
W=/root/nexus; mkdir -p $W; echo "$CFG_B64" | base64 -d | tar -xz -C $W   # -> $W/nexus/configs, $W/edge

# 1. border link bridge
ip link show nxedge >/dev/null 2>&1 || { ip link add nxedge type bridge; ip link set nxedge mtu 9216 up; }
grep -q '^auto nxedge$' /etc/network/interfaces.d/nexus 2>/dev/null || printf 'auto nxedge\niface nxedge inet manual\n    bridge-ports none\n    bridge-stp off\n    bridge-fd 0\n    mtu 9216\n\n' >> /etc/network/interfaces.d/nexus

# 2. leaves: fresh bootstrap ISOs from git; reboot a leaf whose running config is older than git
reboot_leaf() { # $1 vmid $2 name
  qm shutdown $1 --timeout 120 >/dev/null 2>&1 || qm stop $1 >/dev/null; qm start $1
  for t in $(seq 1 12); do
    s=/var/run/qemu-server/$1.serial0
    if [ -S $s ] && ( printf '\r'; sleep 3 ) | timeout 5 socat -T 4 - UNIX-CONNECT:$s 2>/dev/null | grep -q 'loader >'; then
      ( printf 'boot nxos64-cs.10.4.8.M.bin\r'; sleep 2 ) | timeout 4 socat - UNIX-CONNECT:$s >/dev/null 2>&1 || true
      echo "$2 was at loader: booted nxos64-cs.10.4.8.M.bin"
    fi
    sleep 20
  done; }
for l in "211 leaf1 192.168.120.21" "212 leaf2 192.168.120.22"; do
  set -- $l; id=$1; name=$2; ip=$3
  python3 - "$W/nexus/configs/$name.cfg" "$W/$name/nxos_config.txt" <<'PY'
import os,sys; os.makedirs(os.path.dirname(sys.argv[2]),exist_ok=True)
open(sys.argv[2],'w').write(open(sys.argv[1]).read().replace('__ADMIN_PW__',os.environ['NXPW']))
PY
  genisoimage -quiet -o /var/lib/vz/template/iso/nx-$name.iso -l --iso-level 2 "$W/$name/nxos_config.txt"
  need=0
  [ $id = 212 ] && ! qm config 212 | grep -q '^net5:' && { qm set 212 --net5 e1000,bridge=nxedge >/dev/null; need=1; }
  # wait up to 15 min for the switch to answer (it may still be booting after a pve01 start)
  for i in $(seq 1 30); do nxs $ip 'show version' | grep -q 'NXOS: version' && break; sleep 30; done
  nxs $ip 'show vrf MGMT' | grep -q '^MGMT ' || need=1
  [ $need = 1 ] && { echo "$name: config older than git -> reboot with the new bootstrap ISO"; reboot_leaf $id $name; } || echo "$name: config current"
done

# 3. edge1: linked clone of the Debian 13 template, configured from network/edge by a cloud-init vendor snippet
pvesm set local --content iso,vztmpl,backup,snippets >/dev/null 2>&1; mkdir -p /var/lib/vz/snippets
b64() { base64 -w0 "$W/edge/$1"; }
cat > /var/lib/vz/snippets/edge1.yml <<EOF
#cloud-config
package_update: true
packages: [frr, nftables, tcpdump]
write_files:
  - {path: /etc/sysctl.d/90-edge.conf, content: "net.ipv4.ip_forward=1\n"}
  - {path: /etc/frr/frr.conf, encoding: b64, content: $(b64 frr.conf)}
  - {path: /etc/nftables.conf, encoding: b64, content: $(b64 nftables.conf)}
  - {path: /etc/systemd/system/edge-vlan20.service, encoding: b64, content: $(b64 edge-vlan20.service)}
runcmd:
  - [ sh, -c, 'sysctl -p /etc/sysctl.d/90-edge.conf; sed -i "s/^bgpd=no/bgpd=yes/" /etc/frr/daemons; chown frr:frr /etc/frr/frr.conf; systemctl daemon-reload; systemctl enable --now edge-vlan20 nftables; nft -f /etc/nftables.conf; systemctl restart frr; echo EDGE-READY > /dev/ttyS0' ]
EOF
if ! qm status $EDGE >/dev/null 2>&1; then
  qm clone 9000 $EDGE --name edge1 >/dev/null
  qm set $EDGE --memory 1024 --serial0 socket \
    --net0 virtio,bridge=nxedge --net1 virtio,bridge=vmbr1,tag=20 \
    --ipconfig0 ip=172.31.255.2/30 --ipconfig1 ip=192.168.120.30/24,gw=192.168.120.1 \
    --nameserver 168.63.129.16 --sshkeys /root/.ssh/id_rsa.pub \
    --cicustom vendor=local:snippets/edge1.yml --onboot 1 >/dev/null
  echo "edge1 (VM $EDGE) created"
fi
qm status $EDGE | grep -q running || qm start $EDGE
for i in $(seq 1 40); do E 'systemctl is-active frr' 2>/dev/null | grep -qx active && break; sleep 15; done
# an existing edge1: push the git versions of its configs (same files the snippet installs)
for f in frr.conf:/etc/frr/frr.conf nftables.conf:/etc/nftables.conf edge-vlan20.service:/etc/systemd/system/edge-vlan20.service; do
  src=${f%%:*}; dst=${f#*:}
  if ! E "sudo cat $dst" | cmp -s - "$W/edge/$src"; then
    E "echo $(b64 $src) | base64 -d | sudo tee $dst >/dev/null" && echo "edge1: updated $dst"; CH=1
  fi
done
if [ "${CH:-0}" = 1 ]; then
  E 'sudo chown frr:frr /etc/frr/frr.conf; sudo systemctl daemon-reload; sudo systemctl enable --now edge-vlan20; sudo systemctl restart edge-vlan20; sudo nft -f /etc/nftables.conf; sudo systemctl restart frr' >/dev/null
fi
# wait for both border sessions (the leaves may still be booting)
for i in $(seq 1 60); do
  n=$(E 'sudo vtysh -c "show bgp summary"' | awk '/^172\.31\.255\.[15] / && $(NF-2) ~ /^[0-9]+$/' | wc -l)
  [ "$n" -ge 2 ] && break; sleep 20
done
echo "=== EVIDENCE edge ($(date -Is)) ==="
qm list | grep -E 'leaf|edge1'
echo "## edge1: show bgp summary"; E 'sudo vtysh -c "show bgp summary"' | grep -E 'Neighbor|^172\.'
echo "## edge1: BGP routes"; E 'sudo vtysh -c "show ip route bgp"' | grep -E '^B'
echo "## leaf2: BGP to edge1 per VRF"; for v in TENANT MGMT; do nxs 192.168.120.22 "show ip bgp summary vrf $v" | grep -E '^172\.' | sed "s/^/  $v /"; done
echo "## leaf2 MGMT: route to the App VLAN"; nxs 192.168.120.22 'show ip route 172.16.10.0/24 vrf MGMT' | grep -E '172.16|via'
echo "## leaf1 TENANT: route to the Mgmt VLAN (EVPN type-5)"; nxs 192.168.120.21 'show ip route 172.16.20.13 vrf TENANT' | grep -E '172.16|via'
echo "## leaf1 TENANT: cloud route"; nxs 192.168.120.21 'show ip route 10.30.0.0/16 vrf TENANT' | grep -E '10.30|via'
