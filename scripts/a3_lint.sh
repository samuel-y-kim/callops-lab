#!/usr/bin/env bash
# A3: PSScriptAnalyzer on every PowerShell script in scripts/onprem, run on DCHOST01 (Windows Server).
# Clean = 0 Error-severity findings. Evidence -> evidence/A3/.
set -euo pipefail
cd "$(dirname "$0")/.."
RG=callops-rg-eastus; VM=callops-dchost
mkdir -p evidence/A3; out=evidence/A3/psscriptanalyzer-$(date +%Y%m%d-%H%M%S).txt
tmp=$(mktemp --suffix=.ps1); trap 'rm -f "$tmp"' EXIT
{ echo '$ErrorActionPreference="Stop"; $d="C:\callops-a3"; New-Item -ItemType Directory -Force $d | Out-Null'
  for f in scripts/onprem/*.ps1; do
    printf '[IO.File]::WriteAllBytes("$d\\%s",[Convert]::FromBase64String("%s"))\n' "$(basename "$f")" "$(base64 -w0 "$f")"
  done
  cat <<'PS'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
if (-not (Get-Module -ListAvailable PSScriptAnalyzer)) {
  Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null
  Install-Module PSScriptAnalyzer -Force -Scope AllUsers }
Import-Module PSScriptAnalyzer
$r = Invoke-ScriptAnalyzer -Path $d -Recurse -ExcludeRule PSAvoidUsingWriteHost,PSAvoidUsingConvertToSecureStringWithPlainText,PSAvoidUsingPlainTextForPassword,PSUseShouldProcessForStateChangingFunctions
"PSScriptAnalyzer $((Get-Module PSScriptAnalyzer).Version) on $env:COMPUTERNAME, $(Get-Date -Format s)"
"Scripts: " + ((Get-ChildItem $d *.ps1).Name -join ', ')
"Findings: Error=$(@($r|?{$_.Severity -eq 'Error'}).Count) Warning=$(@($r|?{$_.Severity -eq 'Warning'}).Count) Info=$(@($r|?{$_.Severity -eq 'Information'}).Count)"
$r | Sort-Object ScriptName,Line | Format-Table ScriptName,Line,Severity,RuleName -AutoSize | Out-String -Width 200
"Excluded by design (run-command passes secrets as parameters; Write-Host is the evidence log): PSAvoidUsingWriteHost, PSAvoidUsingConvertToSecureStringWithPlainText, PSAvoidUsingPlainTextForPassword, PSUseShouldProcessForStateChangingFunctions"
Remove-Item $d -Recurse -Force
PS
} > "$tmp"
az vm run-command invoke -g $RG -n $VM --command-id RunPowerShellScript --scripts @"$tmp" --query "value[].message" -o tsv | tee "$out"
echo "Saved: $out"
