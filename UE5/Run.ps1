param([string]$Godot=$env:GODOT,[string]$Engine='C:\Program Files\Epic Games\UE_5.8\Engine',[switch]$Capture,[switch]$Build,[ValidateSet('air','mbp14')][string]$Laptop='mbp14')
$ErrorActionPreference='Stop'
if(!$Godot){$Godot=Join-Path $PSScriptRoot '../../cfdeps/godot/Godot_v4.5.1-stable_win64_console.exe'}
if(!(Test-Path -LiteralPath $Godot)){throw 'Supply -Godot with the path to Godot 4.5.1 console.exe'}
$Godot=(Resolve-Path -LiteralPath $Godot).Path
$project=Join-Path $PSScriptRoot 'Cablefield.uproject'
$module=Join-Path $PSScriptRoot 'Binaries/Win64/UnrealEditor-Cablefield.dll'
$moduleSources=Get-ChildItem "$PSScriptRoot/Source" -Recurse -File -Include '*.h','*.cpp','*.cs'
if($Build -or !(Test-Path $module) -or ($moduleSources.LastWriteTime -gt (Get-Item $module).LastWriteTime)){
    & "$Engine\Build\BatchFiles\Build.bat" CablefieldEditor Win64 Development "-Project=$project" -WaitMutex -MaxParallelActions=5
    if($LASTEXITCODE){throw 'Build failed'}
}
$source=Split-Path $PSScriptRoot
$stage=Join-Path $PSScriptRoot 'Saved/Playable'
New-Item -ItemType Directory -Force "$PSScriptRoot/Saved" | Out-Null
& "$PSScriptRoot/StageRounds.ps1" -Source $source -Saved "$PSScriptRoot/Saved"
function Wait-RoundsPort([string]$Path,[Diagnostics.Process]$Process,[string]$Label){
    $timer=[Diagnostics.Stopwatch]::StartNew()
    while($timer.Elapsed.TotalSeconds -lt 45){
        if($Process.HasExited){throw "$Label exited before startup (exit $($Process.ExitCode)). Check $stage"}
        if(Test-Path -LiteralPath $Path){
            $value=0
            $raw=Get-Content -LiteralPath $Path -Raw -ErrorAction SilentlyContinue
            if([int]::TryParse($raw,[ref]$value) -and $value -ge 1 -and $value -le 65535){
                Write-Host "$Label listening after $($timer.ElapsedMilliseconds) ms"
                return $value
            }
        }
        Start-Sleep -Milliseconds 100
    }
    throw "$Label port timeout after 45 seconds. Check $stage"
}
$exe="$source/external/phase2/device-bridge.exe"
$bridgeSources = Get-ChildItem "$source/Systems/Simulation","$source/Systems/Network","$source/Systems/Device" -Recurse -File -Include '*.hpp','*.cpp'
if($Build -or !(Test-Path $exe) -or ($bridgeSources.LastWriteTime -gt (Get-Item $exe).LastWriteTime)){ & "$source/Tools/build_phase2_bridge.ps1" }
$port="$stage/port.txt"
if(Test-Path $port){Remove-Item -LiteralPath $port}
& $Godot --headless --path $stage --import *> "$stage/import.log"
if($LASTEXITCODE -or (Select-String -LiteralPath "$stage/import.log" -Pattern 'SCRIPT ERROR:|^ERROR:' -Quiet)){
    throw "Godot import failed. Check $stage/import.log"
}
$devicePort="$stage/devices.txt"
if(Test-Path $devicePort){Remove-Item -LiteralPath $devicePort}
$trace=if($Capture){' --capture'}else{''}
$trace+=" --$Laptop"
$node=Start-Process node -ArgumentList ('"'+$source+'/Systems/DeviceOS/rounds.mjs" "'+$exe+'" "'+$devicePort+'"'+$trace) -RedirectStandardOutput "$stage/actions.log" -PassThru -WindowStyle Hidden -RedirectStandardError "$stage/device.log"
$child=$null
try {
    $deviceNumber=Wait-RoundsPort $devicePort $node 'DeviceOS'
    $seedArg=if($Capture){" --fixed-line"}else{""}
    $child=Start-Process ($Godot.Replace('_console.exe','.exe')) -ArgumentList ('--path "'+$stage+'" --position -4000,-4000 --resolution 1280x800 --max-fps 60 --audio-driver Dummy -- --ue --laptop='+$Laptop+' --devices='+$deviceNumber+$seedArg) -PassThru -WindowStyle Hidden -RedirectStandardError "$stage/error.log" -RedirectStandardOutput "$stage/game.log"
    $number=Wait-RoundsPort $port $child 'Classroom'
    $flags=@()
    $started=Get-Date
    if($Capture){$flags+='-CFCapture'}
    & "$Engine\Binaries\Win64\UnrealEditor-Cmd.exe" $project '/Engine/Maps/Entry?game=/Script/Cablefield.RoundsMode' -game -windowed -ResX=1280 -ResY=800 -d3d11 -NoSplash -nop4 -nosound -ForceRes -unattended "-RoundsPort=$number" @flags -stdout *> "$stage/ue.log"
    $ueCode=$LASTEXITCODE
    $failure=Select-String -LiteralPath "$stage/ue.log" -SimpleMatch 'RoundsBridge failure=' | Select-Object -Last 1
    if($failure){throw $failure.Line}
    if($ueCode){throw "UE runtime failed ($ueCode). Check $stage/ue.log"}
    if($Capture -and !(Select-String -LiteralPath "$stage/ue.log" -SimpleMatch 'RoundsBridge capture step=11 ' -Quiet)){
        throw "Capture stopped early. Check $stage/ue.log for RoundsBridge stages."
    }
    if($Capture){
        if(!(Select-String -LiteralPath "$stage/game.log" -SimpleMatch 'panel lever 5 up=false supply=false' -Quiet)){
            throw 'Panel interaction did not isolate the outlet circuit'
        }
        $events=Get-Content "$stage/actions.log" -Raw
        if(!$events -or $events -notmatch '(?s)open.*input Z.*input Fire [1-9]'){throw 'Missing Blockfall input or drop'}
        if((Get-Item "$stage/error.log").Length -or (Get-Item "$stage/device.log").Length){throw "Check runtime errors in $stage"}
        foreach($index in 0..10){
            $shot=Get-Item "$PSScriptRoot/Saved/Round$index.png"
            if($shot.LastWriteTime -lt $started -or !$shot.Length){throw "Missing fresh screenshot $index"}
        }
    }
} finally {
    if($child -and !$child.HasExited){Stop-Process -Id $child.Id}
    if(!$node.WaitForExit(2000)){Stop-Process -Id $node.Id}
}
