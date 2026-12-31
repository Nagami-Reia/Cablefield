# 原工程资产补齐

- 两根线各有盘绕和展开 Blender 文件。运行时 UE 资产在 Content/Cablefield/Infrastructure，五份 GLB（含空屏笔记本）在仓库 Systems/DeviceOS/Models。课桌和教室沿用 assets/models/gltf 原件。
- Blender 5.3 后台运行下列 PowerShell 命令可从两份盘绕源文件重建本机 FBX。原脚本在法线贴图写出前导出 Jacket，导致丢失 Interlock。本目录已调整写出顺序。FBX 含导出机路径，因此只在本机生成。
- 收音机沿用原工程的本地保留方式，位于 UE5/.local/ArtSource/Bandline_R02。其 .blend 及两张预览按 SHA256.txt 核验，不随 Git 分发。该模型尚未在教室生成实体。
- 此处不重导已有 UE 材质。两份 import_ue.py 会写入同名资源，首次建库时先处理 WhiteCable 再处理 MagSafe3。

在 UE5/ArtSource 目录执行，确保 blender 在 PATH 中。

~~~powershell
$env:CF_FBX_ONLY='1'
try {
    foreach ($kind in 'WhiteCable','MagSafe3') {
        Push-Location $kind
        try {
            blender -b --factory-startup --disable-autoexec "$kind.blend" --python-exit-code 1 -P extend.py
            if ($LASTEXITCODE) {throw "Export failed for $kind"}
        } finally { Pop-Location }
    }
} finally { Remove-Item Env:CF_FBX_ONLY }
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P validate.py
~~~

验证覆盖 5 份 GLB 和 4 份线材 Blender 文件，并按存在情况检查 6 份 FBX 和收音机。检查项为网格非空与外部贴图可解析，不包含游戏内交互。
