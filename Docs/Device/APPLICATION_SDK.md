# DeviceOS 应用接入

注册表在 Data/Apps/profiles.json，对照 profile.schema.json。Systems/Device/catalog.mjs 负责校验，DeviceOS/host.mjs 负责按机型、窗口尺寸、方向、输入方式和性能选择应用。设备由 instance_id 索引，窗口由 viewport_id 标记。UI 只提交动作，不能自行修改电量、网络、经济或教师 HP。

以添加一个计时器为例。在 profiles.json 复制 notes 的结构，给 app_id、entrypoint 填写 timer，指定最小视口、负载、离线策略和可支持的设备。在 host.mjs 的 compatible 白名单加入 timer。在 games.mjs 的 create 中初始化 elapsed，在 tick 的应用分支累加宿主传入的微秒增量，通过 input 处理 Reset。状态只存可序列化字段。最后在 Desk/screen.gd 的图标、颜色、窗口分支注册 timer，测试最小尺寸、失焦、休眠和重开。此例是扩展说明，未注册为当前应用。

以下是操作已有实例的示例。在仓库根执行 Node ESM，先编译设备桥。

~~~js
import { Host } from './Systems/DeviceOS/host.mjs';
const host = new Host('external/phase2/device-bridge.exe');
try {
  host.act('d1','PowerOn');
  for(let n=0;n<13;n++) await host.step();
  host.act('d1','open','blockfall');
  const instance=host.view('d1').windows.blockfall.viewport_id;
  host.act('d1','input','blockfall',{instance,key:'Z'});
  host.act('d1','input','blockfall',{instance,key:'Fire'});
  console.log(host.view('d1').cores.blockfall.board.steps);
} finally {host.close()}
~~~

得分和进度由 Host.mutate 生成事件。Host.record 使用当前会话递增的 event_id，消费端跨会话去重时需带会话标识。rounds.mjs 消费事件但不发放奖励。游戏关闭后重开仅保证当前宿主会话内恢复，未提供跨进程持久存档。Standalone/Blockfall 的核心和 DeviceOS/blockfall.mjs 由 verify.mjs 对比，改动需同步。
