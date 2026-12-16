# shellcheck shell=bash
# Phase 6 (N1-N5) body, run on pve01 through run-command. scripts/nexus_up.sh prepends
# NXPW (admin password) and CFG_B64 (tar of network/nexus/configs). Idempotent.
set -euo pipefail
IMG=/var/lib/vz/template/qcow/nexus9300v64.10.4.8.M.qcow2
[ -s "$IMG" ] || { echo "FAIL: $IMG missing (run scripts/stage_images.sh)"; exit 1; }
need=""; command -v genisoimage >/dev/null || need+=" genisoimage"; command -v sshpass >/dev/null || need+=" sshpass"
if [ -n "$need" ]; then
  # shellcheck disable=SC2086
  { apt-get -q update && apt-get -y -q install $need; } >/var/log/nexus-apt.log 2>&1 || { echo "FAIL: apt install$need (see /var/log/nexus-apt.log)"; exit 1; }
fi
KVM=1; [ -e /dev/kvm ] || KVM=0

# keep ZFS ARC from eating the RAM the 4 switches need (4 x 10 GB on a 64 GB host)
echo 4294967296 > /sys/module/zfs/parameters/zfs_arc_max || true
echo "options zfs zfs_arc_max=4294967296" > /etc/modprobe.d/zfs-arc.conf

# point-to-point fabric links + host-facing ports: one isolated Linux bridge each
add_br() { ip link show "$1" >/dev/null 2>&1 || { ip link add "$1" type bridge; ip link set "$1" mtu 9216 up; }
  grep -q "^auto $1\$" /etc/network/interfaces.d/nexus 2>/dev/null || printf 'auto %s\niface %s inet manual\n    bridge-ports none\n    bridge-stp off\n    bridge-fd 0\n    mtu 9216\n\n' "$1" "$1" >> /etc/network/interfaces.d/nexus; }
for b in nxs1l1 nxs1l2 nxs2l1 nxs2l2 nxh1 nxh2 nxh3; do add_br $b; done

W=/root/nexus; mkdir -p $W; echo "$CFG_B64" | base64 -d | tar -xz -C $W
# id name eth1/1 eth1/2 eth1/3 eth1/4
NODES="201 spine1 nxs1l1 nxs1l2 - -
202 spine2 nxs2l1 nxs2l2 - -
211 leaf1 nxs1l1 nxs2l1 nxh1 -
212 leaf2 nxs1l2 nxs2l2 nxh2 nxh3"
while read -r id name e1 e2 e3 e4; do
  python3 - "$W/configs/$name.cfg" "$W/$name/nxos_config.txt" <<'PY'
import os,sys; os.makedirs(os.path.dirname(sys.argv[2]),exist_ok=True)
open(sys.argv[2],'w').write(open(sys.argv[1]).read().replace('__ADMIN_PW__',os.environ['NXPW']))
PY
  genisoimage -quiet -o /var/lib/vz/template/iso/nx-$name.iso -l --iso-level 2 "$W/$name/nxos_config.txt"
  if ! qm status $id >/dev/null 2>&1; then
    qm create $id --name $name --memory 10240 --cores 2 --cpu host --kvm $KVM --bios ovmf --machine q35 \
      --efidisk0 tank:1,efitype=4m,pre-enrolled-keys=0 --serial0 socket --ostype l26 \
      --net0 e1000,bridge=vmbr1,tag=20 >/dev/null
    qm set $id --sata0 tank:0,import-from=$IMG >/dev/null
    qm set $id --ide2 local:iso/nx-$name.iso,media=cdrom --boot order=sata0 >/dev/null
    n=1; for br in $e1 $e2 $e3 $e4; do [ "$br" != - ] && qm set $id --net$n e1000,bridge=$br >/dev/null; n=$((n+1)); done
  fi
  [[ $(qm status $id) == *running* ]] || qm start $id
done <<< "$NODES"

# test hosts (linked clones of the stage-3 Debian template): h1 leaf1 VLAN10, h2 leaf2 VLAN10, h3 leaf2 VLAN20
if qm status 9000 >/dev/null 2>&1; then
  while read -r id name br ip gw; do
    qm status $id >/dev/null 2>&1 || { qm clone 9000 $id --name $name >/dev/null
      qm set $id --net0 virtio,bridge=$br --ipconfig0 ip=$ip/24,gw=$gw >/dev/null; }
    [[ $(qm status $id) == *running* ]] || qm start $id
  done <<'H'
311 h1 nxh1 172.16.10.11 172.16.10.1
312 h2 nxh2 172.16.10.12 172.16.10.1
313 h3 nxh3 172.16.20.13 172.16.20.1
H
else echo "NOTE: template 9000 missing (run stage 3 first); test hosts skipped"; fi

echo "=== EVIDENCE nexus build ==="
echo "KVM acceleration: $([ $KVM = 1 ] && echo yes || echo 'no (TCG: switches will be very slow)')"
qm list | grep -E 'VMID|spine|leaf|h[123] '
free -g | head -2
echo "Switches take ~10-15 min to boot NX-OS. Then: bash scripts/nexus_up.sh check"
