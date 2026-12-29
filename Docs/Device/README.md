# Device Ecosystem · Phase 2

[原型审计及 SHA](BASELINE.md) · [厂商字段对照](SOURCES.md) · [共享契约](../Simulation/CONTRACT.md) · [测试摘录](TESTS.txt) · [原始 D16](D16.jsonl)

## 构建和验收

在仓库根执行。CMake 3.20+、C++20、Node 24。网络库的首次配置仍需要下载原有 SHA 固定的依赖。D15 另需 Edge 及 Playwright Core 1.57，本例安装在仓库外。若省略 PLAYWRIGHT_ENTRY，只注册其余五组。可用 CF_BROWSER 改为已安装的 Chrome 渠道。

```powershell
npm install --prefix ../device-tools playwright-core@1.57.0
cmake -S Systems/Device -B ../devbuild -G "Visual Studio 17 2022" -A x64 "-DPLAYWRIGHT_ENTRY=$((Resolve-Path ../device-tools/node_modules/playwright-core/index.mjs).Path)"
cmake --build ../devbuild --config Release --parallel 5
ctest --test-dir ../devbuild -C Release -V
node Systems/Device/desktop.mjs ../devbuild/Release/device-bridge.exe
```

打开 http://127.0.0.1:4176/ 。单人调试，一个页面驱动一个共享实验场景，请勿开多个标签同时推进。CLI 的设备核心不要求浏览器。选择独立视图以便沿用 Phase 1 C++，不加载 Godot、品牌纹理或专有 UI。Vector 和 Relay 为两个合成负载，展示计算需求与探测反馈。需求可超 100%，实际功率按饱和分配计算。切换 ×100 可快速观察降频。倍率为每次请求的步数，实际展示速度受宿主负载影响。

## 接口

Systems/Device/fleet.mjs 中的 Fleet 是调度入口。Device 为独立状态机。使用当前时刻提交，宿主在推进前将未来命令留在宿主队列。命令按调用顺序执行，重复成功 ID、非法状态和参数返回 accepted=false 及 reason_code。advance 串行调用，微秒时钟由 Phase 1 驱动，JS 端限制在 Number 安全整数内，超过 2^53−1 拒绝，未覆盖 uint64 全域。设备按事件时间分段积分，向外发送的需求在至多 50 ms 步界同步。f.paused=true 会拒绝操作并停止推进。f.drain() 只读出设备事件，advance 返回原始 Phase 1 事件，二者的序号分别计数。设备事件按时间、设备顺序及产生顺序发布。宿主负责保存命令日志并消费事件。

```js
// 从仓库根以 ES module 运行
import {Fleet,Phase1} from './Systems/Device/fleet.mjs'
const bridge = new Phase1('../devbuild/Release/device-bridge.exe')
try {
  const f = new Fleet(bridge)
  await f.advance(0)
  const result = f.submit({command_id:'boot',actor_id:'player',at_us:0,
    type:'PowerOn',payload:{device_id:'d1'}})
  await f.advance(650000)
  console.log(result,f.snapshot()[0],f.drain())
} finally { bridge.close() }
```

真实适配器使用本地 JSON 行管道与长生命周期 Runtime 交换消息，样例绑定 room.json 的 d1/d2/d3，seed 42。设备不生成 RTT。D09 通过 Device.receive 注入带 cause_id 的回执，D13 提供空 exchange 的 Fleet mock，D14 在 tests.mjs 中展示真实链路。RequestTraffic 通过 app_instance_id 标识应用，通过 command_id 匹配回执。NetworkSample 是窗口统计，RequestFinished 是应用结果。超时预算、断网、成功和响应耗时分别在 result、response_us 中读取。关机、睡眠与关闭无线使客户端失效。没收默认也禁用无线，disable_seized 设 0 可保留连接，应用仍暂停。连接线只由外层向 Phase 1 提交。裸机示例使用 capacity_wh: 0。

|范围|已接入的操作与状态|
|---|---|
|DEV-01～05|三类八款 JSON、严格字段校验、按 model_id 查询、证据表、模板与缺省策略|
|DEV-06～10|独立实例、功耗与电池、解析热积分、资源预算、网络消息。设备与应用快照见 Device.snapshot()|
|DEV-11～12|SelectDevice(device_id)、PowerOn、PowerOff、Sleep、Wake。选中设备不暂停其他设备|
|DEV-13～14|SplitView(app_id,other)、LaunchApp、FocusApp、CloseApp。Open/Start 均为启动别名，Pause/Resume 暂停恢复，Stop 关闭。每型号每应用限单实例，tick/receive 负责推进和回执|
|DEV-15～16|HideDevice、RevealDevice、SetBrightness(value 0～1)、SetOrientation(value portrait/landscape)、SetWireless(enabled)、SupplyChanged 输入。visibility 仅供表现|
|DEV-17～18|ApplyDeviceCondition 和 RestoreDeviceCondition，condition 取 damage 或 seized。无教师决策、交易和自动维修|

## 计算口径与扩展

- 容量用 Wh。外供优先运行，差额由电池承担。充入量为 min(剩余 W, max_charge_w) × efficiency × 秒 / 3600，钳位到容量，充满后低于 98% 恢复请求充电。缺省健康度固定 1。供电不足且到 cutoff_wh 关机。电量跨整数百分比才发布 BatteryChanged。
- 温度使用常功率子步解析解，平衡点为 ambient_c + P/k，偏差乘 exp(−k·dt/C)。65°C 降频，54°C 恢复。低电、热和 CPU/GPU/RAM 争用限制性能，再按负载权重分给应用。存储只计负载，不做 I/O 排队。没有真实跑分、充电损耗产热、老化或独立芯片热区。
- 新设备从 Data/Devices/template.json 复制一个对象追加至 models.json，例如将 model_id 改为 lab_09，model_name 改为 Lab 09，保留空 specs 和空 sources 表示未知。真实字段须填 variant、url、accessed、fields 及可信度。手机容量等缺项用 defaults.json，尺寸未知禁止分屏。资产锚点可选。tuning 为玩法参数。用 hardware(id, overrides) 查询合成配置，Device 构造函数第四参可注入测试覆盖。
- 新应用复制 Data/Apps/profiles.json 一项，改唯一 app_id、名称、两组资源、兼容类型和分屏标志。在线 profile 须引用 Data/Network/apps.json 中有效的流量名，离线填空串。核心可直接用 LaunchApp，桌面按钮和可视化需单独接入。catalog.mjs 只解释随库 Schema 使用的关键字。未实现完整 OS、正式小游戏 SDK、文件系统及引擎迁移。

## 实测

Windows 11 x64、Core Ultra X7 358H、32 GiB、MSVC 19.44 Release、CMake 3.31.6、Node 24.22.3、Edge。41c0a5f 的六组 CTest 耗时 160.98 秒，含 Phase 1 A01～A13 和网络 17 例 71 断言。新增无电池高功耗启动场景曾复现误关机，在 c1e374e 修复后单独复跑全部设备套件 D01～D16，均通过。D01～D13 包括来源字段覆盖、恒功率 Wh 绝对误差小于 1e-8、状态机、mock 和固定输入重放。D14 走真实模拟器，D15 在无头 Edge 执行。UI 截图写在构建目录。

D16 为硬件长时测试。50 台按八款轮换，种子 1～10 改变起始电量及每分钟亮度，50 ms × 54000 步，双应用、可分屏则分屏，无外供，mock 立即成功，不代表网络性能。平均 775.21 ms/轮，136283～138752 个设备事件，峰值工作集 98320 KiB，强制 GC 后堆 5235480～5383992 字节。没有失败种子。逐步检查有限数值、电量界限和应用数，结束释放应用，检查事件上限及相对首轮 GC 后堆增量小于 8 MiB。未观察到持续堆增长，尚不能排除所有资源泄漏。真实 50 台联合网络及电网长时负载未测。
