$ErrorActionPreference = 'Stop'

$exe = Join-Path $PSScriptRoot 'snote.exe'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) {
  throw "snote.exe was not found beside this installer. Extract the full Snotee release first."
}

$protocolKey = 'HKCU:\Software\Classes\snotee'
$commandKey = Join-Path $protocolKey 'shell\open\command'
New-Item -Path $protocolKey -Force | Out-Null
Set-Item -Path $protocolKey -Value 'URL:Snotee Protocol'
New-ItemProperty -Path $protocolKey -Name 'URL Protocol' -PropertyType String -Value '' -Force | Out-Null
New-Item -Path $commandKey -Force | Out-Null
$command = '"' + $exe + '" "%1"'
Set-Item -Path $commandKey -Value $command

Write-Host 'Snotee URL protocol registered for the current Windows user.'
Write-Host 'You can now open snotee:// links.'
