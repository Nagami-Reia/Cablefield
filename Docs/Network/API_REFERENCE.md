# UE5 接入边界

当前使用普通 C++20，对象由调用方持有，所有调用限同一模拟线程。先创建 Net，再创建 Apps，最后一次推进结束前保持两者存活。

```cpp
#include "faults.hpp"
#include "apps.hpp"
#include "diag.hpp"
Net sim(config(),42);
Apps apps(sim,profiles());
apps.request(100,"online_game");
sim.run(1000000);
auto state=sim.report();
```

游戏层适配建议如下。表内名称是未来接口约定。

|接口|当前数据源|
|---|---|
|GetConnectionState|up(id) 判断本地接入，远端另探测|
|GetDownloadThroughput / GetUploadThroughput|两次 nodes.rx / tx 字节差乘 8 除以微秒差|
|GetLatency / GetJitter / GetPacketLoss|ping 的 rtt_ms、jitter_ms、loss，未收到响应时延迟为空|
|GetSignalStrength / GetNetworkQuality|客户端无线边 rssi、quality，另列传输观测|
|SubmitApplicationTraffic|Apps::request，或 Net::send|
|RegisterClient / UnregisterClient|启动时通过 clients、first_client 配置，动态增删尚未实现|

Net::after 使用相对微秒，run 使用绝对微秒。ping、speedtest、traceroute 会主动推进时钟，避免在事件回调内嵌套调用。游戏只提交输入并读取报告。trace 需传入有效输出流，结束时可传 nullptr。
