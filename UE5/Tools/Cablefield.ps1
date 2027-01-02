param(
    [ValidateSet('Build','Play','Test','Verify')][string]$Mode='Play',
    [string]$Engine='C:\Program Files\Epic Games\UE_5.8\Engine'
)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$project=Join-Path $root 'Cablefield.uproject'
$editor=Join-Path $Engine 'Binaries\Win64\UnrealEditor-Cmd.exe'
$python=Join-Path $Engine 'Binaries\ThirdParty\Python3\Win64\python.exe'
Push-Location $root
try {
    if ($Mode -eq 'Verify') {
        git -C (Split-Path $root) lfs fsck
        if ($LASTEXITCODE) {throw 'LFS failure'}
        foreach ($script in 'verify_legacy','bundes') {
            & $python "Tools/$script.py"
            if ($LASTEXITCODE) {throw $script}
        }
        return
    }
    if ($Mode -in 'Build','Test') {
        & "$Engine\Build\BatchFiles\Build.bat" CablefieldEditor Win64 Development "-Project=$project" -NoUBTMakefiles -WaitMutex -NoHotReloadFromIDE -MaxParallelActions=5
        if ($LASTEXITCODE) { throw 'Editor build failed' }
        if ($Mode -eq 'Build') { return }
    }
    $options=@($project,'/Game/Cablefield/Maps/Classroom','-game','-windowed','-ResX=1280','-ResY=800','-d3d11','-NoSplash','-nop4')
    if ($Mode -eq 'Test') {
        $log=Join-Path $root 'Saved/Automation-CF.log'
        $options+=@('-unattended','-nosound','-ForceRes','-stdout','-ExecCmds=Automation RunTests Cablefield;Quit','-TestExit=Automation Test Queue Empty',"-abslog=$log")
        & $editor @options
        if ($LASTEXITCODE -or !(Test-Path $log)) {throw 'Automation failed'}
        $passes=Select-String -Path $log -SimpleMatch 'Test Completed. Result={Success}'
        foreach ($case in 'ClockAndData','Power','Replay','Combat','Contracts','Inspection','World','WhiteCable','MagSafe3') {
            if (!($passes.Line -match ("Cablefield\." + $case + '\b'))) {throw "Missing automation pass: $case"}
        }
        if (!(Select-String -Path $log -SimpleMatch 'TEST COMPLETE. EXIT CODE: 0')) {throw 'Test set incomplete'}
        $passes.Line
    } else {
        & "$Engine\Binaries\Win64\UnrealEditor.exe" @options
    }
} finally { Pop-Location }
