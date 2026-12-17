# M3 body, run on pve01 through run-command; scripts/m3_migrate.sh prepends S3URL (presigned PUT) and
# SASURL (managed-disk upload SAS). Exports the DC VM m1-app (Proxmox VM 501) as
#   AWS:   stream-optimized VMDK -> one HTTPS PUT to the import bucket
#   Azure: fixed VHD (size + 512-byte footer) -> page-blob PUTs of the non-zero 4 MiB ranges only
set -uo pipefail
ID=501; SRC=/dev/zvol/tank/vm-$ID-disk-0; W=/var/tmp/m3; mkdir -p $W
qm status $ID | grep -q stopped || { qm shutdown $ID --timeout 60 || qm stop $ID; }   # consistent disk
echo "=== M3 export of VM $ID ($(date -Is)) ==="
qemu-img convert -O vmdk -o subformat=streamOptimized $SRC $W/m1-app.vmdk
qemu-img convert -O vpc -o subformat=fixed,force_size=on $SRC $W/m1-app.vhd
ls -l $W | awk 'NR>1{print "  ", $5, $9}'
if [ -n "${S3URL:-}" ]; then
  t0=$(date +%s); code=$(curl -s -o /dev/null -w '%{http_code}' -T $W/m1-app.vmdk "$S3URL")
  echo "AWS: VMDK PUT to S3 -> HTTP $code in $(( $(date +%s)-t0 ))s"
fi
if [ -n "${SASURL:-}" ]; then
  t0=$(date +%s)
  python3 - "$W/m1-app.vhd" "$SASURL" <<'PY'
import sys, urllib.request
path, url = sys.argv[1], sys.argv[2]
CH = 4 * 1024 * 1024; sent = 0; off = 0
with open(path, 'rb') as f:
    while True:
        buf = f.read(CH)
        if not buf: break
        if buf.count(0) != len(buf):                      # sparse upload: skip all-zero ranges
            if len(buf) % 512: buf += b'\0' * (512 - len(buf) % 512)
            req = urllib.request.Request(url + '&comp=page', data=buf, method='PUT', headers={
                'x-ms-page-write': 'update', 'x-ms-range': f'bytes={off}-{off+len(buf)-1}',
                'x-ms-version': '2021-08-06', 'Content-Length': str(len(buf))})
            urllib.request.urlopen(req).read(); sent += len(buf)
        off += len(buf)
print(f"Azure: {sent//2**20} MiB of {off//2**20} MiB sent as page ranges (zero ranges skipped)")
PY
  echo "Azure: VHD upload done in $(( $(date +%s)-t0 ))s"
fi
rm -rf $W
