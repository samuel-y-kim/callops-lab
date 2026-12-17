# N3/N7 body, run on pve01 by `bash scripts/edge_up.sh`. Prepended: NXPW, CFG_B64 (network/nexus/configs).
# Adds the DC edge: leaf2 Eth1/5 (VRF TENANT, 172.31.255.1/30) <-> edge1 (Debian + FRR + nftables,
# 172.31.255.2/30, AS 65100). eBGP: leaf2 advertises 172.16.10/24 + 172.16.20/24, edge1 advertises the
# cloud prefixes 10.30/16 (Azure) and 10.20/16 (AWS, via the Azure VPN gateway when the vpn stack is up).
# edge1 forwards only what the zone policy allows, logs every drop, and SNATs to its uplink
# (vmbr1 VLAN 20, 192.168.120.30 -> pve01 MASQUERADE -> Azure DC subnet). Idempotent.
set -uo pipefail
EDGE=320
nx() { timeout 60 sshpass -p "$NXPW" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
  -o LogLevel=ERROR admin@192.168.120.22 "$1" 2>&1; }

# 1. border link bridge
ip link show nxedge >/dev/null 2>&1 || { ip link add nxedge type bridge; ip link set nxedge mtu 9216 up; }
grep -q '^auto nxedge$' /etc/network/interfaces.d/nexus 2>/dev/null || printf 'auto nxedge\niface nxedge inet manual\n    bridge-ports none\n    bridge-stp off\n    bridge-fd 0\n    mtu 9216\n\n' >> /etc/network/interfaces.d/nexus

# 2. leaf2: refresh its bootstrap ISO from git, apply the border config live, save, and add NIC 5 (needs a reboot)
W=/root/nexus; mkdir -p $W; echo "$CFG_B64" | base64 -d | tar -xz -C $W
python3 - "$W/configs/leaf2.cfg" "$W/leaf2/nxos_config.txt" <<'PY'
import os,sys; os.makedirs(os.path.dirname(sys.argv[2]),exist_ok=True)
open(sys.argv[2],'w').write(open(sys.argv[1]).read().replace('__ADMIN_PW__',os.environ['NXPW']))
PY
genisoimage -quiet -o /var/lib/vz/template/iso/nx-leaf2.iso -l --iso-level 2 "$W/leaf2/nxos_config.txt"
CFG='configure terminal ; interface Ethernet1/5 ; description border: eBGP to edge1 (DC edge router/firewall, AS 65100) ; no switchport ; vrf member TENANT ; ip address 172.31.255.1/30 ; no shutdown ; router bgp 65001 ; vrf TENANT ; address-family ipv4 unicast ; network 172.16.10.0/24 ; network 172.16.20.0/24 ; exit ; neighbor 172.31.255.2 ; remote-as 65100 ; description edge1 (DC edge) ; address-family ipv4 unicast ; end ; copy running-config startup-config'
echo "leaf2 live config: $(nx "$CFG" | tail -2 | tr '\n' ' ')"
if ! qm config 212 | grep -q '^net5:'; then
  qm set 212 --net5 e1000,bridge=nxedge >/dev/null
  echo "leaf2: NIC 5 added; rebooting leaf2 so NX-OS sees Ethernet1/5"
  qm shutdown 212 --timeout 120 >/dev/null 2>&1 || qm stop 212 >/dev/null
  qm start 212
  for t in $(seq 1 12); do
    s=/var/run/qemu-server/212.serial0
    if [ -S $s ] && ( printf '\r'; sleep 3 ) | timeout 5 socat -T 4 - UNIX-CONNECT:$s 2>/dev/null | grep -q 'loader >'; then
      ( printf 'boot nxos64-cs.10.4.8.M.bin\r'; sleep 2 ) | timeout 4 socat - UNIX-CONNECT:$s >/dev/null 2>&1 || true
      echo "leaf2 was at loader: booted nxos64-cs.10.4.8.M.bin"
    fi
    sleep 20
  done
fi

# 3. edge1: linked clone of the Debian 13 template, set up by a cloud-init vendor snippet
pvesm set local --content iso,vztmpl,backup,snippets >/dev/null 2>&1; mkdir -p /var/lib/vz/snippets
cat > /var/lib/vz/snippets/edge1.yml <<'EOF'
#cloud-config
package_update: true
packages: [frr, nftables, tcpdump]
write_files:
  - path: /etc/sysctl.d/90-edge.conf
    content: "net.ipv4.ip_forward=1\n"
  - path: /etc/frr/frr.conf
    content: |
      frr defaults traditional
      hostname edge1
      ip route 10.30.0.0/16 192.168.120.1
      ip route 10.20.0.0/16 192.168.120.1
      router bgp 65100
       bgp router-id 172.31.255.2
       no bgp ebgp-requires-policy
       neighbor 172.31.255.1 remote-as 65001
       neighbor 172.31.255.1 description leaf2-border
       address-family ipv4 unicast
        network 10.30.0.0/16
        network 10.20.0.0/16
       exit-address-family
  - path: /etc/nftables.conf
    content: |
      #!/usr/sbin/nft -f
      flush ruleset
      # zones: dc-app = VLAN 10 (172.16.10/24), dc-mgmt = VLAN 20 (172.16.20/24), cloud = 10.30/16 + 10.20/16
      define CLOUD = { 10.30.0.0/16, 10.20.0.0/16 }
      table inet edge {
        counter allow_ping {}
        counter allow_app {}
        counter allow_trace {}
        counter deny_log {}
        chain forward {
          type filter hook forward priority 0; policy drop;
          ct state established,related accept
          ip saddr 172.16.0.0/16 ip daddr $CLOUD icmp type echo-request counter name allow_ping accept
          ip saddr 172.16.10.0/24 ip daddr $CLOUD tcp dport 8000 counter name allow_app accept
          ip saddr 172.16.0.0/16 ip daddr $CLOUD udp dport 33434-33534 counter name allow_trace accept
          log prefix "EDGE-DENY " level info counter name deny_log drop
        }
      }
      table ip nat {
        chain post { type nat hook postrouting priority 100; ip saddr 172.16.0.0/16 ip daddr $CLOUD masquerade; }
      }
runcmd:
  - [ sh, -c, 'sysctl -p /etc/sysctl.d/90-edge.conf; sed -i "s/^bgpd=no/bgpd=yes/" /etc/frr/daemons; chown frr:frr /etc/frr/frr.conf; systemctl enable --now nftables; nft -f /etc/nftables.conf; systemctl restart frr; echo EDGE-READY > /dev/ttyS0' ]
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
E() { timeout 30 ssh -i /root/.ssh/id_rsa -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o LogLevel=ERROR callops@192.168.120.30 "$1" 2>&1; }
for i in $(seq 1 40); do E 'systemctl is-active frr nftables' 2>/dev/null | grep -qx active && break; sleep 15; done
# wait for the border session (leaf2 may still be booting)
for i in $(seq 1 60); do E 'sudo vtysh -c "show bgp summary"' | grep -E '^172\.31\.255\.1 ' | awk '{exit !($NF ~ /^[0-9]+$/)}' && break; sleep 20; done
echo "=== EVIDENCE edge ($(date -Is)) ==="
qm list | grep -E 'leaf2|edge1'
echo "## edge1: show bgp summary"; E 'sudo vtysh -c "show bgp summary"' | grep -E 'Neighbor|^172\.'
echo "## edge1: BGP routes"; E 'sudo vtysh -c "show ip route bgp"' | grep -E '^B'
echo "## leaf2: show ip bgp summary vrf TENANT"; nx 'show ip bgp summary vrf TENANT' | grep -E 'Neighbor|^172\.'
echo "## leaf2: cloud routes in VRF TENANT"; nx 'show ip route 10.30.0.0/16 vrf TENANT' | grep -E '10.30|via'
echo "## leaf1 (remote, via EVPN type-5)"; timeout 60 sshpass -p "$NXPW" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR admin@192.168.120.21 'show ip route 10.30.0.0/16 vrf TENANT' 2>&1 | grep -E '10.30|via'
