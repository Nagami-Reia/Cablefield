param([string]$Godot=$env:GODOT,[string]$Engine='C:\Program Files\Epic Games\UE_5.8\Engine',[switch]$Capture,[switch]$Build)
$ErrorActionPreference='Stop'
if(!$Godot){$Godot=Join-Path $PSScriptRoot '../../cfdeps/godot/Godot_v4.5.1-stable_win64_console.exe'}
if(!(Test-Path -LiteralPath $Godot)){throw 'Supply -Godot with the path to Godot 4.5.1 console.exe'}
$Godot=(Resolve-Path -LiteralPath $Godot).Path
$project=Join-Path $PSScriptRoot 'Cablefield.uproject'
if($Build){
    & "$Engine\Build\BatchFiles\Build.bat" CablefieldEditor Win64 Development "-Project=$project" -WaitMutex -MaxParallelActions=5
    if($LASTEXITCODE){throw 'Build failed'}
}
$source=Split-Path $PSScriptRoot
$stage=Join-Path $PSScriptRoot 'Saved/Playable'
New-Item -ItemType Directory -Force $stage,"$stage/systems"|Out-Null
foreach($item in 'project.godot','presentation','content','simulation','assets'){
    Copy-Item "$source/$item" $stage -Recurse -Force -Exclude '*.blend*','*.py'
}
foreach($item in 'macos','minigame_sdk'){
    Copy-Item "$source/Systems/$item" "$stage/systems" -Recurse -Force
}
$port="$stage/port.txt"
if(Test-Path $port){Remove-Item -LiteralPath $port}
& $Godot --headless --path $stage --import *> "$stage/import.log"
if($LASTEXITCODE){throw 'Godot import failed'}
$child=Start-Process ($Godot.Replace('_console.exe','.exe')) -ArgumentList ('--path "'+$stage+'" --position -4000,-4000 --resolution 1280x800 --max-fps 60 --audio-driver Dummy -- --ue') -PassThru -WindowStyle Hidden -RedirectStandardError "$stage/error.log" -RedirectStandardOutput "$stage/game.log"
try {
    for($i=0;$i -lt 200 -and !(Test-Path $port);$i++){Start-Sleep -Milliseconds 100}
    if(!(Test-Path $port)){throw "No game connection. Check $stage/error.log"}
    $number=[int](Get-Content $port)
    $flags=@()
    $started=Get-Date
    if($Capture){$flags+='-CFCapture'}
    & "$Engine\Binaries\Win64\UnrealEditor-Cmd.exe" $project /Engine/Maps/Entry -game -windowed -ResX=1280 -ResY=800 -d3d11 -NoSplash -nop4 -nosound -ForceRes -unattended "-RoundsPort=$number" @flags -stdout *> "$stage/ue.log"
    if($LASTEXITCODE){throw 'UE runtime failed'}
    if($Capture){
        foreach($index in 0..4){
            $shot=Get-Item "$PSScriptRoot/Saved/Round$index.png"
            if($shot.LastWriteTime -lt $started -or !$shot.Length){throw "Missing fresh screenshot $index"}
        }
    }
} finally {
    if(!$child.HasExited){Stop-Process -Id $child.Id}
}
