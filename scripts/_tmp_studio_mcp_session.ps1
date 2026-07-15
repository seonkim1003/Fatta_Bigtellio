param([string]$Path)
$ErrorActionPreference = "Stop"
$exe = Join-Path $env:LOCALAPPDATA "Roblox\Versions\version-39e592df3865409a\StudioMCP.exe"
$calls = Get-Content -Raw $Path | ConvertFrom-Json
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $exe
$psi.RedirectStandardInput = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$p = [Diagnostics.Process]::Start($psi)

function Send-Line([string]$line) {
    $p.StandardInput.WriteLine($line)
    $p.StandardInput.Flush()
}

function Recv-Line([int]$timeoutMs) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $timeoutMs) {
        if (-not $p.StandardOutput.EndOfStream) {
            $line = $p.StandardOutput.ReadLine()
            if ($line) { return $line }
        } else {
            Start-Sleep -Milliseconds 40
        }
    }
    return $null
}

try {
    Send-Line '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"walls","version":"1"}}}'
    if (-not (Recv-Line 8000)) { throw "init timeout" }
    Send-Line '{"jsonrpc":"2.0","method":"notifications/initialized"}'
    Start-Sleep -Milliseconds 120
    $id = 2
    foreach ($c in $calls) {
        $argsJson = if ($null -eq $c.arguments) { '{}' } else { ($c.arguments | ConvertTo-Json -Compress -Depth 40) }
        if ([string]::IsNullOrWhiteSpace($argsJson)) { $argsJson = '{}' }
        $timeout = if ($c.timeoutMs) { [int]$c.timeoutMs } else { 45000 }
        $payload = '{"jsonrpc":"2.0","id":' + $id + ',"method":"tools/call","params":{"name":"' + $c.name + '","arguments":' + $argsJson + '}}'
        Write-Host ("=== " + $c.name + " ===")
        Send-Line $payload
        $r = Recv-Line $timeout
        if (-not $r) { throw ("timeout " + $c.name) }
        Write-Host $r
        $id++
    }
} finally {
    try { $p.Kill() } catch {}
}
