#!/usr/bin/env bash
# Phase 7 tests (F1 F2 F3 F4 C4 N8 Z3 K2): traffic from DCHOST01 (DC subnet) through the FortiGate to AWS and through
# FortiGate -> IPsec -> Palo Alto to the Azure app; AV with EICAR on both firewalls; App-ID; deny-by-default; firewall
# state (tunnels, BGP, logs); external nmap of the firewall public IPs.
# Evidence: evidence/F1/fw-test-<time>.txt (+ copies referenced from the matrix)
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/tfout.sh
RG=callops-rg-eastus
mkdir -p evidence/F1; OUT=evidence/F1/fw-test-$(date +%Y%m%d-%H%M%S).txt
exec > >(tee "$OUT") 2>&1
echo "=== phase 7 firewall tests @ $(date) ==="
FGT=$(tfout firewalls fgt_public_ip); PAM=$(tfout firewalls pa_mgmt_ip); PAU=$(tfout firewalls pa_untrust_ip)
AWSID=$(aws ec2 describe-instances --no-cli-pager --filters Name=tag:Name,Values=callops-app Name=instance-state-name,Values=running --query 'Reservations[0].Instances[0].InstanceId' --output text)
AWSIP=$(aws ec2 describe-instances --no-cli-pager --instance-ids $AWSID --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)
AZIP=$(az vm show -d -g $RG -n callops-vm --query privateIps -o tsv)
echo "FortiGate $FGT | Palo Alto mgmt $PAM untrust $PAU | AWS app $AWSID $AWSIP | Azure app $AZIP"
EICAR_B64=WDVPIVAlQEFQWzRcUFpYNTQoUF4pN0NDKTd9JEVJQ0FSLVNUQU5EQVJELUFOVElWSVJVUy1URVNULUZJTEUhJEgrSCo=
SRV="mkdir -p /tmp/fwt && cd /tmp/fwt && echo $EICAR_B64 | base64 -d > eicar.com && echo clean-test-file > clean.txt && (systemctl stop fwtest 2>/dev/null; systemd-run --unit fwtest python3 -m http.server 8081 --directory /tmp/fwt) && sleep 2 && ss -ltn | grep 8081"

echo "--- test servers on :8081 (clean.txt + EICAR test file) ---"
printf '{"commands":["%s"]}' "$SRV" > /tmp/fwt-ssm.json
CID=$(aws ssm send-command --no-cli-pager --instance-ids $AWSID --document-name AWS-RunShellScript --parameters file:///tmp/fwt-ssm.json --query Command.CommandId --output text)
az vm run-command invoke -g $RG -n callops-vm --command-id RunShellScript --scripts "$SRV" --query "value[0].message" -o tsv | grep 8081
sleep 10; echo "AWS: $(aws ssm get-command-invocation --no-cli-pager --command-id $CID --instance-id $AWSID --query StandardOutputContent --output text | grep 8081)"

cat > /tmp/fwt.ps1 <<EOF
\$aws='$AWSIP'; \$az='$AZIP'
function web(\$u){ try { \$r=Invoke-WebRequest \$u -UseBasicParsing -TimeoutSec 10; "  \$u -> HTTP \$(\$r.StatusCode), \$(\$r.RawContentLength) bytes: \$(\$r.Content.Substring(0,[Math]::Min(50,\$r.Content.Length)) -replace '\s+',' ')" } catch { "  \$u -> NO FILE: \$(\$_.Exception.Message -replace '\s+',' ')" } }
function tcp(\$h,\$p){ \$c=New-Object Net.Sockets.TcpClient; \$t=\$c.ConnectAsync(\$h,\$p); if(\$t.Wait(5000) -and \$c.Connected){"  tcp \${h}:\$p CONNECTED"}else{"  tcp \${h}:\$p BLOCKED (no handshake in 5 s)"}; \$c.Close() }
function banner(\$h,\$p){ try { \$c=New-Object Net.Sockets.TcpClient; \$c.Connect(\$h,\$p); \$s=\$c.GetStream(); \$s.ReadTimeout=8000; \$b=[Text.Encoding]::ASCII.GetBytes("SSH-2.0-OpenSSH_9.6\`r\`n\`r\`n"); \$s.Write(\$b,0,\$b.Length); \$buf=New-Object byte[] 120; \$n=\$s.Read(\$buf,0,120); if(\$n -gt 0){"  non-HTTP bytes to \${h}:\$p -> server answered: \$([Text.Encoding]::ASCII.GetString(\$buf,0,\$n).Split("\`n")[0])"}else{"  non-HTTP bytes to \${h}:\$p -> connection closed, no answer"}; \$c.Close() } catch { "  non-HTTP bytes to \${h}:\$p -> NO ANSWER (reset/dropped): \$(\$_.Exception.InnerException.Message)" } }
"T1 DC -> AWS through FortiGate IPsec (expect ping + app OK)"; ping.exe -n 4 \$aws | Select-String 'Reply|Lost|Average'
web "http://\${aws}:8000/health"
"T2 DC -> AWS: FortiGate antivirus (expect clean OK, EICAR blocked)"; web "http://\${aws}:8081/clean.txt"; web "http://\${aws}:8081/eicar.com"
"T3 DC -> AWS: deny-by-default, only ping/8000/8081 allowed (expect 22, 3389, 443 blocked)"; tcp \$aws 22; tcp \$aws 3389; tcp \$aws 443
"T4 DC -> Azure app through FortiGate -> IPsec -> Palo Alto (expect ping + app OK)"; ping.exe -n 4 \$az | Select-String 'Reply|Lost|Average'
web "http://\${az}:8000/health"
"T5 DC -> Azure app: Palo Alto threat prevention (expect clean OK, EICAR blocked)"; web "http://\${az}:8081/clean.txt"; web "http://\${az}:8081/eicar.com"
"T6 DC -> Azure app: Palo Alto App-ID (port 8000 allowed only for web-browsing; non-HTTP bytes on 8000 must be cut, ssh port blocked)"
banner \$aws 8000
banner \$az 8000
tcp \$az 22
"T7 path"; tracert -d -h 6 -w 800 \$az | Select-String '^\s+\d'
EOF
echo "--- tests from DCHOST01 (10.30.5.10, DC subnet) ---"
az vm run-command invoke -g $RG -n callops-dchost --command-id RunPowerShellScript --scripts @/tmp/fwt.ps1 --query "value[0].message" -o tsv

fgt() { ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR callops-cli@$FGT; }
echo "--- FortiGate state + logs ---"
fgt <<'EOF'
get system status
get vpn ipsec tunnel summary
get router info bgp summary
get router info routing-table bgp
show firewall policy
execute log filter reset
execute log filter category 2
execute log display
execute log filter reset
execute log filter category 0
execute log filter field action deny
execute log display
EOF
echo "--- Palo Alto state + logs ---"
python3 scripts/pa_show.py "$PAM" paadmin "$(tfout firewalls fw_password)"
echo "--- external nmap of the firewall public IPs (from the admin IP: 22/443 expected open there only) ---"
for ip in $FGT $PAU $PAM; do nmap -Pn -sT --top-ports 200 -T4 $ip 2>/dev/null | grep -E 'report|open|filtered ports|closed ports'; done
nmap -Pn -sU -p 500,4500 $FGT $PAU 2>/dev/null | grep -E 'report|udp'
echo "--- stop test servers ---"
aws ssm send-command --no-cli-pager --instance-ids $AWSID --document-name AWS-RunShellScript --parameters 'commands=["systemctl stop fwtest; rm -rf /tmp/fwt"]' --query Command.Status --output text
az vm run-command invoke -g $RG -n callops-vm --command-id RunShellScript --scripts "systemctl stop fwtest; rm -rf /tmp/fwt; echo stopped" --query "value[0].message" -o tsv | grep stopped
echo "Saved: $OUT"
