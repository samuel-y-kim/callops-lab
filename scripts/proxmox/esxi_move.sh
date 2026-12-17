# M1: move the ESXi VM m1-app to Proxmox (run on pve01; scripts/esxi_up.sh move prepends ESXPW, MODE).
# Cold migration: app check on ESXi -> clean shutdown -> unregister -> import the VMDK from the shared NFS
# datastore (/tank/nfs, it lives on this host) -> new VM 501 on vmbr1 VLAN 10 with the same IP -> same app check.
# Same steps as an OVF export + qm importovf, without copying the disk over the network twice.
set -uo pipefail
ESXIP=192.168.120.60; DS=/tank/nfs; VMN=m1-app; VMIP=192.168.110.70; ID=501
export SSHPASS="$ESXPW"
esx() { timeout 300 sshpass -e ssh -o ServerAliveInterval=5 -o ServerAliveCountMax=3 -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o LogLevel=ERROR root@$ESXIP "$1" 2>&1; }
check() { curl -s -m 5 http://$VMIP:8080/ || echo none; }
T0=$(date +%s)
echo "=== M1 ESXi -> Proxmox move ($(date -Is)) ==="
if qm status $ID >/dev/null 2>&1; then echo "VM $ID already exists (moved earlier)"
  qm config $ID | grep -q '^boot: order=scsi0' || { qm set $ID --boot order=scsi0 >/dev/null; qm stop $ID >/dev/null 2>&1; }
  qm status $ID | grep -q running || qm start $ID
else
  VID=$(esx 'vim-cmd vmsvc/getallvms' | awk -v n=$VMN '$2==n{print $1}')
  [ -n "$VID" ] || { echo "FAIL: $VMN not on ESXi (run: bash scripts/esxi_up.sh vm)"; exit 1; }
  echo "before (ESXi vmid $VID): app check = $(check)"
  esx "vim-cmd vmsvc/snapshot.removeall $VID" >/dev/null          # consolidate so one flat disk remains
  esx "vim-cmd vmsvc/power.shutdown $VID" >/dev/null 2>&1 || true
  for i in $(seq 1 30); do esx "vim-cmd vmsvc/power.getstate $VID" | grep -q 'Powered off' && break; sleep 2; done
  esx "vim-cmd vmsvc/power.getstate $VID" | grep -q 'Powered off' || esx "vim-cmd vmsvc/power.off $VID" >/dev/null
  esx "vim-cmd vmsvc/unregister $VID" >/dev/null; echo "ESXi: shut down + unregistered after $(( $(date +%s)-T0 ))s"
  qm create $ID --name $VMN --memory 1024 --cores 1 --ostype l26 --scsihw virtio-scsi-single \
    --net0 virtio,bridge=vmbr1,tag=10 --serial0 socket >/dev/null
  qm disk import $ID $DS/$VMN/$VMN.vmdk tank --format raw 2>&1 | tail -1
  cp $DS/$VMN/seed.iso /var/lib/vz/template/iso/m1-seed.iso   # same NoCloud seed: same instance-id, no re-init
  qm set $ID --scsi0 tank:vm-$ID-disk-0 --ide2 local:iso/m1-seed.iso,media=cdrom >/dev/null
  qm set $ID --boot order=scsi0 >/dev/null   # separate call: in one call with --scsi0 the boot order was not applied (net0;ide2)
  qm start $ID
fi
T1=$(date +%s); up=no
for i in $(seq 1 90); do [ "$(check)" = callops-app-ok ] && { up=yes; break; }; sleep 2; done
echo "after (Proxmox VM $ID, virtio NIC on vmbr1 VLAN 10): app check = $(check) (ok: $up, $(( $(date +%s)-T1 ))s after start)"
echo "total move window: $(( $(date +%s)-T0 ))s"
qm config $ID | grep -E '^(name|net0|scsi0)'
