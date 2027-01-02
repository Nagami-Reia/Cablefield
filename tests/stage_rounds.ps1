$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$work=Join-Path $root "UE5/Saved/StageTest-$([guid]::NewGuid().ToString('N'))"
$source=Join-Path $work 'source'
$stage=Join-Path $work 'Playable'
foreach($folder in 'Data/Devices','presentation','simulation','assets','content','systems/macos','systems/minigame_sdk','Systems/DeviceOS/Desk'){
    New-Item -ItemType Directory -Force "$source/$folder" | Out-Null
}
Set-Content "$source/Data/Devices/models.json" '[]'
Set-Content "$source/project.godot" 'fixture'
Set-Content "$source/presentation/old.gd" 'fixture'
Set-Content "$source/assets/class.glb" 'fixture'
Set-Content "$source/assets/keep.png" 'fixture'
Set-Content "$source/assets/skip.blend" 'fixture'
foreach($name in 'screen.gd','bindings.gd','bindings.json'){
    Set-Content "$source/Systems/DeviceOS/Desk/$name" 'fixture'
}
& "$root/UE5/StageRounds.ps1" -Source $source -Saved $work
Rename-Item -LiteralPath "$source/presentation/old.gd" -NewName new.gd
Set-Content "$stage/assets/class_desk.png" 'generated'
Set-Content "$stage/assets/class_desk.png.import" 'generator_parameters={}'
Set-Content "$stage/assets/keep.png.import" 'metadata'
Set-Content "$stage/presentation/old.gd.uid" 'stale'
New-Item -ItemType Directory "$stage/tests" | Out-Null
Set-Content "$stage/tests/keep.gd" 'test'
& "$root/UE5/StageRounds.ps1" -Source $source -Saved $work
foreach($file in 'assets/skip.blend','presentation/old.gd','presentation/old.gd.uid'){
    if(Test-Path "$stage/$file"){throw "Unexpected staged file $file"}
}
foreach($file in 'Data/Devices/models.json','assets/class_desk.png','assets/class_desk.png.import','assets/keep.png.import','presentation/new.gd','tests/keep.gd','systems/DeviceOS/Desk/screen.gd','systems/DeviceOS/Desk/bindings.json','systems/DeviceOS/Desk/bindings.gd'){
    if(!(Test-Path "$stage/$file")){throw "Missing staged file $file"}
}
if((Get-ChildItem "$work/RetiredRounds" -File -Recurse).Count -ne 2){throw 'Archive mismatch'}
Write-Output 'PASS stale files isolated, metadata and tests preserved'
