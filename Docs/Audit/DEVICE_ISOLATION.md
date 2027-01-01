# 课堂设备模拟隔离

对应 PLAYABLE_BASELINE.md 中的双时钟、桥接重置、充电推断与跨设备网络问题。

| 数据 | 在线所有者 | 课堂职责 |
|---|---|---|
| 时间 | RoundController.round_elapsed | TCP 每 50 ms 一步，每包最多五步，余量保留。HTTP 直接发送课堂毫秒，不再加速。开机预热独立。 |
| 电池、功耗、温度和降频 | Fleet 的各 Device | 投影快照。充电宝和散热垫在启动时配置一次。 |
| 供电 | C++ 分配各端口功率 | 课堂断路器只统计外供瓦数。保留基础 3.2 A，暂按 10 W 对应 1 游戏安培。设备消耗、充电和热量不再叠加。 |
| 网络 | C++ Net | 课程及稳频只更新无线跳的额外单程延迟和丢包参数。显示当前设备实测值，无样本显示 —。 |

重开和换课均新建设备会话，保留课程控制器提供的升级。旧回复按课次丢弃。TCP 失联退回本地模拟，重新启动才能恢复 TCP。HTTP 在后续同步时可重新接管。旧桌面没有应用负载协议，只保留笔记本 Relay 探针，不自动启动计算应用。离线公式只覆盖原稿笔记本和手机。

## 回归

- 修改 C++ 后先用 Tools/build_phase2_bridge.ps1 重建。UE5/Run.ps1 同样检查源码时间。
- node tests/round_devices.mjs 覆盖三屏、供电、休眠、换课及同种子无线延迟对照。单程附加 1 ms 和 20 ms 分别测得 RTT 14.553 ms 和 52.499 ms。
- node tests/classroom_http.mjs 覆盖旧桥时钟、断电、网络归属和重置。
- Godot 4.5.1 无头运行 tests/device_isolation.gd、run_sim_tests.gd、round_input.gd、shop_desktop_regression.gd 通过。基础模拟 64 项通过。
- Release CTest 排除 A13 后 7 组通过。UE5/Run.ps1 -Capture 通过七帧截图及应用输入检查。未复测 A13 长测。
