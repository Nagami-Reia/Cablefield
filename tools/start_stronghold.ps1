param(
    [string]$PidFile = "",
    [int]$Port = 3000,
    [string]$BindHost = "0.0.0.0"
)

# Starts the integrated Stronghold Protocol v0.4.2 multiplayer server from vendor/stronghold-protocol/
# (falling back to external/Stronghold-Protocol/) if port 3000 is not already listening.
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
    Write-Output "Stronghold Protocol already listening on port $Port"
    exit 0
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$serverCandidates = @(
    (Join-Path $repoRoot "vendor\stronghold-protocol"),
    (Join-Path $repoRoot "external\Stronghold-Protocol")
)
$serverDir = $null
foreach ($cand in $serverCandidates) {
    if (Test-Path (Join-Path $cand "server\index.js")) {
        $serverDir = $cand
        break
    }
}
if (-not $serverDir) {
    Write-Output "Stronghold Protocol server directory not found."
    exit 1
}

$nodeExe = $null
$nodeCandidates = @(
    (Join-Path $repoRoot "vendor\node22\node.exe"),
    (Join-Path $repoRoot "external\node22\node.exe")
)
foreach ($nc in $nodeCandidates) {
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

$env:HOST = $BindHost
$env:PORT = "$Port"
$proc = Start-Process -FilePath $nodeExe -ArgumentList "server/index.js" -WorkingDirectory $serverDir -WindowStyle Hidden -PassThru
if ($PidFile -and $proc) {
    Set-Content -Path $PidFile -Value "$($proc.Id)" -Encoding ASCII
}
Write-Output "Started integrated Stronghold Protocol ($serverDir) PID=$($proc.Id) on http://${BindHost}:${Port}"
