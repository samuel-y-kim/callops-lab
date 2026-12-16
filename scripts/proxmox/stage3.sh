#!/bin/bash
# Stage 3 (V2 acceptance): Debian 13 cloud-init template on ZFS, linked clone on VLAN 10,
# boot + ping, VM snapshot/rollback and ZFS dataset snapshot/rollback. Idempotent.
set -euo pipefail
IMG=/var/lib/vz/template/debian-13-genericcloud-amd64.qcow2
mkdir -p /var/lib/vz/template
[ -s "$IMG" ] || wget -q -O "$IMG" https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2
KVM=1; [ -e /dev/kvm ] || KVM=0

if ! qm status 9000 >/dev/null 2>&1; then
  qm create 9000 --name deb13-tmpl --memory 1024 --cores 1 --ostype l26 --kvm $KVM \
    --net0 virtio,bridge=vmbr1,tag=10 --scsihw virtio-scsi-single --serial0 socket --vga serial0
  qm set 9000 --scsi0 tank:0,import-from="$IMG" >/dev/null
  qm set 9000 --ide2 tank:cloudinit --boot order=scsi0 --ciuser callops --ipconfig0 ip=dhcp >/dev/null
  qm template 9000
fi
clone101() {
  qm clone 9000 101 --name app01 >/dev/null            # linked clone (ZFS)
  qm set 101 --ipconfig0 ip=192.168.110.50/24,gw=192.168.110.1 --nameserver 168.63.129.16 >/dev/null
}
waitping() { # $1 = tries (2 s each); sets up/boot_s
  local t0=$(date +%s); up=no
  for i in $(seq 1 "$1"); do ping -c1 -W1 192.168.110.50 >/dev/null 2>&1 && { up=yes; break; }; sleep 2; done
  boot_s=$(( $(date +%s) - t0 ))
}
qm status 101 >/dev/null 2>&1 || clone101
qm status 101 | grep -q running || qm start 101
waitping 90
if [ $up = no ]; then   # self-heal: a guest left without network (e.g. by an old crash-consistent rollback) is re-cloned
  echo "app01 silent after ${boot_s}s: re-cloning from template 9000"
  qm stop 101 --skiplock 1 >/dev/null 2>&1 || true; qm destroy 101 --purge 1 --skiplock 1 >/dev/null
  clone101; qm start 101; waitping 90
fi

echo "=== EVIDENCE stage 3 ==="
echo "KVM acceleration: $([ $KVM = 1 ] && echo yes || echo 'no (TCG emulation)')"
qm list
echo "app01 (VLAN 10, 192.168.110.50) answers ping: $up (after ${boot_s}s)"
qm config 101 | grep -E '^(net0|ipconfig0|scsi0)'
zfs list -o name,used,origin -r tank | head -8

echo "--- VM snapshot + rollback ---"
qm listsnapshot 101 | grep -q pre-change && qm delsnapshot 101 pre-change
# --vmstate: RAM is saved too, so rollback resumes the running guest instead of booting a crash-consistent disk
qm snapshot 101 pre-change --description "before change window" --vmstate 1
qm set 101 --memory 1536 >/dev/null     # the "change": memory 1024 -> 1536 (pending until reboot)
echo "memory before rollback: $(qm config 101 | sed -n 's/^memory: //p') MiB"
qm rollback 101 pre-change --start 1
echo "memory after rollback:  $(qm config 101 | sed -n 's/^memory: //p') MiB (expected: 1024)"
qm status 101 | grep -q running || qm start 101
waitping 90
echo "app01 answers ping after rollback: $up (after ${boot_s}s; status: $(qm status 101))"

echo "--- ZFS dataset snapshot + rollback ---"
zfs list tank/demo >/dev/null 2>&1 || zfs create tank/demo
echo v1 > /tank/demo/config.txt; zfs destroy tank/demo@v1 2>/dev/null || true; zfs snapshot tank/demo@v1
echo v2-bad-change > /tank/demo/config.txt; echo "before rollback: $(cat /tank/demo/config.txt)"
zfs rollback tank/demo@v1; echo "after rollback:  $(cat /tank/demo/config.txt)"
