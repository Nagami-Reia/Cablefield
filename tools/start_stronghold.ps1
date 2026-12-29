# Helper script to start the local Stronghold Protocol v0.4.2 server if not already listening on port 3000.
$ErrorActionPreference = "SilentlyContinue"
$portOpen = $false
try {
    $tcp = New-Object System.Net.Sockets.TcpClient("127.0.0.1", 3000)
    $portOpen = $tcp.Connected
    $tcp.Close()
} catch {
    $portOpen = $false
}

if ($portOpen) {
    Write-Output "Stronghold Protocol already listening on http://localhost:3000"
    exit 0
}

$nodeExe = "D:\Cablefield\external\node22\node.exe"
$serverDir = "D:\Cablefield\external\Stronghold-Protocol"
if ((Test-Path $nodeExe) -and (Test-Path "$serverDir\server\index.js")) {
    $env:HOST = "127.0.0.1"
    $env:PORT = "3000"
    Start-Process -FilePath $nodeExe -ArgumentList "server/index.js" -WorkingDirectory $serverDir -WindowStyle Hidden
    Write-Output "Started Stronghold Protocol server on http://127.0.0.1:3000"
} else {
    Write-Output "Server binaries not found under D:\Cablefield\external\"
    exit 1
}
