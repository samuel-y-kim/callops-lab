# Phase 5 step 5 (S1, V3): ICMP allowed by GPO (lab networks only), gpresult on the member server,
# host -> SRV01 ping, DNS hygiene (drop the unused untagged host vNIC and its 169.254 record). Idempotent.
param([string]$pw)
$ErrorActionPreference = 'Stop'
$name = 'SRV01'; $dom = 'callops.lab'
$cred = New-Object pscredential('CALLOPS\callopsadmin', (ConvertTo-SecureString $pw -AsPlainText -Force))

$sw = 'CallOps-Internal'
if (Get-VMNetworkAdapter -ManagementOS -Name $sw -ErrorAction SilentlyContinue) { Remove-VMNetworkAdapter -ManagementOS -Name $sw }
Get-DnsServerResourceRecord -ZoneName $dom -Name 'dchost01' -RRType A -ErrorAction SilentlyContinue |
  Where-Object { $_.RecordData.IPv4Address.IPAddressToString -like '169.254.*' } |
  Remove-DnsServerResourceRecord -ZoneName $dom -Force

# GPO 3: allow ICMP echo, but only from the lab networks
$g = 'CallOps - Allow ICMP from lab'
if (-not (Get-GPO -Name $g -ErrorAction SilentlyContinue)) { New-GPO -Name $g | Out-Null; New-GPLink -Name $g -Target 'DC=callops,DC=lab' | Out-Null }
$store = "$dom\$g"
if (-not (Get-NetFirewallRule -PolicyStore $store -DisplayName 'CallOps ICMPv4 echo in' -ErrorAction SilentlyContinue)) {
  New-NetFirewallRule -PolicyStore $store -DisplayName 'CallOps ICMPv4 echo in' -Direction Inbound -Protocol ICMPv4 -IcmpType 8 `
    -RemoteAddress '192.168.0.0/16', '10.30.0.0/16' -Profile Any -Action Allow | Out-Null
}

"=== EVIDENCE (member server $name) ==="
Invoke-Command -VMName $name -Credential $cred -ScriptBlock {
  gpupdate /target:computer /force | Out-Null
  "Domain: " + (Get-CimInstance Win32_ComputerSystem).Domain
  "Network profile: " + ((Get-NetConnectionProfile).NetworkCategory -join ',')
  "Applied computer GPOs (gpresult /r /scope computer):"
  $r = @(gpresult /r /scope computer)
  $i = ($r | Select-String -SimpleMatch 'Applied Group Policy Objects' | Select-Object -First 1).LineNumber
  $out = @()
  if ($i) { foreach ($l in $r[$i..($r.Count - 1)]) {
    if ($l -match '^\s*-+\s*$') { continue }
    if (-not $l.Trim()) { if ($out.Count) { break } else { continue } }
    $out += '  ' + $l.Trim() } }
  $out
  "SMB1 server enabled: " + (Get-SmbServerConfiguration).EnableSMB1Protocol
  "Firewall rule from GPO present: " + [bool](Get-NetFirewallRule -PolicyStore RSOP -DisplayName 'CallOps ICMPv4 echo in' -ErrorAction SilentlyContinue)
} | Out-String
$ip = Invoke-Command -VMName $name -Credential $cred -ScriptBlock { (Get-NetIPAddress -AddressFamily IPv4 -PrefixOrigin Dhcp).IPAddress }
"Host ping $name ($ip): " + (Test-Connection $ip -Count 2 -Quiet)
"DNS dchost01 A records: " + ((Get-DnsServerResourceRecord -ZoneName $dom -Name 'dchost01' -RRType A).RecordData.IPv4Address -join ', ')
"DNS srv01 A record: " + ((Resolve-DnsName "$name.$dom" -Type A -ErrorAction SilentlyContinue | Where-Object Type -eq 'A').IPAddress -join ', ')
"Host vNICs: " + ((Get-VMNetworkAdapter -ManagementOS).Name -join ', ')
