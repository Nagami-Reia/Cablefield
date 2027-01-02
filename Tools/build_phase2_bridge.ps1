# Reproducible MSVC 2022 build script for the Phase 1/2 C++20 device-bridge.exe
$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $repoRoot "external\phase2"
$depsDir = Join-Path $outDir "deps\nlohmann"
New-Item -ItemType Directory -Path $depsDir -Force | Out-Null

$jsonHpp = Join-Path $depsDir "json.hpp"
$expectedHash = "9bea4c8066ef4a1c206b2be5a36302f8926f7fdc6087af5d20b417d0cf103ea6"
if (!(Test-Path $jsonHpp)) {
    curl.exe -sSL -o $jsonHpp "https://raw.githubusercontent.com/nlohmann/json/v3.11.3/single_include/nlohmann/json.hpp"
}
$actualHash = (Get-FileHash $jsonHpp -Algorithm SHA256).Hash.ToLower()
if ($actualHash -ne $expectedHash) {
    throw "SHA256 mismatch for nlohmann/json.hpp: $actualHash"
}

$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (!(Test-Path $vswhere)) { throw "Visual Studio 2022 not found." }
$vsPath = & $vswhere -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -latest -property installationPath
if (!$vsPath) { throw "Install Visual Studio 2022 or Build Tools with the x64 C++ toolchain." }
$vcvars = Join-Path $vsPath "VC\Auxiliary\Build\vcvars64.bat"
if (!(Test-Path $vcvars)) { throw "vcvars64.bat not found under $vsPath" }

$roomPosix = (Join-Path $repoRoot "Data\Simulation\room.json").Replace('\', '/')
$netPosix = (Join-Path $repoRoot "Data\Network").Replace('\', '/')
$bat = Join-Path $outDir "build_bridge.bat"
@"
@echo off
call "$vcvars"
cl.exe /nologo /std:c++20 /EHsc /O2 /utf-8 /bigobj ^
  /I "$repoRoot\Systems\Network\include" ^
  /I "$outDir\deps" ^
  /D "ROOM=\"$roomPosix\"" ^
  /D "DATA_DIR=\"$netPosix\"" ^
  /Fo"$outDir\\" ^
  /Fe"$outDir\device-bridge.exe" ^
  "$repoRoot\Systems\Device\bridge.cpp" ^
  "$repoRoot\Systems\Network\src\net.cpp" ^
  "$repoRoot\Systems\Network\src\config.cpp" ^
  "$repoRoot\Systems\Network\src\apps.cpp" ^
  "$repoRoot\Systems\Network\src\diag.cpp"
"@ | Set-Content -Path $bat -Encoding ASCII

cmd.exe /c $bat
if ($LASTEXITCODE -ne 0) { throw "device-bridge.exe build failed" }
Write-Output "Built: $outDir\device-bridge.exe"
