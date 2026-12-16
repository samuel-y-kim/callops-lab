# Phase 5 step 2: promote DCHOST01 to the first DC of callops.lab (AD DS + DNS). Reboots at the end.
param([string]$dsrm)
$ErrorActionPreference = 'Stop'
# Start the step-4 VHD download now; a BITS job keeps going across the DC reboot.
$base = 'C:\Hyper-V\base\ws2022-eval.vhd'
New-Item -ItemType Directory -Force 'C:\Hyper-V\base' | Out-Null
if (-not (Test-Path $base) -and -not (Get-BitsTransfer -Name ws2022vhd -ErrorAction SilentlyContinue)) {
  Start-BitsTransfer -Source 'https://go.microsoft.com/fwlink/p/?linkid=2195166&clcid=0x409&culture=en-us&country=us' -Destination $base -DisplayName ws2022vhd -Asynchronous -Priority Foreground | Out-Null
  "VHD download started in background (BITS)"
}
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) { "Already a DC: $((Get-ADDomain).DNSRoot)"; exit 0 }
Import-Module ADDSDeployment
Install-ADDSForest -DomainName 'callops.lab' -DomainNetbiosName 'CALLOPS' `
  -SafeModeAdministratorPassword (ConvertTo-SecureString $dsrm -AsPlainText -Force) `
  -InstallDns -ForestMode WinThreshold -DomainMode WinThreshold -NoRebootOnCompletion -Force
"Forest callops.lab created; rebooting"
shutdown.exe /r /t 15 /c "callops DC promotion" | Out-Null   # delayed reboot so run-command returns first
