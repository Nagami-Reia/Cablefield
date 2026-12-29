# v1 · Phase 1 / Phase 2 集成基线 0426fc9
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

## 运行时与限制
- C++20 引入 runtime.hpp 和 mock.hpp，链接 network。scene 可用 J::parse(std::ifstream("Data/Simulation/room.json"))。Runtime(scene,seed,cfg) 的可选第三参数为完整网络配置。DeviceId、PortId、CableId、StripId、CircuitId、ClientId 是调用方可用的独立类型，JSON 边界按字段校验。actor_id 是外部非空标识，不在这里鉴权。
- advance_to 为绝对时刻，范围 0 到 2^63−1，保留定时器余量。pause(true/false)；advance_wall(delta_us,permille) 按千分倍率转换宿主提供的时长并累积余数。内部不取墙钟。同刻命令与定时器先入先出。取消采用失效标记，pending_event_summary.count 包括待清理的回调。初始化事件先 drain，再以不晚于下一步的节奏转交设备决策。若一批事件跨多个时刻，宿主应按当前模拟时间提交响应，避免回填历史。
- room.json 中 wall1、wall2 是 grid 的输出端。devices 的值为初始 W，dwell/cooldown 为微秒。200 W 回路、180 W 插排用于分别触发累计与瞬时限载。超出插排额定时整个下游断供，负载降低自动恢复。回路持续严格超限到期跳闸，冷却后手动复位，仍超限会重新累计。仅是游戏测试数值。设备层决定是否靠电池继续运行。
- 端口归属唯一，每个受电实体至多一个输入。路线最多 256 个中间点。矩形为 [xmin,ymin,xmax,ymax]。crossing 为内部相交，crowded 为线段最小距离不大于 near_m，entangled 为启用规则时的交叉，改线重新判定。步行区风险由 trip_probability 给出，样例取 1 便于复验。遍历命令每条受影响线缆独立抽取，结果不直接操作角色。无效路线、环路及占用在副本上拒绝。
- 设备按场景 ID 字典序映射到 first_client 起的预分配池，默认 20，场景生命周期内固定。按客户端数字 ID 设置 cfg.radios 的 nic、distance、wall_db 等，增强由宿主调整配置或发 Roam(device_id,ap)。切换后等待 reconnect_us。SetClientEnabled(false) 释放租约并取消该客户端任务，链路上已有帧仍可排空。Fault 指定模拟节点，恢复还需 reconnect_us。同刻多条 Fault 可表达联合故障。连接位表示无线接入，ISP 故障时 LAN 仍可用。
- 每次 RequestTraffic 附加一次模拟 ECHO 探测，会占用链路。NetworkSample 独立于 RequestFinished 发布。窗口内成功探测平均往返为 rtt_us，loss 为超时探测占比，bps 为成功完成的应用下载字节乘八再除窗口秒数。无对应样本为 null。debug() 含故障时间线、节点、应用计数及快照。禁止在游戏步进调用同步诊断。
Phase 2 在 RequestTraffic.payload 附加可选 app_instance_id。cause_id 原样回传 command_id，设备按此匹配实例，旧客户端可省略该字段。MockDevice 为无电池示例。有电池 adapter 只根据设备状态提交 SetClientEnabled。mock 网络显式注入结果，不生成随机 RTT。处理完当前时刻的输入再推进硬件，按时间切分步内 SupplyChanged。
