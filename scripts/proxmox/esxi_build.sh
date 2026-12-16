# V1/S3 body, run on pve01 through run-command. scripts/esxi_up.sh prepends ESXPW (root password) and MODE.
# build: unattended ESXi 8 install (kickstart on a remastered ISO) as nested VM 401 on VLAN 20 (mgmt) with a
#        VLAN 10/20 trunk, and a ZFS-backed NFS export for it. check: evidence over SSH. Idempotent.
set -uo pipefail
ISO=/var/lib/vz/template/iso/VMware-VMvisor-Installer-8.0U3e-24677879.x86_64.iso
KSISO=/var/lib/vz/template/iso/esxi8-ks.iso
ESXIP=192.168.120.60; GW=192.168.120.1; ID=401
SSH="timeout 60 sshpass -e ssh -o ServerAliveInterval=5 -o ServerAliveCountMax=3 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 root@$ESXIP"
export SSHPASS="$ESXPW"

if [ "$MODE" = build ]; then
  [ -s "$ISO" ] || { echo "FAIL: $ISO missing"; exit 1; }
  for p in genisoimage sshpass nfs-kernel-server; do dpkg -s $p >/dev/null 2>&1 || apt-get -y -q install $p >/dev/null 2>&1; done
  # NFS datastore for ESXi (S3): ZFS dataset exported to the mgmt VLAN only
  zfs list tank/nfs >/dev/null 2>&1 || zfs create tank/nfs
  grep -q '^/tank/nfs ' /etc/exports || echo '/tank/nfs 192.168.120.0/24(rw,no_root_squash,sync,no_subtree_check)' >> /etc/exports
  exportfs -ra; systemctl enable --now nfs-server >/dev/null 2>&1
  [ "$(stat -c %s "$KSISO" 2>/dev/null || echo 0)" -gt 100000000 ] || rm -f "$KSISO"
  if [ ! -s "$KSISO" ]; then
    W=$(mktemp -d); mkdir -p $W/mnt $W/iso; mount -o loop,ro "$ISO" $W/mnt; cp -a $W/mnt/. $W/iso/; umount $W/mnt; chmod -R u+w $W/iso
    cat > $W/iso/KS.CFG <<EOF
vmaccepteula
rootpw $ESXPW
install --firstdisk --overwritevmfs
network --bootproto=static --ip=$ESXIP --netmask=255.255.255.0 --gateway=$GW --nameserver=168.63.129.16 --hostname=esxi01.callops.lab --vlanid=20
reboot
%firstboot --interpreter=busybox
vim-cmd hostsvc/enable_ssh
vim-cmd hostsvc/start_ssh
esxcli network vswitch standard portgroup add -p VLAN10-App -v vSwitch0
esxcli network vswitch standard portgroup set -p VLAN10-App -v 10
esxcli network vswitch standard portgroup add -p VLAN20-Mgmt -v vSwitch0
esxcli network vswitch standard portgroup set -p VLAN20-Mgmt -v 20
esxcli storage nfs add -H $GW -s /tank/nfs -v pve-nfs
EOF
    # a loop-mounted ISO-9660 shows lower-case names (boot.cfg, isolinux.bin); match either case
    find $W/iso -iname boot.cfg -exec sed -i 's#^kernelopt=.*#kernelopt=ks=cdrom:/KS.CFG allowLegacyCPU=true#' {} +
    cd $W/iso; BIN=$(ls | grep -ix isolinux.bin); CAT=$(ls | grep -ix boot.cat); EFI=$(ls | grep -ix efiboot.img); cd /
    genisoimage -quiet -relaxed-filenames -J -R -o "$KSISO" -b $BIN -c $CAT -no-emul-boot -boot-load-size 4 \
      -boot-info-table -eltorito-alt-boot -e $EFI -no-emul-boot $W/iso
    rm -rf $W
    [ "$(stat -c %s "$KSISO" 2>/dev/null || echo 0)" -gt 100000000 ] || { echo "FAIL: remastered ISO too small"; rm -f "$KSISO"; exit 1; }
    REBUILD=1
  fi
  # the ESXi 8 installer finds no disk on QEMU's pvscsi ("install --firstdisk specified, but no suitable disk was found",
  # console 2026-12-16 17:40); a VM still built that way is rebuilt with a SATA (AHCI) disk
  qm config $ID 2>/dev/null | grep -q '^scsi0:' && REBUILD=1
  if [ "${REBUILD:-0}" = 1 ] && qm status $ID >/dev/null 2>&1; then   # VM was booted from an older ISO: start over
    qm stop $ID >/dev/null 2>&1; qm destroy $ID --purge 1 >/dev/null
  fi
  if ! qm status $ID >/dev/null 2>&1; then
    # nested ESXi: host CPU, vmxnet3 trunk (untagged = PVID 1, mgmt on tagged VLAN 20), SATA disk, SeaBIOS
    qm create $ID --name esxi01 --memory 8192 --cores 4 --cpu host --ostype other \
      --sata0 tank:40 --ide2 local:iso/esxi8-ks.iso,media=cdrom --boot 'order=sata0;ide2' \
      --net0 vmxnet3,bridge=vmbr1,trunks='10;20' --serial0 socket >/dev/null
  fi
  qm status $ID | grep -q running || qm start $ID
  echo "=== EVIDENCE esxi build ==="; qm config $ID | grep -E '^(name|memory|cores|cpu|net0|sata0|ide2)'
  exportfs -v; free -g | head -2
  echo "Unattended install + reboot takes ~10-15 min. Then: bash scripts/esxi_up.sh check"
else
  echo "=== EVIDENCE esxi check ($(date -Is)) ==="
  ping -c2 -W2 $ESXIP | tail -2
  $SSH 'vmware -vl; esxcli system hostname get; esxcli network ip interface ipv4 get; esxcli network vswitch standard portgroup list; esxcli storage filesystem list; esxcli storage nfs list' 2>&1 | grep -v '^Warning: Permanently'
fi
