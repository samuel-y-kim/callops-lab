#!/bin/bash
# Stage 2 (run-command, after the Proxmox kernel reboot): proxmox-ve, ZFS pool on LUN 0,
# VLAN-aware internal bridge with routed + NATed gateways for VLAN 10 / 20. Idempotent.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
PW="$1"
uname -r | grep -q pve || { echo "FAIL: not on the Proxmox kernel yet ($(uname -r)); stage 1 still running?"; tail -5 /var/log/pve-stage1.log; exit 1; }

if ! dpkg -s proxmox-ve >/dev/null 2>&1; then
  echo "postfix postfix/main_mailer_type select Local only" | debconf-set-selections
  echo "postfix postfix/mailname string pve01.callops.lab" | debconf-set-selections
  apt-get -y -q install proxmox-ve postfix open-iscsi chrony >/var/log/pve-stage2-apt.log 2>&1
  apt-get -y -q remove linux-image-amd64 linux-image-cloud-amd64 'linux-image-6.12*' os-prober >>/var/log/pve-stage2-apt.log 2>&1 || true
  update-grub >/dev/null 2>&1 || true
fi
echo "root:${PW}" | chpasswd

# ZFS pool on the Azure data disk (LUN 0)
DISK=/dev/disk/azure/scsi1/lun0
[ -e "$DISK" ] || DISK=/dev/$(lsblk -dn -o NAME,SIZE | awk '$2=="128G"{print $1; exit}')
zpool list tank >/dev/null 2>&1 || zpool create -f -o ashift=12 -O compression=lz4 tank "$DISK"
pvesm status 2>/dev/null | grep -q '^tank ' || pvesm add zfspool tank -pool tank -content images,rootdir -sparse 1

# Internal VLAN-aware bridge: no physical port (Azure only accepts the NIC's own MAC),
# so guest VLANs are routed by this host and NATed out eth0.
if [ ! -f /etc/network/interfaces.d/vmbr1 ]; then
  cat > /etc/network/interfaces.d/vmbr1 <<NET
auto vmbr1
iface vmbr1 inet manual
    bridge-ports none
    bridge-stp off
    bridge-fd 0
    bridge-vlan-aware yes
    bridge-vids 2-4094

auto vmbr1.10
iface vmbr1.10 inet static
    address 192.168.110.1/24
    post-up iptables -t nat -C POSTROUTING -s 192.168.110.0/24 -o eth0 -j MASQUERADE 2>/dev/null || iptables -t nat -A POSTROUTING -s 192.168.110.0/24 -o eth0 -j MASQUERADE

auto vmbr1.20
iface vmbr1.20 inet static
    address 192.168.120.1/24
    post-up iptables -t nat -C POSTROUTING -s 192.168.120.0/24 -o eth0 -j MASQUERADE 2>/dev/null || iptables -t nat -A POSTROUTING -s 192.168.120.0/24 -o eth0 -j MASQUERADE
NET
fi
echo 'net.ipv4.ip_forward = 1' > /etc/sysctl.d/90-pve-routing.conf; sysctl -q --system
# ifupdown2 locks /run/network/.lock; on Azure's Debian image networking.service never runs (netplan/cloud-init
# own eth0), so /run/network is missing and ifup misreports it as "Another instance of this program is already running".
mkdir -p /run/network
echo 'd /run/network 0755 root root -' > /etc/tmpfiles.d/ifupdown2-run.conf
# networking.service never runs here (see above), so nothing brought vmbr1 back after a reboot and every guest
# failed to start ("bridge 'vmbr1' does not exist", 2026-12-16). The 16:09 reboot also rewrote
# /etc/network/interfaces without its "source interfaces.d" line, so ifup no longer knew vmbr1 at all.
# This helper runs at boot (before Proxmox starts onboot guests) and from this stage: it restores the source line
# and brings up only our bridges (vmbr1 + Nexus links); eth0 stays with netplan/cloud-init.
cat > /usr/local/sbin/callops-bridges <<'HELPER'
#!/bin/sh
mkdir -p /run/network
grep -q '^source /etc/network/interfaces.d/\*' /etc/network/interfaces || echo 'source /etc/network/interfaces.d/*' >> /etc/network/interfaces
# only bring vmbr1 up once: re-running ifup on a VLAN-aware bridge can strip VLANs from running VMs' tap ports
ip -br addr show vmbr1.10 2>/dev/null | grep -q 192.168.110.1 || ifup vmbr1 vmbr1.10 vmbr1.20
[ -f /etc/network/interfaces.d/nexus ] && for i in $(awk '/^auto /{print $2}' /etc/network/interfaces.d/nexus); do
  ip link show "$i" >/dev/null 2>&1 || ifup "$i"; done
# the routed VLAN sub-interfaces need their VLANs on the bridge itself ("self"); idempotent
for v in 10 20; do bridge vlan add dev vmbr1 vid $v self 2>/dev/null || true; done
sysctl -q -w net.ipv4.ip_forward=1
ip link show vmbr1 >/dev/null 2>&1
HELPER
chmod 755 /usr/local/sbin/callops-bridges
/usr/local/sbin/callops-bridges
cat > /etc/systemd/system/callops-bridges.service <<'UNIT'
[Unit]
Description=CallOps lab bridges (vmbr1 VLAN 10/20, Nexus fabric links)
After=network-online.target systemd-tmpfiles-setup.service
Wants=network-online.target
Before=pve-guests.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/callops-bridges

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload; systemctl enable callops-bridges.service >/dev/null 2>&1

echo "=== EVIDENCE stage 2 ==="
pveversion
echo "kernel: $(uname -r)"
echo "nested KVM available: $([ -e /dev/kvm ] && echo yes || echo no)"
zpool status tank | sed -n '1,8p'
pvesm status
ip -br addr show | grep -E 'vmbr1|eth0'
systemctl is-active pveproxy pvedaemon pve-cluster
