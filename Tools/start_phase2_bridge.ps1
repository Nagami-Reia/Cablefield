param(
    [string]$PidFile = "",
    [int]$Port = 4177
)

$ErrorActionPreference = "SilentlyContinue"
$portOpen = $false
try {
    $tcp = New-Object System.Net.Sockets.TcpClient("127.0.0.1", $Port)
    $portOpen = $tcp.Connected
    $tcp.Close()
} catch {
    $portOpen = $false
}

if ($portOpen) {
    Write-Output "Phase 1+2 Bridge already listening on port $Port"
    exit 0
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$bridgeExe = $null
foreach ($cand in @(
    (Join-Path $repoRoot "external\phase2\device-bridge.exe"),
    (Join-Path $repoRoot "build\Release\device-bridge.exe"),
    (Join-Path $repoRoot "build\device-bridge.exe")
)) {
    if (Test-Path $cand) {
        $bridgeExe = $cand
        break
    }
}
if (-not $bridgeExe) {
    Write-Output "Phase 1+2 device-bridge.exe not built yet."
    exit 1
}

$nodeExe = $null
foreach ($nc in @(
    (Join-Path $repoRoot "vendor\node22\node.exe"),
    (Join-Path $repoRoot "external\node22\node.exe")
)) {
    if (Test-Path $nc) {
        $nodeExe = $nc
        break
    }
}
if (-not $nodeExe) {
    $sysNode = Get-Command node -ErrorAction SilentlyContinue
    if ($sysNode) { $nodeExe = $sysNode.Source }
}
if (-not $nodeExe) {
    Write-Output "Node.js >= 22 runtime not found."
    exit 1
}

$hostScript = Join-Path $repoRoot "tools\phase2_bridge_host.mjs"
$env:PHASE2_PORT = "$Port"
$env:PHASE2_BRIDGE_EXE = $bridgeExe
$proc = Start-Process -FilePath $nodeExe -ArgumentList "`"$hostScript`" `"$bridgeExe`"" -WorkingDirectory $repoRoot -WindowStyle Hidden -PassThru
if ($PidFile -and $proc) {
    Set-Content -Path $PidFile -Value "$($proc.Id)" -Encoding ASCII
}
Write-Output "Started Phase 1+2 Bridge PID=$($proc.Id) on http://127.0.0.1:$Port"
