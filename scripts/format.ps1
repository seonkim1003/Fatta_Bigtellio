[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$env:Path = (Join-Path $env:USERPROFILE ".rokit\bin") + ";" + $env:Path
Set-Location $projectRoot

stylua src tests
Write-Host "Luau source formatted." -ForegroundColor Green
