# PlayableRounds · UE 5.8

以 feat/playable-rounds 的 b1a1a80 为基线。原教室由 Godot 4.5.1 渲染，UE5 接收画面并发送键鼠输入。Phase 2.5 Host 调用 C++20 模拟和设备核心，供电、温度和网络返回原回合。原网页游戏、WebView 和音频不随此入口启动。

Windows 11、PowerShell 7、Node 24、Git LFS、VS 2022 C++、UE 5.8。将 Godot 标准版的 console 和 GUI 可执行文件放在一起，设置 GODOT 指向 console.exe。首次编译从仓库根执行

~~~powershell
git lfs pull
./UE5/Run.ps1 -Build
~~~

本机已编译，直接运行 **./UE5/Run.ps1**。可用 -Engine 指向其他 UE 5.8 Engine 子目录。一次启动一个实例。原工程资源复制到 Saved/Playable，不要在缓存内编辑。启动时自动将受管目录内多余的旧文件移至 Saved/RetiredRounds。保留 .godot 导入缓存和 tests。UE5 连接、首帧和回放各阶段耗时记录在 Saved/Playable/ue.log，搜索 RoundsBridge 查看。

Enter 开始，1 回课桌，F 聚焦，2 看手机，Tab 俯视，I 显示操作面板，H 隐藏。T 在电脑位置切换平板画面，O 切换原设备界面。点击应用打开。Blockfall 使用方向键、Z 旋转、空格落底、C 暂存。编辑笔记时 I/O/T 输入文字，Esc 退焦后再切换，H 随时隐藏。鼠标右键拖动转头。

桌面默认使用 MacBook Pro 14 M4，启动参数 `-Laptop air` 切换 M2 Air。参见[机型、交互和性能依据](../Docs/Device/MAC_DESKTOP.md)。

## 两条运行路径

Run.ps1 显式指定 Entry 和 RoundsMode，使用 127.0.0.1 临时端口、1280×800 RGBA8 动态纹理，设备端每 50 ms 一步。回环连接无认证，只用于可信开发机。尚未实现原教室原生 UE 关卡或独立打包。设备页面和按键通过原机位的屏幕射线映射。平板复用电脑显示面，三块独立屏幕的测试在设备实验场景进行。

直接打开 uproject 或运行 ./UE5/Tools/Cablefield.ps1 Play 进入旧原生 Classroom 和 CablefieldMode，用于检查原生系统和资产，不会启动 Godot。两种模式不共享存档，不同时运行两套回合模拟。UE5/docs 保留早期记录，当前结论以 [复测报告](../Docs/Device/TEST_REPORT.md) 为准。

- [设备与模型](../Docs/Device/PRESENTATION.md)
- [应用开发](../Docs/Device/APPLICATION_SDK.md)
- [原生资产来源](ArtSource/README.md)
