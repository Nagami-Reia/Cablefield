# 手机系统 v0.1 验收记录

基线 d1192b60b14d76c21646dd06f79b819816561295。Node.js 24.24.0，macOS arm64。规则测试不需要游戏引擎、C++ 或第三方 JS 库。真实网络测试运行 C++20 Device Bridge，使用原有 nlohmann/json 和 Catch2 头文件。本机未安装 CMake，实际用 Apple Clang 的 -std=c++20 -O2 直接编译 Network/src 下四个编译单元并链接 bridge.cpp、Simulation/tests.cpp、Simulation/stress.cpp 和 Network/tests，宏 DATA_DIR 指向 Data/Network，ROOM 指向 Data/Simulation/room.json。以下为仓库标准构建复测入口；未运行 CMake/CTest 驱动本身。

```sh
node Systems/School/tests.mjs
cmake -S Systems/Device -B build/phone -DCMAKE_BUILD_TYPE=Release
cmake --build build/phone --config Release --parallel 4
B=build/phone/device-bridge
node Systems/School/bridge-tests.mjs "$B"
CYCLES=6 node --expose-gc Systems/School/stress.mjs
CYCLES=6 node --expose-gc Systems/School/stress.mjs "$B"
ctest --test-dir build/phone -C Release --output-on-failure
node Systems/DeviceOS/course.mjs "$B"
node Systems/DeviceOS/stress.mjs "$B" 1 10
```

多配置生成器将 B 改为 Release 子目录下的可执行文件。单轮负载默认 CYCLES=1。

|场景|结果|断言或测量|
|---|---|---|
|P01|通过|申请材料、携带和使用权分离，撤销审批|
|P02|通过|正常上交关机，启动、开热点均被拒绝，无违规计数|
|P03|通过|正常放学归还，教师保管拒绝提前取回|
|P04|通过|手机实际开机，未提交证据不处罚，仅报告也不处罚|
|P05|通过|班主任保管至日序 4 放学|
|P06|通过|同一学生换课、换日、换机后第二次至日序 109，显式换学期才重置|
|P07|通过|重复 command_id、同一证据不同确认命令、独立使用计数|
|P08|通过|班主任与活动审批、设备、时间、用途、到期及主动结束|
|P09|通过|课堂来源解锁后学校限制仍在，学校退回后损坏仍在|
|P10|通过|保管箱故障报告、维修角色、禁止擅取|
|P11|通过|假日提前、周末拒绝、七日计算、日序跳转、暂停、微秒边界|
|P12|真实桥接通过|种子 42，两个下载客户端共用 AP 20，手机另发在线游戏流量。虚构下行 1 Mbps，2 秒共 220016 B，低于 250000 B；两条无线边均收到字节|
|P13|真实桥接通过|相同初始设备、供电及流量。对照 1.51 W、23.177 °C，热点传输 3.71 W、23.311 °C。终点电池分别为 9.109900 与 9.109886 Wh，均在充电|
|P14|真实桥接通过|关机、信号丢失、入箱、耗尽、确认没收五组均发两次断连。桥接耗尽为注入截止电量；纯 Node 另测自然跨过截止值|
|P15|真实桥接通过|校园路径蜂窝计量为零。回退后 d1 接回 AP 10，新请求成功，原蜂窝账本不再增长|
|P16|双层通过|独立注入 18 B 自用上行、900 B 共享下行，重复不计。真实上下行分别 8142 和 220016 B，逐项核对 C++ 有向边|
|P17|双层通过|纯 Node JSON 保存恢复权限、历史、计量并继续。真实会话 1.6 秒下载未完成时保存，加载后两端推进至 2.1 秒，字节继续增加且全快照深比较一致|
|P18|已运行部分通过|见下方；浏览器 D15 未测|
|P19|两层短程负载通过|见下方；不证明无限运行内存恒定|

## 回归范围

纯 Node 15 个用例。Phase 1 Network 17 个用例、71 项断言，Simulation A01–A12，A13 共 31 组，20/50/100 客户端各 10 种子，500 客户端 1 组短测。Phase 2 运行 Device/tests.mjs D01–D14 和 Device/stress.mjs 10 种子。Phase 2.5 运行 DeviceOS/course.mjs 种子 71，2700 秒，1350 请求；DeviceOS/stress.mjs 种子 1–10，每组 50 台设备、2700 秒、13500 请求，无失败。未启动浏览器 D15、Godot 或 UE5。

## P19 分层记录

各层分别运行种子 1–10，重复六轮。每种子新建 50 名匿名学生、50 部手机、50 台笔记本，日序 0、1、2、3、4、7。纯规则仅推进边界；真实组每上课日推进 2.25 秒，混合上交、漏交确认、越权归还、开机、关联、真实在线请求、日终回退。与完整 45 分钟 DeviceOS 回归分开。每种子结束后请求 GC，以下是各轮末 JS heapUsed。跨进程比较不会混合 C++ RSS。

- 纯规则每轮确认 578 次，拦截 1100 次提前归还，计量 0 B。六轮合计场景执行时间 563 ms。轮末堆占用（MiB）为 5.108、5.112、5.113、5.112、5.116、5.114。

- 真实桥接每轮确认 578 次，拦截 1122 次提前归还，计量 764928 B。六轮合计场景执行时间 27414 ms。轮末堆占用（MiB）为 5.786、5.795、5.795、5.807、5.820、5.809。
  C++ 单进程最高 RSS 为 9440 KiB，逐种子核对蜂窝链路字节。

六轮未触发负计数、越权归还、悬空路径或用量不一致断言。堆占用小幅波动，未发现与重复次数成比例的增长。每个种子均独立释放会话，不代表同一长期存档的历史数据不会增长。保存与重放、无线信号和服务依赖的限制见 PHONE_CONTRACT.md。
