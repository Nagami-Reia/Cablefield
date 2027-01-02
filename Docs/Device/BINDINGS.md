# 课堂设备匹配

[挂点清单](../../Systems/DeviceOS/Desk/bindings.json) 同时供 Node 和 Godot 读取。课堂中的 d1、d2、d3 是当前回合内的实例标识。型号不是实例 ID，名称、数组下标和分辨率均不能代替型号。

|实例|角色|允许型号|系统家族|表现|
|---|---|---|---|---|
|d1|laptop|air 或 mbp14|macOS|按型号适配笔记本|
|d2|tablet|mini|iPadOS|平板面板，课堂模式复用主视口|
|d3|phone|pro16|iOS|抽屉手机|

独立实验室使用通用外壳界面。系统家族用于校验归属，图鉴中的版本示意不自动安装。HTTP 路径只开启笔记本和手机。通用模拟和压力测试仍可单独使用其他机型。课堂中的手机采用 13.942 Wh 估计值，其他调校参数是玩法假设。

## 增加设备

1. 在 Data/Devices/models.json 和图鉴中补齐型号、厂商、屏幕像素、证据。运行 node Docs/Device/Atlas/build.mjs。禁止 tuning 覆盖已有 specs。
2. 核对实际挂点、机身朝向、显示区、输入映射。为对应挂点显式登记型号和原生分辨率。新增平台还需补充系统和渲染适配，不能沿用同分辨率的其他机型。笔记本桌面配置见 Systems/Device/classroom.mjs。
3. 应用兼容性由 Data/Apps/profiles.json 与 Host.compatible 的设备类型、方向、尺寸、输入方式和性能条件决定。每台设备拥有自己的 Shell 和会话记录。屏幕传输使用 screenView，窗口与应用状态必须属于当前应用实例。窗口 ID 不写入可恢复游戏状态。
4. 实例、型号、系统、屏幕、应用或采样时间不匹配时丢弃整批。换机需要重建会话。启动前同步更新两端脚本和清单，旧版桥接数据不兼容。

## 回归

在仓库根目录准备 external/phase2/device-bridge.exe 后执行

```powershell
node tests/device_bindings.mjs
node tests/round_devices.mjs
node tests/mac_samples.mjs
node Systems/DeviceOS/verify.mjs external/phase2/device-bridge.exe
node Docs/Device/Atlas/build.mjs --check
./tests/stage_rounds.ps1
./UE5/Run.ps1 -Capture -Laptop air
./UE5/Run.ps1 -Capture -Laptop mbp14
```

Godot 测试使用已导入的项目及 tests/device_fixture.gd。完整 run_sim_tests.gd 另需原仓库 vendor 目录。UE5 精简启动目录未分发该第三方服务。
