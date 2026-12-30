# CF-NET-001 独立模拟器

C++20 库 network 不访问网络套接字，不依赖游戏引擎或 Python。Net 的最小堆按微秒和插入序号排序，同刻事件稳定，run(t) 包含 t。重复调用可固定步采样。暂停后保留待执行事件。随机流按 seed 分别异或 123、456、789 初始化 MT19937，分管故障、链路与流量。墙钟只用于性能评测。

Net 承担调度、路由、链路服务和统计。Apps 生成请求、维护租约和连接。Diagnostics 使用同一 send 接口。Tools/cli.cpp 编排有背景流量或无背景流量的实验。replay 重建报告中的配置、手工故障和种子，再比较完整 JSON。仅保证相同版本与运行环境，非内存快照。

[拓扑](NETWORK_TOPOLOGY.md) · [包](PACKET_MODEL.md) · [无线](WIRELESS_MODEL.md) · [协议](PROTOCOL_MODEL.md) · [应用](TRAFFIC_MODEL.md) · [诊断](DIAGNOSTICS.md) · [故障](FAULT_MODEL.md) · [限制](KNOWN_LIMITATIONS.md)
