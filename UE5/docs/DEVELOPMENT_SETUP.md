# 在 Windows 上运行

本机从项目根双击 Play.cmd。它使用已安装的 UE 5.8 和本地编辑器 DLL，缺少 DLL 时先构建。打开 Cablefield.uproject 可进入编辑器，Play 后出现动态人物和设备。直接打开未打包的 Binaries/Win64/Cablefield.exe 不属于已验证启动方式。

## 新设备复现

1. 用 Epic Launcher 安装 UE 5.8.4，保留 Windows 组件、引擎源码与 Python。准备 VS 2022 Build Tools 17.14，组件 Microsoft.VisualStudio.Workload.VCTools、Microsoft.VisualStudio.Component.VC.Tools.x86.x64、Microsoft.VisualStudio.Component.Windows11SDK.22621、Microsoft.Net.Component.4.8.SDK。仅安装 Windows SDK 会缺少 SwarmInterface 所需的 NetFxSDK。
2. 准备 Git 与 Git LFS、Blender 5.3。脚本默认用 UE 自带 Python 3.11。当前迁移分支仅存在本机。迁移至其他电脑时从本地仓库完整克隆，确保源端 .git/lfs/objects 可读。原 GitHub main 不含此次交付。
3. 在 PowerShell 中执行以下命令，非默认位置需为脚本传入 -Engine 指向 Engine 目录。

```powershell
git lfs install --local
git lfs pull
.\Tools\Cablefield.ps1 -Mode Verify
.\Tools\Cablefield.ps1 -Mode Test
.\Tools\Cablefield.ps1 -Mode Play
```

Test 会重建编辑器目标并启动 1280 × 800 图形回归，需关闭同项目编辑器以免 DLL 被锁。Build 只编译编辑器目标。复验数据转换可用 Python 运行 Tools/convert.py 并检查 git diff -- Content。Blender 审计脚本要求相邻 GodotAudit 工作树。地图已经随仓库保存，Tools/classroom.py 只用于空内容工程生成，不会覆盖同名地图。

## 操作

|按键|作用|
|---|---|
|WASD / E|移动 / 把附近插排移到脚下|
|1 / C / R|切换墙端 / 插排端 / 冷却后复位|
|Tab / H / B|切换设备 / 紧急隐藏与恢复 / 稳频|
|方向键 / P|手机贪吃蛇转向 / 暂停或继续|
|空格 / T / N|能量冲击 / 重开 / 胜利后下一课|
|F3 / F5 / F9|调试与导航 / 保存 / 恢复|

键位在 DefaultGame.ini 的 Cablefield.Keys 中按默认键名覆盖。冲突时先注册者保留，后者警告并跳过，底部提示仍为默认键。
