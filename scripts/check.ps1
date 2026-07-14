[CmdletBinding()]
param(
    [string]$DefinitionsPath = $env:ROBLOX_TYPES,
    [switch]$SkipTypes
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$bin = Join-Path $env:USERPROFILE ".rokit\bin"
$env:Path = "$bin;" + $env:Path
Set-Location $projectRoot

foreach ($dir in @("Packages", "ServerPackages", "build", "work")) {
    New-Item -ItemType Directory -Force -Path (Join-Path $projectRoot $dir) | Out-Null
}

function Invoke-Tool {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(ValueFromRemainingArguments = $true)][string[]]$Args
    )
    $exe = Join-Path $bin "$Name.exe"
    if (-not (Test-Path -LiteralPath $exe)) {
        throw "Missing tool: $exe. Run scripts/setup.ps1 first."
    }
    & $exe @Args
    if ($LASTEXITCODE -ne 0) {
        throw "$Name failed with exit code $LASTEXITCODE"
    }
}

if (-not $DefinitionsPath) {
    $localDefinitions = Join-Path $projectRoot "types\roblox.d.luau"
    if (Test-Path -LiteralPath $localDefinitions) {
        $DefinitionsPath = $localDefinitions
    }
}

Write-Host "Formatting check..." -ForegroundColor Cyan
Invoke-Tool stylua --check src tests

Write-Host "Lint..." -ForegroundColor Cyan
Invoke-Tool selene src tests

Write-Host "Sourcemap..." -ForegroundColor Cyan
Invoke-Tool rojo sourcemap default.project.json --include-non-scripts --output work/sourcemap.json

if (-not $SkipTypes) {
    if (-not $DefinitionsPath -or -not (Test-Path -LiteralPath $DefinitionsPath)) {
        throw "Missing Roblox type defs. Expected types/roblox.d.luau or -DefinitionsPath / ROBLOX_TYPES."
    }
    Write-Host "Type analysis..." -ForegroundColor Cyan
    Invoke-Tool luau-lsp analyze --platform=roblox "--definitions=$DefinitionsPath" --sourcemap=work/sourcemap.json src tests
}

Write-Host "Tests..." -ForegroundColor Cyan
Get-ChildItem tests -Filter "*.spec.luau" -ErrorAction SilentlyContinue | ForEach-Object {
    Invoke-Tool lune run $_.FullName
}

Write-Host "Rojo build..." -ForegroundColor Cyan
Invoke-Tool rojo build default.project.json --output build/check.rbxlx
Remove-Item -LiteralPath (Join-Path $projectRoot "build\check.rbxlx") -Force

Write-Host "All checks passed." -ForegroundColor Green
