# Phase 5 step 4 (V3, A3): create a Windows Server VM on Hyper-V entirely by PowerShell,
# tag it VLAN 10, join it to callops.lab, prove ping + gpresult. Idempotent.
param([string]$pw)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$name = 'SRV01'; $root = 'C:\Hyper-V'; $base = "$root\base\ws2022-eval.vhd"; $disk = "$root\$name\$name.vhdx"
New-Item -ItemType Directory -Force "$root\base", "$root\$name" | Out-Null
$sec = ConvertTo-SecureString $pw -AsPlainText -Force

$job = Get-BitsTransfer -Name ws2022vhd -ErrorAction SilentlyContinue
if ($job) {
  while ($job.JobState -in 'Queued','Connecting','Transferring','TransientError') {
    "VHD download: {0:N0}%" -f (100 * $job.BytesTransferred / [math]::Max($job.BytesTotal,1)); Start-Sleep 30
  }
  if ($job.JobState -eq 'Transferred') { Complete-BitsTransfer $job } else { "BITS job state $($job.JobState); retrying"; Remove-BitsTransfer $job }
}
if (-not (Test-Path $base)) {
  "Downloading Windows Server 2022 eval VHD (Microsoft Evaluation Center)..."
  Start-BitsTransfer -Source 'https://go.microsoft.com/fwlink/p/?linkid=2195166&clcid=0x409&culture=en-us&country=us' -Destination $base -Priority Foreground
}
"Base VHD: {0:N1} GB" -f ((Get-Item $base).Length / 1GB)

if (-not (Get-VM -Name $name -ErrorAction SilentlyContinue)) {
  Convert-VHD -Path $base -DestinationPath $disk -VHDType Dynamic
  # Offline-inject unattend.xml: computer name, local admin password, skip OOBE
  $mount = Mount-VHD -Path $disk -Passthru | Get-Disk | Get-Partition | Get-Volume | Where-Object { $_.FileSystemLabel -ne 'System Reserved' -and $_.DriveLetter } | Select-Object -First 1
  $d = "$($mount.DriveLetter):"
  $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
  <settings pass="specialize">
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <ComputerName>$name</ComputerName>
      <TimeZone>Eastern Standard Time</TimeZone>
    </component>
  </settings>
  <settings pass="oobeSystem">
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <OOBE><HideEULAPage>true</HideEULAPage><SkipMachineOOBE>true</SkipMachineOOBE><ProtectYourPC>3</ProtectYourPC></OOBE>
      <UserAccounts><AdministratorPassword><Value>$([System.Security.SecurityElement]::Escape($pw))</Value><PlainText>true</PlainText></AdministratorPassword></UserAccounts>
    </component>
    <component name="Microsoft-Windows-International-Core" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <InputLocale>en-US</InputLocale><SystemLocale>en-US</SystemLocale><UILanguage>en-US</UILanguage><UserLocale>en-US</UserLocale>
    </component>
  </settings>
</unattend>
"@
  New-Item -ItemType Directory -Force "$d\Windows\Panther" | Out-Null
  Set-Content -Path "$d\Windows\Panther\unattend.xml" -Value $xml -Encoding UTF8
  Dismount-VHD -Path $disk

  New-VM -Name $name -Generation 1 -MemoryStartupBytes 4GB -VHDPath $disk -SwitchName 'CallOps-Internal' | Out-Null
  Set-VMProcessor -VMName $name -Count 2
  Set-VMNetworkAdapterVlan -VMName $name -Access -VlanId 10
  Start-VM -Name $name
}

# Wait for PowerShell Direct (local admin) to answer
$local = New-Object pscredential("$name\Administrator", $sec)
$domain = New-Object pscredential('CALLOPS\callopsadmin', $sec)
$joined = $false
for ($i = 0; $i -lt 60; $i++) {
  try { $joined = Invoke-Command -VMName $name -Credential $domain -ScriptBlock { (Get-CimInstance Win32_ComputerSystem).Domain -eq 'callops.lab' } -ErrorAction Stop; break } catch { Write-Verbose "domain login not ready yet: $($_.Exception.Message)" }
  try { Invoke-Command -VMName $name -Credential $local -ScriptBlock { $true } -ErrorAction Stop | Out-Null; break } catch { Start-Sleep 20 }
}
if (-not $joined) {
  "Joining $name to callops.lab..."
  Invoke-Command -VMName $name -Credential $local -ScriptBlock {
    param($c)
    for ($i = 0; $i -lt 20 -and -not (Test-Connection 192.168.10.1 -Count 1 -Quiet); $i++) { Start-Sleep 10 }
    Add-Computer -DomainName 'callops.lab' -Credential $c -Restart -Force
  } -ArgumentList $domain
  Start-Sleep 90
  for ($i = 0; $i -lt 30; $i++) { try { Invoke-Command -VMName $name -Credential $domain -ScriptBlock { $true } -ErrorAction Stop | Out-Null; break } catch { Start-Sleep 20 } }
}

"=== EVIDENCE ==="
Get-VM -Name $name | Format-Table Name, State, Generation, ProcessorCount, @{n='MemGB';e={$_.MemoryStartup/1GB}} -AutoSize
Get-VMNetworkAdapterVlan -VMName $name | Format-Table VMName, OperationMode, AccessVlanId -AutoSize
Get-ADComputer $name | Format-List DNSHostName, DistinguishedName, Enabled
Invoke-Command -VMName $name -Credential $domain -ScriptBlock {
  gpupdate /force | Out-Null
  Get-NetIPAddress -AddressFamily IPv4 -PrefixOrigin Dhcp | Format-Table InterfaceAlias, IPAddress -AutoSize
  "Domain: " + (Get-CimInstance Win32_ComputerSystem).Domain
  "Ping gateway 192.168.10.1: " + (Test-Connection 192.168.10.1 -Count 2 -Quiet)
  "SMB1 server: " + (Get-SmbServerConfiguration).EnableSMB1Protocol
  gpresult /r /scope computer | Select-String 'Applied Group Policy Objects' -Context 0,6
}
$ip = Invoke-Command -VMName $name -Credential $domain -ScriptBlock { (Get-NetIPAddress -AddressFamily IPv4 -PrefixOrigin Dhcp).IPAddress }
"Host ping $name ($ip): " + (Test-Connection $ip -Count 2 -Quiet)
