# Phase 5 step 1: turn DCHOST01 into a Hyper-V + AD DS host. Runs via `az vm run-command`.
$ErrorActionPreference = 'Stop'
Install-WindowsFeature -Name Hyper-V, AD-Domain-Services, DNS, DHCP, RSAT-AD-Tools, RSAT-DHCP -IncludeManagementTools
# SMBv1 off (hardening baseline, also enforced later by GPO)
Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force
Get-WindowsFeature Hyper-V, AD-Domain-Services, DNS, DHCP | Select-Object Name, InstallState
shutdown.exe /r /t 15 /c "callops role install" | Out-Null   # delayed reboot so run-command returns first
