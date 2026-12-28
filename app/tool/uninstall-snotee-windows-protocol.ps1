$ErrorActionPreference = 'Stop'
$protocolKey = 'HKCU:\Software\Classes\snotee'
if (Test-Path -LiteralPath $protocolKey) {
  Remove-Item -LiteralPath $protocolKey -Recurse -Force
}
Write-Host 'Snotee URL protocol removed for the current Windows user.'
