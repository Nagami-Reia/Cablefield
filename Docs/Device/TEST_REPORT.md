# PlayableRounds 集成交叉核验

基线 b1a1a80，前置 PR #1、#2 已在原分支历史。Windows 11 x64、Core Ultra X7 358H、32 GB、Arc B390、MSVC 14.44、UE 5.8 DX11、Godot 4.5.1、Node 24。主入口和实验场景复用同一 Host。未在其他机器或打包版验证。

|范围|结果与证据|
|---|---|
|O01–O03|注册表、兼容性及机型限制通过 DeviceOS 和 Devices。|
|O04–O05|原游戏参考行为、得分、重启及实例隔离通过。独立 Blockfall 测试及核心对比通过。|
|O06–O08|电脑窗口、平板旋转分屏、手机单前台通过。|
|O09–O10|多应用预算、笔记输入、后台暂停及会话内恢复通过。|
|O11–O12|实验场景三块屏幕的 UV、聚焦及拖拽通过。UE 课堂七帧截图及 [Blockfall 动作](UE_INPUT.txt) 通过。未穷举所有 DPI。|
|O13–O15|电源、网络故障与恢复、降频和冷却通过。额外 TCP 测试核验三个设备共同断电与网络单位，Godot 测试核验休眠与 I/O/T。|
|O16–O17|多设备同时运行、实例及会话内事件 ID 测试通过。未接入跨会话奖励。|
|O18|[三设备 2700 秒](O18.json) 通过。种子 71，54000 个 50 ms 步。真实 Star 和 Snake 游戏核心，电脑和平板另开笔记，真实 C++ 供电、网络、IPC，无渲染。55960 事件，1350 请求，丢包 8。|
|O19|[CTest 8/8](O19.txt)，涵盖 A01–A13、网络和设备回归。原 Godot 隔离套件 **63 通过、1 失败**，因启动目录不复制 vendor，Stronghold 文件存在性断言失败。未运行网页游戏。|
|O20|100 次开关和三屏生命周期通过。[实验场景采样](LAB.txt) 平均 82.4 FPS、P95 11.49 ms、静态内存峰值 107590665 字节、模拟速率 1.013。短时采样，不代表 UE 性能或整机峰值。|
|O21|[十个种子](O21.jsonl) 全部到 2700 秒，50 台设备，40 compute 和 10 relay，每秒推进一次 Fleet，真实设备、IPC、供电和 C++ 网络，未渲染、未启动小游戏核心。合计 135000 请求、0 失败、0 丢包、844550 事件。Node 和 C++ 进程各自峰值 91396、7296 KiB。|
|O22|[主入口](../../UE5/README.md) 编译、启动和退出通过。[原生 9 项](UE_TESTS.txt) 通过。完整原生迁移、独立打包和第三方运行时仍未验收。|

## 复现

在仓库根设置 GODOT 为标准版 console 可执行文件。可选浏览器测试需传入本地 playwright-core 的 index.mjs。

~~~powershell
./UE5/Run.ps1 -Build -Capture
./UE5/Tools/Cablefield.ps1 Test
node Standalone/Blockfall/test.cjs
node tests/round_devices.mjs
node Systems/DeviceOS/verify.mjs external/phase2/device-bridge.exe
node Systems/DeviceOS/course.mjs external/phase2/device-bridge.exe
node Systems/DeviceOS/stress.mjs external/phase2/device-bridge.exe 1 10
node Systems/DeviceOS/play.mjs --capture
Copy-Item tests UE5/Saved/Playable -Recurse -Force
foreach($case in 'compare_minigames','round_input','run_sim_tests'){
    & $env:GODOT --headless --path UE5/Saved/Playable --script "res://tests/$case.gd"
}
cmake -S Systems/Device -B external/check "-DPLAYWRIGHT_ENTRY=$env:PLAYWRIGHT_ENTRY"
cmake --build external/check --config Release --parallel 4
ctest --test-dir external/check -C Release --output-on-failure
~~~

三位子智能体分别负责设备、模型和差异审计，再互查输入、路径、导入元数据和运行时。两位在最后补测前触及限额。主线程补测了 TCP 供电、网络单位、休眠和笔记快捷键。4 份 Blender 源文件及 5 件 UE 导入资产已去除本机目录。对基线既有资源未重写历史。
