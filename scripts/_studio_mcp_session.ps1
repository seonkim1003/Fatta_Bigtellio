param(
    [Parameter(Mandatory = $true)]
    [string]$CallsJsonPath,
    [int]$DefaultTimeoutMs = 45000
)

$ErrorActionPreference = "Stop"
$exe = Join-Path $env:LOCALAPPDATA "Roblox\Versions\version-39e592df3865409a\StudioMCP.exe"
if (-not (Test-Path $exe)) {
    throw "StudioMCP.exe not found: $exe"
}

$calls = Get-Content -Raw -Path $CallsJsonPath | ConvertFrom-Json
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $exe
$psi.RedirectStandardInput = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$p = [System.Diagnostics.Process]::Start($psi)

function Send-Line([string]$line) {
    $p.StandardInput.WriteLine($line)
    $p.StandardInput.Flush()
}

function Read-Line([int]$timeoutMs) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $timeoutMs) {
        if (-not $p.StandardOutput.EndOfStream) {
            $line = $p.StandardOutput.ReadLine()
            if ($null -ne $line -and $line.Length -gt 0) {
                return $line
            }
        } else {
            Start-Sleep -Milliseconds 40
        }
    }
    return $null
}

try {
    Send-Line '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"bella-session","version":"1.0"}}}'
    $init = Read-Line 8000
    if (-not $init) { throw "initialize timed out" }
    Send-Line '{"jsonrpc":"2.0","method":"notifications/initialized"}'
    Start-Sleep -Milliseconds 150

    $id = 2
    foreach ($call in $calls) {
        $name = [string]$call.name
        $timeout = if ($call.timeoutMs) { [int]$call.timeoutMs } else { $DefaultTimeoutMs }
        $argsObj = if ($null -eq $call.arguments) { @{} } else { $call.arguments }
        $argsJson = ($argsObj | ConvertTo-Json -Compress -Depth 30)
        if (-not $argsJson) { $argsJson = "{}" }
        # ConvertTo-Json may wrap a single hashtable oddly; ensure object
        if ($argsJson -notmatch '^\{') { $argsJson = "{}" }

        $payload = '{"jsonrpc":"2.0","id":' + $id + ',"method":"tools/call","params":{"name":"' + $name + '","arguments":' + $argsJson + '}}'
        Write-Host "=== CALL $id $name ==="
        Send-Line $payload
        $result = Read-Line $timeout
        if (-not $result) {
            Write-Host "TIMEOUT after ${timeout}ms"
            throw "tools/call timed out for $name"
        }
        Write-Host $result
        $id += 1
    }
} finally {
    try { $p.Kill() } catch {}
}
