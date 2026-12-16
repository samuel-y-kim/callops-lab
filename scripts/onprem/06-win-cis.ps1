# Phase 4/5 (Z4 Windows half): CIS score before -> apply a CIS L1 GPO baseline -> score after.
# Scanner: HardeningKitty (open source) with its CIS Windows Server 2022 machine list.
# Targets: DCHOST01 (domain controller, Hyper-V host) and SRV01 (member server, via PowerShell Direct).
param([string]$pw)
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
Set-ExecutionPolicy Bypass -Scope Process -Force
$cred = New-Object pscredential('CALLOPS\callopsadmin', (ConvertTo-SecureString $pw -AsPlainText -Force))

if (-not (Test-Path C:\HK\HardeningKitty.psm1)) {
  Invoke-WebRequest https://github.com/scipag/HardeningKitty/archive/refs/heads/master.zip -OutFile C:\hk.zip -UseBasicParsing
  Expand-Archive C:\hk.zip C:\hk-src -Force
  Move-Item (Get-ChildItem C:\hk-src -Directory | Select-Object -First 1).FullName C:\HK -Force
}
$list = Get-ChildItem C:\HK\lists -Filter 'finding_list_cis_microsoft_windows_server_2022*machine*.csv' | Sort-Object Name -Descending | Select-Object -First 1
"Finding list: $($list.Name)"

$audit = {
  param($listPath)
  Set-ExecutionPolicy Bypass -Scope Process -Force
  Import-Module C:\HK\HardeningKitty.psm1 -Force
  $o = Invoke-HardeningKitty -Mode Audit -FileFindingList $listPath -SkipMachineInformation 6>&1 | Out-String
  ($o -split "`n" | Where-Object { $_ -match 'score is|Total checks|Statistics|Passed|Low|Medium|High' }) -join "`n"
}
$s = New-PSSession -VMName SRV01 -Credential $cred
Copy-Item -ToSession $s -Path C:\HK -Destination C:\ -Recurse -Force

function Score($tag) {
  "--- $tag : DCHOST01 (domain controller) ---"; & $audit $list.FullName
  "--- $tag : SRV01 (member server) ---";        Invoke-Command -Session $s -ScriptBlock $audit -ArgumentList $list.FullName
}
Score 'BEFORE'

# GPO 4: CIS L1 registry baseline, linked to the domain (safe settings: no effect on RDP/run-command)
$g = 'CallOps - CIS L1 baseline (Windows)'
if (-not (Get-GPO -Name $g -ErrorAction SilentlyContinue)) { New-GPO -Name $g | Out-Null; New-GPLink -Name $g -Target 'DC=callops,DC=lab' | Out-Null }
$v = @(
  @('HKLM\System\CurrentControlSet\Services\LanmanServer\Parameters','RequireSecuritySignature',1),   # SMB server signing
  @('HKLM\System\CurrentControlSet\Services\LanmanServer\Parameters','EnableSecuritySignature',1),
  @('HKLM\System\CurrentControlSet\Services\LanmanWorkstation\Parameters','RequireSecuritySignature',1), # SMB client signing
  @('HKLM\Software\Policies\Microsoft\Windows NT\DNSClient','EnableMulticast',0),                    # LLMNR off
  @('HKLM\System\CurrentControlSet\Control\Lsa','LmCompatibilityLevel',5),                           # NTLMv2 only
  @('HKLM\System\CurrentControlSet\Control\Lsa','NoLMHash',1),
  @('HKLM\System\CurrentControlSet\Control\Lsa','RestrictAnonymous',1),
  @('HKLM\System\CurrentControlSet\Control\Lsa','RestrictAnonymousSAM',1),
  @('HKLM\System\CurrentControlSet\Control\Lsa','RunAsPPL',1),                                       # LSA protection
  @('HKLM\System\CurrentControlSet\Control\SecurityProviders\WDigest','UseLogonCredential',0),       # no cleartext creds in memory
  @('HKLM\Software\Policies\Microsoft\Windows NT\Terminal Services','UserAuthentication',1),        # RDP requires NLA
  @('HKLM\Software\Policies\Microsoft\Windows NT\Terminal Services','MinEncryptionLevel',3),
  @('HKLM\Software\Policies\Microsoft\Windows NT\Terminal Services','fPromptForPassword',1),
  @('HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer','NoDriveTypeAutoRun',255),     # AutoPlay off
  @('HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer','NoAutorun',1),
  @('HKLM\Software\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging','EnableScriptBlockLogging',1),
  @('HKLM\Software\Policies\Microsoft\Windows\EventLog\Security','MaxSize',196608),                  # 192 MB security log
  @('HKLM\Software\Policies\Microsoft\Windows\EventLog\Application','MaxSize',32768),
  @('HKLM\Software\Policies\Microsoft\Windows\EventLog\System','MaxSize',32768),
  @('HKLM\Software\Policies\Microsoft\WindowsFirewall\DomainProfile','EnableFirewall',1),
  @('HKLM\Software\Policies\Microsoft\WindowsFirewall\PrivateProfile','EnableFirewall',1),
  @('HKLM\Software\Policies\Microsoft\WindowsFirewall\PublicProfile','EnableFirewall',1)
)
foreach ($x in $v) { Set-GPRegistryValue -Name $g -Key $x[0] -ValueName $x[1] -Type DWord -Value $x[2] | Out-Null }
"GPO '$g': $($v.Count) settings"
gpupdate /target:computer /force | Out-Null
Invoke-Command -Session $s -ScriptBlock { gpupdate /target:computer /force | Out-Null }

Score 'AFTER'
"--- SRV01 applied GPOs ---"
Invoke-Command -Session $s -ScriptBlock { $r = @(gpresult /r /scope computer); $i = ($r | Select-String -SimpleMatch 'Applied Group Policy Objects' | Select-Object -First 1).LineNumber; if ($i) { $r[$i..($i+7)] | Where-Object { $_.Trim() -and $_ -notmatch '^\s*-+\s*$' } | ForEach-Object { '  ' + $_.Trim() } } }
Remove-PSSession $s
