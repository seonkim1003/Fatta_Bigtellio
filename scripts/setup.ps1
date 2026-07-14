[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$env:Path = (Join-Path $env:USERPROFILE ".rokit\bin") + ";" + $env:Path
Set-Location $projectRoot

if (-not (Get-Command rokit -ErrorAction SilentlyContinue)) {
    throw "Rokit is required. Install from https://github.com/rojo-rbx/rokit (or winget install Rojo.Rokit), restart the terminal, then rerun."
}

foreach ($dir in @("Packages", "ServerPackages", "build", "work", "src/workspace/Scenes")) {
    New-Item -ItemType Directory -Force -Path (Join-Path $projectRoot $dir) | Out-Null
}

Write-Host "Installing pinned tools..." -ForegroundColor Cyan
rokit install

Write-Host "Installing Wally packages..." -ForegroundColor Cyan
wally install

Write-Host "Installing Rojo Studio plugin..." -ForegroundColor Cyan
rojo plugin install

& "$PSScriptRoot\check.ps1"

Write-Host "Setup complete. Next: fill docs/GAME_DESIGN.md, then rojo serve" -ForegroundColor Green
