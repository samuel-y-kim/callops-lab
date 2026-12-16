# Phase 5 step 3: Hyper-V switch with VLAN 10/20, host routing + NAT, DHCP scopes, 2 GPOs. Idempotent.
$ErrorActionPreference = 'Stop'
$sw = 'CallOps-Internal'
if (-not (Get-VMSwitch -Name $sw -ErrorAction SilentlyContinue)) { New-VMSwitch -Name $sw -SwitchType Internal | Out-Null }

# Host gateway interface per VLAN (management OS vNICs tagged 10 and 20)
$vlans = @{ 10 = '192.168.10.1'; 20 = '192.168.20.1' }
foreach ($id in $vlans.Keys) {
  $n = "VLAN$id"
  if (-not (Get-VMNetworkAdapter -ManagementOS -Name $n -ErrorAction SilentlyContinue)) {
    Add-VMNetworkAdapter -ManagementOS -Name $n -SwitchName $sw
  }
  Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName $n -Access -VlanId $id
  $if = "vEthernet ($n)"
  if (-not (Get-NetIPAddress -InterfaceAlias $if -IPAddress $vlans[$id] -ErrorAction SilentlyContinue)) {
    New-NetIPAddress -InterfaceAlias $if -IPAddress $vlans[$id] -PrefixLength 24 | Out-Null
  }
  Set-NetIPInterface -InterfaceAlias $if -Forwarding Enabled   # inter-VLAN routing on the host
  Set-DnsClient -InterfaceAlias $if -RegisterThisConnectionsAddress $false
}
# The switch's default untagged host vNIC is unused (no VLAN, APIPA address): remove it, and remove the
# 169.254.x A record it registered during DC promotion, so clients only ever resolve real DC addresses.
if (Get-VMNetworkAdapter -ManagementOS -Name $sw -ErrorAction SilentlyContinue) { Remove-VMNetworkAdapter -ManagementOS -Name $sw }
Get-DnsServerResourceRecord -ZoneName 'callops.lab' -Name 'dchost01' -RRType A -ErrorAction SilentlyContinue |
  Where-Object { $_.RecordData.IPv4Address.IPAddressToString -like '169.254.*' } |
  Remove-DnsServerResourceRecord -ZoneName 'callops.lab' -Force

# Outbound internet for nested VMs
if (-not (Get-NetNat -Name 'CallOpsNAT' -ErrorAction SilentlyContinue)) {
  New-NetNat -Name 'CallOpsNAT' -InternalIPInterfaceAddressPrefix '192.168.0.0/16' | Out-Null
}

# DHCP: authorize in AD, one scope per VLAN
Add-DhcpServerSecurityGroup -ErrorAction SilentlyContinue
if (-not (Get-DhcpServerInDC | Where-Object DnsName -like 'dchost01*')) { Add-DhcpServerInDC -DnsName 'dchost01.callops.lab' -IPAddress 192.168.10.1 }
Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name ConfigurationState -Value 2
foreach ($id in 10, 20) {
  $scope = "192.168.$id.0"
  if (-not (Get-DhcpServerv4Scope -ScopeId $scope -ErrorAction SilentlyContinue)) {
    Add-DhcpServerv4Scope -Name "VLAN$id" -StartRange "192.168.$id.100" -EndRange "192.168.$id.199" -SubnetMask 255.255.255.0 -State Active
  }
  Set-DhcpServerv4OptionValue -ScopeId $scope -Router "192.168.$id.1" -DnsServer 192.168.10.1 -DnsDomain 'callops.lab'
}
Restart-Service DHCPServer
# DNS forwarder to Azure DNS so nested VMs resolve the internet
if (-not (Get-DnsServerForwarder).IPAddress) { Add-DnsServerForwarder -IPAddress 168.63.129.16 }

# GPO 1: domain password policy (CIS-style)
Set-ADDefaultDomainPasswordPolicy -Identity 'callops.lab' -MinPasswordLength 14 -ComplexityEnabled $true `
  -LockoutThreshold 5 -LockoutDuration '00:15:00' -LockoutObservationWindow '00:15:00' -MaxPasswordAge '60.00:00:00' -PasswordHistoryCount 24
# GPO 2: disable SMBv1 on every domain machine
$g = 'CallOps - Disable SMBv1'
if (-not (Get-GPO -Name $g -ErrorAction SilentlyContinue)) {
  New-GPO -Name $g | Out-Null
  Set-GPRegistryValue -Name $g -Key 'HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -ValueName SMB1 -Type DWord -Value 0 | Out-Null
  Set-GPRegistryValue -Name $g -Key 'HKLM\SYSTEM\CurrentControlSet\Services\mrxsmb10' -ValueName Start -Type DWord -Value 4 | Out-Null
  New-GPLink -Name $g -Target 'DC=callops,DC=lab' | Out-Null
}

"=== EVIDENCE ==="
Get-ADDomain | Select-Object DNSRoot, NetBIOSName, DomainMode, PDCEmulator | Format-List
Get-VMNetworkAdapterVlan -ManagementOS | Format-Table ParentAdapter, OperationMode, AccessVlanId -AutoSize
Get-NetIPAddress -AddressFamily IPv4 | Where-Object IPAddress -like '192.168.*' | Format-Table InterfaceAlias, IPAddress, PrefixLength -AutoSize
Get-NetNat | Format-Table Name, InternalIPInterfaceAddressPrefix -AutoSize
Get-DhcpServerv4Scope | Format-Table ScopeId, Name, StartRange, EndRange, State -AutoSize
Resolve-DnsName dchost01.callops.lab -Type A | Format-Table Name, IPAddress -AutoSize
Resolve-DnsName www.microsoft.com -Type A | Where-Object Type -eq 'A' | Select-Object -First 1 Name, IPAddress   # forwarder test (skip CNAME hops)
Get-ADDefaultDomainPasswordPolicy | Select-Object MinPasswordLength, ComplexityEnabled, LockoutThreshold, MaxPasswordAge | Format-List
Get-GPO -All | Format-Table DisplayName, GpoStatus -AutoSize
