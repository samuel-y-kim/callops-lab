# shellcheck shell=bash disable=SC2034
# Shared by esxi_build/check/m1.sh (run on pve01; scripts/esxi_up.sh prepends NXPW = Proxmox root password,
# which is also the ESXi root password).
ESXI=192.168.120.31          # vmk0 on VLAN 20 (vmbr1.20 = 192.168.120.1 on pve01)
ESXI_ID=401                  # Proxmox VMID of esxi01
APP_IP=192.168.110.60        # app02 on VLAN 10 (gateway 192.168.110.1 = pve01)
NFS=/tank/esxi-nfs           # ZFS dataset exported to ESXi as datastore nfs-pve01 (S3)
export DEBIAN_FRONTEND=noninteractive
need_pkgs() { local p need=""; for p in "$@"; do dpkg -s "$p" >/dev/null 2>&1 || need+=" $p"; done
  [ -z "$need" ] && return 0
  # shellcheck disable=SC2086
  { apt-get -q update && apt-get -y -q install $need; } >/var/log/esxi-apt.log 2>&1 || { echo "FAIL: apt install$need (see /var/log/esxi-apt.log)"; exit 1; }; }
ex() { sshpass -p "$NXPW" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 -o LogLevel=ERROR "root@$ESXI" "$@"; }
wait_esxi() { local i; for i in $(seq 1 "${1:-1}"); do ex 'vmware -v' 2>/dev/null && return 0; sleep 30; done; return 1; }
wait_ping() { local _ t0; t0=$(date +%s); for _ in $(seq 1 "$2"); do ping -c1 -W1 "$1" >/dev/null 2>&1 && { echo "$1 answers ping after $(( $(date +%s) - t0 ))s"; return 0; }; sleep 2; done
  echo "$1 does NOT answer ping after $(( $(date +%s) - t0 ))s"; return 1; }
app_check() { curl -s -m 5 "http://$APP_IP:8080/" || echo "(no answer from http://$APP_IP:8080/)"; }
vmid_of() { ex 'vim-cmd vmsvc/getallvms' | awk -v n="$1" '$2==n{print $1}'; }
