# 诊断测量

ping、traceroute 和 speedtest 接受正在运行的 Net 实例。同步调用会推进同一微秒时钟，原有应用和故障事件继续运行。所有探测只在虚拟拓扑内传递。诊断绕过应用的 DNS 和租约状态，使用节点 ID 寻址。

- ping 的 64 字节 Echo 请求与应答各自经过路由与排队。输出 samples_ms 按发送顺序排列，超时为 null。loss 是请求未按期收到应答的比例。rtt_ms 是成功样本平均值，jitter_ms 为相邻成功样本往返时间的绝对差均值，样本不足时为 null。
- traceroute 从 TTL 1 开始。中间节点耗尽 TTL 后沿返程发送超时消息。每跳探测一次，等待一个超时窗口，回应中断保留空值。reached 表示目标确实回包。这里交换机和 AP 同样占一跳。
- speedtest 依次运行基线、下载、上传。每个负载阶段启动固定数量的并行发送槽，首帧分散在预热期，之后由回程 ACK 或超时释放槽位。每次释放发送新帧。这是独立的闭环负载发生器，没有采用 TCP 拥塞控制。mbps 为测量窗口内送达的有效载荷字节数乘 8 除以窗口微秒数。data_loss 统计包含预热期在内、阶段结束后一个超时内仍未送达的数据帧比例。loss 专门统计探测丢失。背景应用可能使基线本身也处于负载中。

场景可选 diagnostics 对象默认值如下，client 和 server 默认使用场景 first_client 与 server。

```json
{"probes":10,"max_hops":32,"frame_bytes":1500,"header_bytes":60,
 "download_window":150,"upload_window":264,"interval_us":80000,
 "timeout_us":250000,"warmup_us":150000}
```

采样间隔和超时为正，时间最长 60 秒，探测次数和窗口最多 10000，最大跳数 255。窗口过小会受往返时间限制，过大会引入排队和丢包。单次默认测速占用 3450000 微秒。CLI 输出随场景与种子变化。
