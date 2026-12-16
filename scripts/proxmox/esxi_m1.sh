# shellcheck shell=bash source=scripts/proxmox/esxi_common.sh
# Phase 8 (M1), run on pve01: executes docs/mops/MOP-003-esxi-to-proxmox.md for app02.
# Export = ESXi clones app02's current disk onto the NFS datastore (VMDK); import = qm import-from into ZFS.
set -uo pipefail
need_pkgs sshpass
DST=402
wait_esxi 2 || { echo "FAIL: ESXi not reachable"; exit 1; }
VMID=$(vmid_of app02); [ -n "$VMID" ] || { echo "FAIL: app02 not on ESXi (run: bash scripts/esxi_up.sh check)"; exit 1; }
VMX=$(ex "vim-cmd vmsvc/get.filelayout $VMID" | sed -n 's/.*vmPathName = "\[\(.*\)\] \(.*\)",/\1|\2/p' | head -1)
DS=/vmfs/volumes/${VMX%%|*}; VMXF=$DS/${VMX#*|}
qm status $DST >/dev/null 2>&1 && { echo "FAIL (pre-check): VM $DST already exists. Rollback/clean: qm stop $DST; qm destroy $DST"; exit 1; }
echo "=== MOP-003: app02 ESXi -> Proxmox @ $(date) ==="
T0=$(date +%s)
echo "--- P1/P2 pre-checks ---"
echo "app check on ESXi (before): $(app_check)"; BEFORE=$(app_check)
zfs list -o name,avail tank
echo "--- step 1: power off source ---"
ex "vim-cmd vmsvc/power.off $VMID >/dev/null 2>&1; vim-cmd vmsvc/power.getstate $VMID | tail -1"
ex "vim-cmd vmsvc/snapshot.create $VMID pre-migration 'MOP-003 P1' 0 0 >/dev/null && echo 'snapshot pre-migration: created'"
echo "--- step 2: export disk to nfs-pve01 ---"
t=$(date +%s)
CUR=$(ex "grep -i '^scsi0:0.fileName' $VMXF" | cut -d'"' -f2)
ex "rm -rf /vmfs/volumes/nfs-pve01/m1; mkdir -p /vmfs/volumes/nfs-pve01/m1 && vmkfstools -i $(dirname "$VMXF")/$CUR /vmfs/volumes/nfs-pve01/m1/app02.vmdk -d thin" | tail -1
ls -la $NFS/m1/; echo "export took $(( $(date +%s) - t ))s"
echo "--- step 3: import into Proxmox (ZFS) ---"
t=$(date +%s)
qm create $DST --name app02 --memory 1024 --cores 1 --ostype l26 --scsihw virtio-scsi-single --serial0 socket \
  --net0 virtio,bridge=vmbr1,tag=10 >/dev/null
qm set $DST --scsi0 tank:0,import-from=$NFS/m1/app02.vmdk >/dev/null
echo "import took $(( $(date +%s) - t ))s"
echo "--- step 4: NIC + network (vmxnet3 -> virtio; cloud-init drive re-applies the IP to the new NIC) ---"
qm set $DST --ide2 tank:cloudinit --boot order=scsi0 --ciuser callops --ipconfig0 ip=$APP_IP/24,gw=192.168.110.1 --nameserver 168.63.129.16 >/dev/null
qm config $DST | grep -E '^(scsi0|net0|ipconfig0|boot):'
echo "--- step 5: boot + same app check ---"
qm start $DST
wait_ping $APP_IP 150; AFTER=$(app_check)
echo "app check on Proxmox (after): $AFTER"
echo "--- result ---"
echo "window: $(( $(date +%s) - T0 ))s"
if [ -n "$BEFORE" ] && [ "$BEFORE" = "$AFTER" ]; then echo "PASS: app02 runs on Proxmox (VM $DST) and the same app check passes"
else echo "FAIL: app check differs or failed. Rollback: qm stop $DST; qm destroy $DST; then on ESXi: vim-cmd vmsvc/power.on $VMID"; fi
echo "step 6: source app02 stays powered off on ESXi with snapshot pre-migration (keep 48 h, MOP-003)."
