# PlayableRounds · UE 5.8 过渡版

从 feat/playable-rounds 的 b1a1a80 直接派生。继续在原 presentation、simulation、Systems 和 assets 中修改，启动时复制运行资源到 UE5/Saved/Playable。删除或改名源资源后请先清理该生成目录，避免使用旧缓存。一次运行一个实例。

Windows、PowerShell 7、UE 5.8 C++ 编译环境和 Godot 4.5.1 标准版（console 与 GUI 版放在一起）。从仓库根目录执行

```powershell
$env:GODOT='C:\Tools\Godot_v4.5.1-stable_win64_console.exe'
./UE5/Run.ps1 -Build
./UE5/Run.ps1 -Capture
```

可用 -Engine 指向 UE 安装的 Engine 子目录。首次编译后直接运行 ./UE5/Run.ps1。Enter 开始，1 回课桌，F 聚焦笔记本，2 看抽屉，Tab 切换俯视，H 隐藏，C 插拔，4 使用攻击。关闭 UE 窗口时启动脚本清理子进程。

## 实现边界

UE 的 Entry 关卡运行 ACablefieldMode 和 ARoundsHUD。Godot 原场景仍负责三维模型、相机、UI 和回合模拟。UE 经 127.0.0.1 临时端口读取 1280×800 RGBA8 帧并上传动态纹理，按等比缩放后的坐标转发输入。每帧收到 next 后才发送下一帧。未做原生关卡、独立打包、音频、WebView 或 Phase 2 服务自启动。仅在可信本机开发环境运行，回环连接无认证，帧回读存在开销。单独打开 uproject 不会启动 Godot。

## 验证

-Capture 从 UE 端按序发送 Enter、F、2、Tab，检查 Saved/Round0.png 到 Round4.png 均有更新。仍需目视核对标题、课桌、笔记本、抽屉、俯视。按键脚本不覆盖真实鼠标命中或所有组合键。日志位于 Saved/Playable。

本机原分支回归测试 63 项通过，1 项失败。隔离目录排除了 vendor 和 addons，故第三方 Stronghold 文件存在性断言失败。保留原测试不变。启动一次后可复测

```powershell
Copy-Item tests UE5/Saved/Playable -Recurse -Force
& $env:GODOT --headless --path UE5/Saved/Playable --script res://tests/run_sim_tests.gd
```
