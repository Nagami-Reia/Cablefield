# v1 candidate · 等待 Phase 2 对齐后冻结
## Actual Baseline
origin/main 709fcb81d0fcd6e588a2df48ed425a7cab40a2e0，origin/feat/playable-rounds 76b774e70fc194410b92f9e2df7b1a3c9fdfea18 与审计一致。无整支合并。Windows x64 MSVC 19.44 Release CMake 3.31.6 原 Systems/Network/nettests 实测 17/17，71 条断言。Tools/cli.cpp 同步诊断仅限实验。Data/Network 与 Net、Apps 保持权威。原型 simulation/power_grid_sim.gd 的过载累计与冷却映射为抽象 W 和微秒。device_sim.gd 的电池热量留给设备层。wifi_sim.gd 的波动与 8/12 秒规则不移入内核。

## 最小调用
```cpp
Runtime sim(scene,42);
MockDevice laptop{"d1"};
auto result=sim.submit(laptop.demand(0,60));
sim.advance_to(50000);
auto events=sim.drain_events();
auto state=sim.snapshot();
```
单线程。场景 ID 为非空字符串，命名空间按实体类型分离，已移除线缆 ID 作废。时间 uint64 微秒。Net 堆统一按时间、同优先级 FIFO 调度，命令内先拓扑再供电，立即发布派生事件。无事件递归回调。accepted 表示入队，最终以 CommandFinished.payload.reason_code 判定，OK 为成功。重复 ID 拒绝。cause_id 为根命令或 init。重放需相同构建、配置、seed、提交及步进顺序。快照只读，含 schema_version/sim_time_us/power/cables/network/pending_event_summary。暂停不推进，倍率由宿主换算目标时间。

## payload
- SetPowerDemand(device_id, watts)，SetStripEnabled(strip_id, enabled)，ResetCircuit(circuit_id)。SupplyChanged 的 entity_id 为设备，含 available/delivered_w/reason。Device 决定功耗及断电策略。mock.hpp 演示无电池策略，宿主在同刻转交 react 结果。
- PlaceCable(cable_id,type,length_m,owner_id)，ConnectPort(cable_id,end,port_id)，DisconnectPort(cable_id,end)，RemoveCable(cable_id)，RouteCable(cable_id,path_points)，ActorTraversedZone(zone_id)。end 0 输出、1 输入，二维米制中间点，端点由端口坐标补齐。
- SetClientEnabled(device_id,enabled)，RequestTraffic(device_id,profile)，Fault(node,duration_us)。仅 Network 写 ConnectionChanged/NetworkSample/RequestFinished，应用结果不修改游戏分数。
