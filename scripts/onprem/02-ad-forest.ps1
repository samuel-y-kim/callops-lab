# Phase 5 step 2: promote DCHOST01 to the first DC of callops.lab (AD DS + DNS). Reboots at the end.
param([string]$dsrm)
$ErrorActionPreference = 'Stop'
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) { "Already a DC: $((Get-ADDomain).DNSRoot)"; exit 0 }
Import-Module ADDSDeployment
Install-ADDSForest -DomainName 'callops.lab' -DomainNetbiosName 'CALLOPS' `
  -SafeModeAdministratorPassword (ConvertTo-SecureString $dsrm -AsPlainText -Force) `
  -InstallDns -ForestMode WinThreshold -DomainMode WinThreshold -NoRebootOnCompletion -Force
"Forest callops.lab created; rebooting"
Restart-Computer -Force
