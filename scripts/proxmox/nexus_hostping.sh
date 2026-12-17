# N5 last test, run on pve01 by `bash scripts/nexus_up.sh hostping`: host-to-host across the VXLAN fabric.
# The test hosts have no guest agent or SSH key, so h1 (VM 311, leaf1 VLAN 10) gets a cloud-init vendor
# snippet that pings h2 (leaf2, same VLAN 10 -> L2 over VNI 10010) and h3 (leaf2, VLAN 20 -> routed over
# L3 VNI 50999) at boot and prints the result to its serial console, which is read here.
set -u
pvesm set local --content iso,vztmpl,backup,snippets >/dev/null 2>&1
mkdir -p /var/lib/vz/snippets
cat > /var/lib/vz/snippets/n5-hostping.yml <<'EOF'
#cloud-config
runcmd:
  - [ sh, -c, 'sleep 20; for t in 172.16.10.12 172.16.20.13; do echo "N5PING-BEGIN $t" >/dev/ttyS0; ping -c 5 -W 2 $t >/dev/ttyS0 2>&1; echo "N5PING-END $t rc=$?" >/dev/ttyS0; done; ip neigh >/dev/ttyS0' ]
EOF
echo "=== N5 host-to-host ping ($(date -Is)) ==="
for id in 201 202 211 212 311 312 313; do printf '%s %s; ' $id "$(qm status $id 2>/dev/null | awk '{print $2}')"; done; echo
# the switches need ~15 min after a pve01 start before the fabric forwards
for i in $(seq 1 40); do
  timeout 20 sshpass -p "$NXPW" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o LogLevel=ERROR admin@192.168.120.21 "show nve peers" 2>/dev/null | grep -q Up && { echo "fabric up (leaf1 nve peers Up) after $((i*30))s"; break; }
  sleep 30
done
qm set 311 --cicustom vendor=local:snippets/n5-hostping.yml >/dev/null
qm stop 311 >/dev/null 2>&1; qm start 311
S=/var/run/qemu-server/311.serial0
for i in $(seq 1 20); do [ -S $S ] && break; sleep 1; done
timeout 240 socat -u UNIX-CONNECT:$S - 2>/dev/null | tr -d '\r' > /tmp/h1-serial.txt &
SP=$!
for i in $(seq 1 48); do grep -q 'N5PING-END 172.16.20.13' /tmp/h1-serial.txt && break; sleep 5; done
kill $SP 2>/dev/null
sed -n '/N5PING-BEGIN/,$p' /tmp/h1-serial.txt | grep -vE '^\s*$' | head -40
grep -q 'N5PING-END 172.16.10.12 rc=0' /tmp/h1-serial.txt && echo "PASS: h1 (leaf1) -> h2 (leaf2) same VLAN 10 over VXLAN" || echo "FAIL/none: h1 -> h2"
grep -q 'N5PING-END 172.16.20.13 rc=0' /tmp/h1-serial.txt && echo "PASS: h1 (leaf1 VLAN 10) -> h3 (leaf2 VLAN 20) routed over L3 VNI" || echo "FAIL/none: h1 -> h3"
qm set 311 --delete cicustom >/dev/null
