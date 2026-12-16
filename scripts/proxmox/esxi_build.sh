# shellcheck shell=bash source=scripts/proxmox/esxi_common.sh
# Phase 5 (V1) build, run on pve01: kickstart copy of the staged ESXi 8 ISO, then VM 401 esxi01 boots it.
# Unattended install (~15-30 min nested); then: bash scripts/esxi_up.sh check
set -euo pipefail
ISO=/var/lib/vz/template/iso/VMware-VMvisor-Installer-8.0U3e-24677879.x86_64.iso
KSISO=/var/lib/vz/template/iso/esxi01-ks.iso
[ -s "$ISO" ] || { echo "FAIL: $ISO missing (run scripts/stage_images.sh)"; exit 1; }
[ -e /dev/kvm ] || { echo "FAIL: no /dev/kvm on pve01; ESXi needs hardware virtualization"; exit 1; }
nested=$(cat /sys/module/kvm_intel/parameters/nested /sys/module/kvm_amd/parameters/nested 2>/dev/null || true)
case "$nested" in *Y*|*1*) ;; *) echo "WARN: KVM nested virtualization is off on pve01: ESXi installs but cannot power on app02."
  echo "      Fix with no VMs running: echo 'options kvm_intel nested=1' > /etc/modprobe.d/kvm-nested.conf; modprobe -r kvm_intel; modprobe kvm_intel";; esac
need_pkgs genisoimage sshpass

if ! qm status $ESXI_ID >/dev/null 2>&1; then
  W=$(mktemp -d); M=$(mktemp -d)
  mount -o loop,ro "$ISO" "$M"; cp -a "$M"/. "$W"/; umount "$M"; rmdir "$M"; chmod -R u+w "$W"
  HASH=$(openssl passwd -6 "$NXPW")      # root password goes into the ISO only as a SHA-512 crypt hash
  cat > "$W/KS.CFG" <<KS
vmaccepteula
install --firstdisk --overwritevmfs --ignoreprereqwarnings --ignoreprereqerrors
rootpw --iscrypted $HASH
network --bootproto=static --device=vmnic0 --ip=$ESXI --netmask=255.255.255.0 --gateway=192.168.120.1 --nameserver=168.63.129.16 --hostname=esxi01.callops.lab --vlanid=20
reboot

%firstboot --interpreter=busybox
vim-cmd hostsvc/enable_ssh
vim-cmd hostsvc/start_ssh
esxcli system settings advanced set -o /UserVars/SuppressShellWarning -i 1
esxcli network vswitch standard portgroup add -p VLAN10-App -v vSwitch0
esxcli network vswitch standard portgroup set -p VLAN10-App --vlan-id 10
esxcli network vswitch standard portgroup add -p VLAN20-Mgmt -v vSwitch0
esxcli network vswitch standard portgroup set -p VLAN20-Mgmt --vlan-id 20
KS
  # boot straight into the kickstart (BIOS and UEFI boot configs); systemMediaSize=min leaves room for datastore1
  for f in $(find "$W" -maxdepth 1 -iname boot.cfg) $(find "$W" -ipath "$W/efi/boot/boot.cfg"); do
    sed -i 's#^kernelopt=.*#kernelopt=cdromBoot runweasel ks=cdrom:/KS.CFG systemMediaSize=min#' "$f"; done
  BIN=$(cd "$W" && find . -maxdepth 1 -iname isolinux.bin | sed 's#^\./##'); CAT=$(cd "$W" && find . -maxdepth 1 -iname boot.cat | sed 's#^\./##')
  EFI=$(cd "$W" && find . -maxdepth 1 -iname efiboot.img | sed 's#^\./##')
  genisoimage -quiet -relaxed-filenames -J -R -o "$KSISO" -b "$BIN" -c "$CAT" -no-emul-boot -boot-load-size 4 -boot-info-table \
    -eltorito-alt-boot -e "$EFI" -no-emul-boot "$W"
  rm -rf "$W"
  # vmxnet3 + SATA are drivers ESXi 8 ships; no tag on net0 = trunk of every VLAN on vmbr1 (ESXi tags VLAN 10/20 itself)
  qm create $ESXI_ID --name esxi01 --memory 12288 --cores 4 --cpu host --machine q35 --bios ovmf --ostype other \
    --efidisk0 tank:1,efitype=4m,pre-enrolled-keys=0 --sata0 tank:64,ssd=1 --net0 vmxnet3,bridge=vmbr1 \
    --ide2 local:iso/esxi01-ks.iso,media=cdrom --boot 'order=sata0;ide2' >/dev/null
fi
[[ $(qm status $ESXI_ID) == *running* ]] || qm start $ESXI_ID

echo "=== EVIDENCE esxi build ==="
echo "nested KVM on pve01: ${nested:-unknown}"
qm config $ESXI_ID | grep -E '^(name|memory|cores|cpu|bios|sata0|net0|ide2|boot):'
qm status $ESXI_ID
free -g | head -2
echo "Unattended install running (~15-30 min). Then: bash scripts/esxi_up.sh check"
