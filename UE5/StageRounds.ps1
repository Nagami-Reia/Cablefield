param([Parameter(Mandatory)][string]$Source,[Parameter(Mandatory)][string]$Saved)
$ErrorActionPreference='Stop'
$Source=(Resolve-Path -LiteralPath $Source).Path
$Saved=(Resolve-Path -LiteralPath $Saved).Path
$stage=Join-Path $Saved 'Playable'
$archive=Join-Path $Saved ("RetiredRounds/"+[guid]::NewGuid().ToString('N'))
$folders=@{
    'Data/Devices'='Data/Devices'
    'presentation'='presentation'
    'simulation'='simulation'
    'assets'='assets'
    'content'='content'
    'systems/macos'='systems/macos'
    'systems/minigame_sdk'='systems/minigame_sdk'
    'systems/DeviceOS/Desk'='Systems/DeviceOS/Desk'
}
function Confirm-StageDirectory([string]$Path) {
    if(Test-Path -LiteralPath $Path){
        if((Get-Item -Force -LiteralPath $Path).Attributes -band [IO.FileAttributes]::ReparsePoint){
            throw "Unexpected link in runtime cache $Path"
        }
    } else {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
}
Confirm-StageDirectory $stage
Confirm-StageDirectory "$stage/Data"
Confirm-StageDirectory "$stage/systems"
Confirm-StageDirectory "$stage/systems/DeviceOS"
Copy-Item -LiteralPath "$Source/project.godot" -Destination $stage -Force
foreach($folder in $folders.Keys){
    $from=Join-Path $Source $folders[$folder]
    $to=Join-Path $stage $folder
    Confirm-StageDirectory $to
    $expected=@{}
    foreach($file in Get-ChildItem -LiteralPath $from -File -Recurse){
        if($folder -eq 'Data/Devices' -and $file.Name -ne 'models.json'){continue}
        if($file.Name -like '*.blend*' -or $file.Extension -eq '.py'){continue}
        if($folder -eq 'systems/DeviceOS/Desk' -and $file.Name -notin 'screen.gd','bindings.gd','bindings.json'){continue}
        $rel=[IO.Path]::GetRelativePath($from,$file.FullName)
        $expected[$rel]=$file.FullName
    }
    # Godot extracts embedded textures next to their GLB. The imported scene
    # references their UIDs even when the original project only ships the GLB.
    $models=@($expected.Keys | Where-Object { $_ -like '*.glb' })
    foreach($file in Get-ChildItem -LiteralPath $to -Recurse -Force){
        if($file.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Unexpected link $file"}
        if($file.PSIsContainer){continue}
        $rel=[IO.Path]::GetRelativePath($to,$file.FullName)
        if($expected.ContainsKey($rel)){continue}
        if($file.Extension -in '.uid','.import' -and $expected.ContainsKey($rel.Substring(0,$rel.Length-$file.Extension.Length))){continue}
        if($models.Count -and $rel -match '\.(png|jpe?g|webp)(\.import)?$'){
            $image=$rel -replace '\.import$',''
            $meta=Join-Path $to "$image.import"
            $owners=$models | Where-Object { $image.StartsWith($_.Substring(0,$_.Length-4)+'_') }
            if($owners -and (Test-Path -LiteralPath $meta) -and (Select-String -LiteralPath $meta -Pattern '^generator_parameters=' -Quiet)){continue}
        }
        $backup=Join-Path $archive "$folder/$rel"
        New-Item -ItemType Directory -Path (Split-Path $backup) -Force | Out-Null
        Move-Item -LiteralPath $file.FullName -Destination $backup
    }
    foreach($rel in $expected.Keys){
        $dest=Join-Path $to $rel
        New-Item -ItemType Directory -Path (Split-Path $dest) -Force | Out-Null
        Copy-Item -LiteralPath $expected[$rel] -Destination $dest -Force
    }
}
