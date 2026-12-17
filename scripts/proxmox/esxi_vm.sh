# V1 remainder, run on pve01 through run-command (scripts/esxi_up.sh vm prepends ESXPW, MODE).
# Standalone ESXi has no vCenter templates, so the "template" is a golden VMDK on the NFS datastore
# (Debian 13 cloud image) and VMs are cloned from it with vmkfstools -i. The VM gets VLAN10-App, a NoCloud
# seed ISO (static 192.168.110.70, a tiny HTTP "app" on :8080 used again by M1), then: ping, snapshot,
# change, revert. The datastore is /tank/nfs on this host, so files are written here directly. Idempotent.
# Output is kept short: run-command (v1) returns only the last 4 KB.
set -uo pipefail
ESXIP=192.168.120.60; DS=/tank/nfs; VMN=m1-app; VMIP=192.168.110.70
IMG=/var/lib/vz/template/debian-13-genericcloud-amd64.qcow2
export SSHPASS="$ESXPW"
esx() { timeout 300 sshpass -e ssh -o ServerAliveInterval=5 -o ServerAliveCountMax=3 -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o LogLevel=ERROR root@$ESXIP "$1" 2>&1; }
waitping() { local t0=$(date +%s); for i in $(seq 1 ${2:-90}); do ping -c1 -W1 $1 >/dev/null 2>&1 && { echo "yes ($(( $(date +%s)-t0 ))s)"; return 0; }; sleep 2; done; echo "no ($(( $(date +%s)-t0 ))s)"; return 1; }

echo "=== V1 ESXi VM from golden image ($(date -Is)) ==="
# a guest inside nested ESXi needs VT-x/AMD-V passed through by pve01's KVM; persist nested=1 for the next boot
for m in kvm_intel kvm_amd; do [ -d /sys/module/$m ] && { echo "pve01 $m nested=$(cat /sys/module/$m/parameters/nested)"; echo "options $m nested=1" > /etc/modprobe.d/kvm-nested.conf; }; done
esx 'esxcli hardware cpu global get | grep -i "HV Support"'

# 1. golden image ("template") on the datastore, converted to an ESXi thin disk once
mkdir -p $DS/golden $DS/$VMN
if [ ! -s $DS/golden/deb13-golden-flat.vmdk ]; then
  qemu-img convert -O vmdk -o subformat=monolithicSparse,adapter_type=lsilogic "$IMG" $DS/golden/deb13-src.vmdk
  esx "vmkfstools -i /vmfs/volumes/pve-nfs/golden/deb13-src.vmdk /vmfs/volumes/pve-nfs/golden/deb13-golden.vmdk -d thin" | tr '\r' '\n' | tail -1
  rm -f $DS/golden/deb13-src.vmdk
fi

# 2. NoCloud seed: static IP on VLAN 10 + the app check service (persists, so M1 can re-test it on Proxmox)
if [ ! -s $DS/$VMN/seed.iso ]; then
  S=$(mktemp -d)
  printf 'instance-id: %s-1\nlocal-hostname: %s\n' $VMN $VMN > $S/meta-data
  cat > $S/network-config <<EOF
version: 2
ethernets:
  nic0:
    match: {name: "en*"}
    addresses: [$VMIP/24]
    routes: [{to: default, via: 192.168.110.1}]
    nameservers: {addresses: [168.63.129.16]}
EOF
  cat > $S/user-data <<'EOF'
#cloud-config
write_files:
  - path: /srv/app/index.html
    content: "callops-app-ok\n"
  - path: /etc/systemd/system/callops-app.service
    content: |
      [Unit]
      Description=CallOps M1 app check
      After=network-online.target
      [Service]
      ExecStart=/usr/bin/python3 -m http.server 8080 -d /srv/app
      Restart=always
      [Install]
      WantedBy=multi-user.target
runcmd:
  - [systemctl, daemon-reload]
  - [systemctl, enable, --now, callops-app.service]
EOF
  genisoimage -quiet -V cidata -J -R -o $DS/$VMN/seed.iso $S/user-data $S/meta-data $S/network-config; rm -rf $S
fi

# 3. clone from the golden disk and register the VM (VLAN10-App port group)
writevmx() { # a hand-written VMX needs PCI/PCIe bridges, or power-on fails with "No PCIe slot available for SCSI0"
  cat > $DS/$VMN/$VMN.vmx <<EOF
.encoding = "UTF-8"
config.version = "8"
virtualHW.version = "21"
displayName = "$VMN"
guestOS = "debian12-64"
memSize = "1024"
numvcpus = "1"
firmware = "bios"
scsi0.present = "TRUE"
scsi0.virtualDev = "pvscsi"
scsi0:0.present = "TRUE"
scsi0:0.fileName = "$VMN.vmdk"
ide1:0.present = "TRUE"
ide1:0.deviceType = "cdrom-image"
ide1:0.fileName = "seed.iso"
ethernet0.present = "TRUE"
ethernet0.virtualDev = "vmxnet3"
ethernet0.networkName = "VLAN10-App"
ethernet0.addressType = "generated"
pciBridge0.present = "TRUE"
pciBridge4.present = "TRUE"
pciBridge4.virtualDev = "pcieRootPort"
pciBridge4.functions = "8"
pciBridge5.present = "TRUE"
pciBridge5.virtualDev = "pcieRootPort"
pciBridge5.functions = "8"
pciBridge6.present = "TRUE"
pciBridge6.virtualDev = "pcieRootPort"
pciBridge6.functions = "8"
pciBridge7.present = "TRUE"
pciBridge7.virtualDev = "pcieRootPort"
pciBridge7.functions = "8"
EOF
}
VID=$(esx 'vim-cmd vmsvc/getallvms' | awk -v n=$VMN '$2==n{print $1}')
if [ -z "$VID" ]; then
  [ -s $DS/$VMN/$VMN-flat.vmdk ] || esx "vmkfstools -i /vmfs/volumes/pve-nfs/golden/deb13-golden.vmdk /vmfs/volumes/pve-nfs/$VMN/$VMN.vmdk -d thin" | tr '\r' '\n' | tail -1
  writevmx; esx "vim-cmd solo/registervm /vmfs/volumes/pve-nfs/$VMN/$VMN.vmx" >/dev/null
  VID=$(esx 'vim-cmd vmsvc/getallvms' | awk -v n=$VMN '$2==n{print $1}')
elif esx "vim-cmd vmsvc/power.getstate $VID" | grep -q 'Powered off'; then   # refresh the config of a stopped VM
  esx "vim-cmd vmsvc/snapshot.removeall $VID" >/dev/null; writevmx; esx "vim-cmd vmsvc/reload $VID" >/dev/null
fi
echo "VM $VMN id=$VID on ESXi, disk cloned from golden/deb13-golden.vmdk"
esx "vim-cmd vmsvc/power.getstate $VID" | grep -q 'Powered on' || esx "vim-cmd vmsvc/power.on $VID" | tail -2
echo "VM (VLAN 10, $VMIP) answers ping: $(waitping $VMIP 120)"
echo "app check: $(curl -s -m 5 http://$VMIP:8080/ || echo none)"

# 4. snapshot + change + revert
esx "vim-cmd vmsvc/snapshot.removeall $VID" >/dev/null
esx "vim-cmd vmsvc/snapshot.create $VID pre-change 'before change window' 1 0" | tail -1
esx "vim-cmd vmsvc/device.connection $VID 4000 false" >/dev/null 2>&1   # the change: disconnect the NIC (key 4000)
sleep 3; echo "after change (NIC disconnected), ping: $(ping -c2 -W1 $VMIP >/dev/null && echo yes || echo no)"
SID=$(esx "vim-cmd vmsvc/snapshot.get $VID" | awk -F': ' '/Snapshot Id/{print $2; exit}')
esx "vim-cmd vmsvc/snapshot.revert $VID $SID 0" | tail -1
echo "after revert to pre-change (memory snapshot), ping: $(waitping $VMIP 60)"
esx "vim-cmd vmsvc/snapshot.get $VID" | grep -E 'Snapshot Name|Snapshot Created'
