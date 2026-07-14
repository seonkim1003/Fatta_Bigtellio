[CmdletBinding()]
param(
    [string]$Output = "build/FattieBigetellio.rbxlx"
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$env:Path = (Join-Path $env:USERPROFILE ".rokit\bin") + ";" + $env:Path
Set-Location $projectRoot

New-Item -ItemType Directory -Force -Path (Split-Path -Parent (Join-Path $projectRoot $Output)) | Out-Null
foreach ($dir in @("Packages", "ServerPackages")) {
    New-Item -ItemType Directory -Force -Path (Join-Path $projectRoot $dir) | Out-Null
}

if (Test-Path -LiteralPath (Join-Path $projectRoot "wally.lock")) {
    wally install --locked
} else {
    wally install
}

rojo build default.project.json --output $Output
Write-Host "Built $Output" -ForegroundColor Green
