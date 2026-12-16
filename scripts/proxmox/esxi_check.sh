# shellcheck shell=bash source=scripts/proxmox/esxi_common.sh
# Phase 5 acceptance, run on pve01: S3 (ESXi mounts NFS from Proxmox) and V1 (VM deployed from a template
# on VLAN 10 reaches its gateway; snapshot + revert). Standalone ESXi has no vCenter templates, so the template is
# a master disk on the NFS datastore and "deploy" = vmkfstools thin clone + new VMX, the standalone-host method.
set -uo pipefail
need_pkgs sshpass genisoimage nfs-kernel-server
echo "--- waiting for ESXi at $ESXI (SSH, up to 25 min) ---"
wait_esxi 50 || { echo "FAIL: ESXi not reachable yet. Install still running? Watch: Proxmox UI > 401 esxi01 > Console. Re-run check later."; exit 1; }
ex 'esxcli system hostname get | grep -i fully; esxcli network ip interface ipv4 get | grep vmk0'
ex 'esxcli network vswitch standard portgroup list'

echo; echo "=== S3: NFS datastore from Proxmox (ZFS) ==="
zfs list tank/esxi-nfs >/dev/null 2>&1 || zfs create -o compression=lz4 tank/esxi-nfs
mkdir -p /etc/exports.d
echo "$NFS 192.168.120.0/24(rw,sync,no_subtree_check,no_root_squash)" > /etc/exports.d/callops-esxi.exports
systemctl enable --now nfs-server >/dev/null 2>&1; exportfs -ra
exportfs -v | grep esxi-nfs
ex 'esxcli storage nfs list | grep -q nfs-pve01 || esxcli storage nfs add -H 192.168.120.1 -s /tank/esxi-nfs -v nfs-pve01'
ex 'esxcli storage nfs list'
ex 'touch /vmfs/volumes/nfs-pve01/.esxi-write-test && echo "ESXi write to nfs-pve01: OK"'
ls -la $NFS/.esxi-write-test && echo "file visible on the ZFS side: OK"

echo; echo "=== V1: template disk on nfs-pve01 ==="
IMG=/var/lib/vz/template/debian-13-generic-amd64.qcow2   # "generic" (full kernel: pvscsi, vmxnet3); genericcloud lacks them
[ -s $IMG ] || wget -q -O $IMG https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.qcow2
T=$NFS/tmpl-deb13
if [ ! -s $T/tmpl-deb13.vmdk ]; then
  mkdir -p $T
  qemu-img convert -f qcow2 -O vmdk -o subformat=monolithicFlat,adapter_type=lsilogic $IMG $T/tmpl-deb13.vmdk
  # ESXi wants a VMFS-style descriptor for a flat disk
  sed -i -e 's/^createType=.*/createType="vmfs"/' -e 's/^\(RW [0-9]*\) FLAT \("[^"]*"\) 0$/\1 VMFS \2/' $T/tmpl-deb13.vmdk
fi
grep -E '^createType|^RW' $T/tmpl-deb13.vmdk
# cloud-init seed for app02: static IP on VLAN 10 + a tiny HTTP "app" that M1 checks before and after the move
S=$(mktemp -d)
cat > $S/meta-data <<MD
instance-id: app02-esxi
local-hostname: app02
MD
cat > $S/network-config <<NC
version: 2
ethernets:
  app:
    match: {macaddress: "00:50:56:00:01:60"}
    addresses: [$APP_IP/24]
    routes: [{to: default, via: 192.168.110.1}]
    nameservers: {addresses: [168.63.129.16]}
NC
cat > $S/user-data <<'UD'
#cloud-config
write_files:
  - path: /srv/app/index.html
    content: "callops app02 v1: same disk on ESXi and on Proxmox\n"
  - path: /etc/systemd/system/callops-app.service
    content: |
      [Unit]
      Description=CallOps M1 test app
      After=network-online.target
      [Service]
      ExecStart=/usr/bin/python3 -m http.server 8080 --directory /srv/app
      Restart=always
      [Install]
      WantedBy=multi-user.target
runcmd:
  - [systemctl, daemon-reload]
  - [systemctl, enable, --now, callops-app.service]
UD
genisoimage -quiet -V cidata -r -J -o $NFS/app02-seed.iso $S/user-data $S/meta-data $S/network-config; rm -rf $S

DS=/vmfs/volumes/datastore1; ex "test -d $DS" || DS=/vmfs/volumes/nfs-pve01
echo "app02 datastore: $DS"
VMID=$(vmid_of app02)
if [ -z "$VMID" ]; then
  t0=$(date +%s)
  ex "mkdir -p $DS/app02 && vmkfstools -i /vmfs/volumes/nfs-pve01/tmpl-deb13/tmpl-deb13.vmdk $DS/app02/app02.vmdk -d thin" | tail -1
  ex "cat > $DS/app02/app02.vmx" <<VMX
.encoding = "UTF-8"
config.version = "8"
virtualHW.version = "19"
displayName = "app02"
guestOS = "debian12-64"
memSize = "1024"
numvcpus = "1"
firmware = "bios"
scsi0.present = "TRUE"
scsi0.virtualDev = "pvscsi"
scsi0:0.present = "TRUE"
scsi0:0.fileName = "app02.vmdk"
sata0.present = "TRUE"
sata0:0.present = "TRUE"
sata0:0.deviceType = "cdrom-image"
sata0:0.fileName = "/vmfs/volumes/nfs-pve01/app02-seed.iso"
ethernet0.present = "TRUE"
ethernet0.virtualDev = "vmxnet3"
ethernet0.networkName = "VLAN10-App"
ethernet0.addressType = "static"
ethernet0.address = "00:50:56:00:01:60"
VMX
  VMID=$(ex "vim-cmd solo/registervm $DS/app02/app02.vmx")
  echo "deployed app02 (vmid $VMID) from template in $(( $(date +%s) - t0 ))s"
fi
ex "vim-cmd vmsvc/power.getstate $VMID | grep -q 'Powered on' || vim-cmd vmsvc/power.on $VMID"
echo "app02 power: $(ex "vim-cmd vmsvc/power.getstate $VMID | tail -1")"
echo "--- app02 on VLAN 10 <-> gateway 192.168.110.1 (pve01) ---"
wait_ping $APP_IP 300; ping -c3 -W2 $APP_IP | tail -2
echo "app check: $(app_check)"

echo; echo "=== V1: snapshot + revert ==="
ex "vim-cmd vmsvc/snapshot.removeall $VMID >/dev/null; vim-cmd vmsvc/snapshot.create $VMID pre-change 'before change window' 0 0 >/dev/null"
ex "vim-cmd vmsvc/snapshot.get $VMID"
ex "vim-cmd vmsvc/power.off $VMID >/dev/null"
ex "sed -i 's/^memSize = .*/memSize = \"1536\"/' $DS/app02/app02.vmx && vim-cmd vmsvc/reload $VMID"
echo "memory before revert: $(ex "vim-cmd vmsvc/get.config $VMID | grep -m1 memoryMB")"
SID=$(ex "vim-cmd vmsvc/snapshot.get $VMID" | awk -F: '/Snapshot Id/{gsub(/ /,"",$2); print $2; exit}')
ex "vim-cmd vmsvc/snapshot.revert $VMID $SID 0 >/dev/null"
echo "memory after revert:  $(ex "vim-cmd vmsvc/get.config $VMID | grep -m1 memoryMB") (expected 1024)"
ex "vim-cmd vmsvc/power.getstate $VMID | grep -q 'Powered on' || vim-cmd vmsvc/power.on $VMID"
wait_ping $APP_IP 300
echo "app check after revert: $(app_check)"
echo; echo "=== EVIDENCE summary ==="
ex 'vmware -v; vim-cmd vmsvc/getallvms'
ex 'esxcli storage filesystem list'
