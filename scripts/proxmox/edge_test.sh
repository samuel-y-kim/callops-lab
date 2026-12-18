# N7/C4/F3 tests, run on pve01 by `bash scripts/edge_up.sh test`. Prepended: NXPW, AZ_APP, AWS_APP (private IPs).
# The fabric hosts have no SSH, so each gets a cloud-init vendor snippet that runs the tests at boot and
# prints them to its serial console: h2 = VLAN 10 (app zone), h3 = VLAN 20 (mgmt zone).
set -u
mkdir -p /var/lib/vz/snippets
mk() { # $1 name, $2 test lines
  cat > /var/lib/vz/snippets/edgetest-$1.yml <<EOF
#cloud-config
runcmd:
  - [ bash, -c, 'sleep 15; { echo EDGETEST-BEGIN $1; $2 echo EDGETEST-END $1; } > /dev/ttyS0 2>&1' ]
EOF
  printf 'instance-id: et-%s-%s\nlocal-hostname: %s\n' "$1" "$(date +%s)" "$1" > /var/lib/vz/snippets/edgetest-$1-meta.yml; }
trc() { echo "echo \"## trace $1\"; for t in 1 2 3 4 5 6 7 8; do r=\$(ping -n -c1 -W2 -t \$t $1 | grep -oE \"(From [0-9.]+|bytes from [0-9.]+)\" | head -1); echo \"  hop \$t: \${r:-*}\"; case \$r in bytes*) break;; esac; done;"; }
app() { echo "echo \"## app $1:8000\"; timeout 6 bash -c \"exec 3<>/dev/tcp/$1/8000; printf \\\"GET /health HTTP/1.0\\\\r\\\\n\\\\r\\\\n\\\" >&3; head -1 <&3\" && echo \"  RESULT app $1 OPEN\" || echo \"  RESULT app $1 BLOCKED\";"; }
tcp() { echo "echo \"## tcp $1:$2\"; timeout 5 bash -c \"exec 3<>/dev/tcp/$1/$2\" && echo \"  RESULT tcp $1:$2 OPEN\" || echo \"  RESULT tcp $1:$2 BLOCKED\";"; }
png() { echo "echo \"## ping $1\"; ping -n -c3 -W2 $1 | tail -2;"; }
T2="$(trc $AZ_APP) $(png $AZ_APP) $(app $AZ_APP) $(tcp $AZ_APP 22)"
[ -n "$AWS_APP" ] && [ "$AWS_APP" != None ] && T2="$T2 $(trc $AWS_APP) $(png $AWS_APP) $(app $AWS_APP)"
T3="$(png $AZ_APP) $(app $AZ_APP) $(trc 172.16.10.12) $(png 172.16.10.12) $(tcp 172.16.10.12 22)"
# F3 east-west: App (h2) -> Mgmt (h3) must cross edge1: ping allowed, SSH denied + logged; Mgmt -> App SSH allowed
T2="$T2 $(trc 172.16.20.13) $(png 172.16.20.13) $(tcp 172.16.20.13 22)"
mk h2 "$T2"; mk h3 "$T3"
E() { timeout 30 ssh -i /root/.ssh/id_rsa -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o LogLevel=ERROR callops@192.168.120.30 "$1" 2>&1; }
E 'sudo nft reset counters >/dev/null; sudo journalctl --rotate >/dev/null 2>&1; true'
echo "=== EDGE TEST ($(date -Is)) Azure app $AZ_APP, AWS app ${AWS_APP:-none} ==="
for h in "312 h2" "313 h3"; do
  set -- $h; id=$1; n=$2
  qm set $id --serial0 socket --cicustom vendor=local:snippets/edgetest-$n.yml,meta=local:snippets/edgetest-$n-meta.yml >/dev/null
  qm stop $id >/dev/null 2>&1; qm start $id
  S=/var/run/qemu-server/$id.serial0; for i in $(seq 1 20); do [ -S $S ] && break; sleep 1; done
  timeout 300 socat -u UNIX-CONNECT:$S - 2>/dev/null | tr -d '\r' > /tmp/et-$n.txt &
  P=$!
  for i in $(seq 1 55); do grep -q "EDGETEST-END $n" /tmp/et-$n.txt && break; sleep 5; done
  kill $P 2>/dev/null
  sed -n "/EDGETEST-BEGIN $n/,/EDGETEST-END $n/p" /tmp/et-$n.txt | grep -vE '^\s*$|rtt min' | sed "s/^/[$n] /"
  qm set $id --delete cicustom >/dev/null
done
echo "## edge1 nftables counters"; E 'sudo nft list counters' | grep -E 'counter|packets' | paste - - | awk '{print "  "$2, $6, $7}'
echo "## edge1 deny log (last 6)"; E 'sudo journalctl -k --no-pager | grep EDGE-DENY | tail -6' | sed -E 's/.*EDGE-DENY/  EDGE-DENY/; s/ (MACSRC|MACDST|MACPROTO|TOS|PREC|ID|LEN|TTL|RES|WINDOW|URGP)=[^ ]*//g'
