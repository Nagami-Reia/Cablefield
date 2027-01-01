# Cablefield 原稿与迁移兼容性审计

## 审计后修复

### UE5 启动和停帧

原来超过 10 秒没有完整帧时，接收器会一直在读取前返回。现在普通游玩按收包进度计时，连续 15 秒无进度则记录故障并退出。首帧等待上限为连续 45 秒无进度。自动回放只随新帧推进，等待截图完成，10 秒没收到完整帧或回放总时长超过 120 秒会单独报错。日志见 UE5/Saved/Playable/ue.log 中的 RoundsBridge。原并行压力下那次首帧失败没有足够日志追溯根因。

- node tests/rounds_stall.mjs 使用真实 UE 接收端和本地测试帧，暂停 11 秒后恢复发送并收到确认，随后断开验证 stream-stalled。
- ./tests/stage_rounds.ps1 覆盖改名、旧脚本、UID、导入元数据、模型提取贴图和测试目录。只归档运行副本中的多余文件，不修改源资产。
- ./UE5/Run.ps1 -Capture 检查七张新截图、回放完成标志、应用打开、旋转、落块及运行日志。

### 隐藏、输入与计时复测

课堂 H 优先于 Notes 输入，按住不会反复切换。Esc 退出编辑后可用 F、O、T，点击 Notes 恢复编辑。隐藏时立即遮住三屏并取消未发送输入和拖拽，课程继续计时。战术视角拒绝设备输入。课堂按 1/60 秒推进，商店暂停，换课清空余数，设备仍按课程累计时间每 50 毫秒推进。

tests/hide_clock.gd 覆盖 15、30、60、144 FPS、200 毫秒卡顿、暂停、重开、下课、输入焦点和弹窗。UE5 联动回放通过七帧截图及 Blockfall 输入检查。无头测试未运行原生 WebView。

870c5db 的复现结果保留在下文。后续已修复商店跳课和旧桌面空挂领奖。上课时 P 打开商店，P、Esc 或“返回课堂”继续原课，保留倒计时和教师 HP。完成课程结算后才允许推进。末节胜利由结算触发。旧桌面不再定时发奖，网页进度奖励只在网页可见且有对局事件时处理。

回归脚本见 [shop_desktop_regression.gd](../../tests/shop_desktop_regression.gd)。在 Run.ps1 生成的隔离目录运行下列命令，或在已导入的 Godot 工程运行同名脚本。测试用模拟进度消息校验计分，不启动第三方服务。

~~~powershell
$stage = 'UE5/Saved/Playable'
New-Item -ItemType Directory -Force "$stage/tests" | Out-Null
Copy-Item tests/shop_desktop_regression.gd "$stage/tests" -Force
& $env:GODOT --headless --path $stage --script res://tests/shop_desktop_regression.gd
~~~

按项目所有者指定，后续开发以 xuemingyu2009 的 playable-rounds 草稿为基准，保留其教室、空间关系、教师、课程和输入体验，再叠加设备系统与 UE5 适配。Git 中对应的原型系列署名为 Cablefield Prototype，共 14 个第一父链提交，从 4869491 到 b1a1a80。现有记录无法独立证实该署名对应的 GitHub 账号。

## 版本结论

|快照|实际内容|
|---|---|
|feat/playable-rounds · b1a1a80|验收基准。四节课、原教室、笔记本、抽屉手机、教师绕后与 EMP、供电、Wi-Fi、WebView 和原回合控制器。|
|integration/vertical-slice · d1192b6|b45fd93 合并了原稿、ab87ab3 和早期 UE 桥 a84d533。包含设备实验场景，但 UE 入口未连接 DeviceOS。只有 12 个 UE 文件。|
|migration/playable-rounds-ue5 · 870c5db|以原稿为祖先，新增 160 个文件，修改 13 个，原 1683 个路径中 1670 个保留原始 blob，无删除。UE5 下 112 个文件。|
|feature/phone-policy-hotspot · c732556|以 d1192b6 为父，新增手机保管、处罚、热点及流量，未进入 870c5db，也未验证原教室的输入和呈现。|
|main · 709fcb8|远端检查时不含 b1a1a80。PR #3、#4、#5 均显示开放。|

**发布阻断**　[PR #4](https://github.com/Nagami-Reia/Cablefield/pull/4) 不能代表 [PR #3](https://github.com/Nagami-Reia/Cablefield/pull/3) 的最终功能。Git 模拟合并 870c5db 与 d1192b6 有 15 个冲突文件，与 c732556 有 16 个。涉及应用配置、设备与 Fleet、屏幕、Host、实验场景和压力脚本，后者另有 bridge.cpp。先保留原场景和 870c5db 的课堂接入，在独立整合分支按模块消解，再接入手机管理并重跑。不要整树覆盖。此次没有执行合并。

## 哪些内容实际生效

|内容|主入口 UE5/Run.ps1 的状态|其他路径与限制|
|---|---|---|
|教室、原人物、相机、抽屉和设备位置|沿用原 classroom_3d.gd、GLB 和原脚本，七帧回放通过|直接打开 uproject 默认进入另一套原生 Classroom。|
|教师、HP、视野、绕后、击退、课程、商店|继续使用原 RoundController。原回归测试覆盖教师和攻击行为|原生 C++ 模拟独立运行，两者不共享权威状态或存档。|
|笔记本和手机|原机位挂载 DeviceOS，实测进入 Blockfall、旋转、落底。O 可回原界面|T 借电脑显示面显示平板。独立三屏在 Systems/DeviceOS/Desk，非原教室第三台实体。|
|设备、供电、网络、热量|Node Host、C++ 设备桥与快照已接入。三设备 TCP 测试通过|课堂的通断、负载、Wi-Fi 算法仍部分独立，见下表。|
|小游戏、笔记、分屏|设备 Host 已注册和测试。原手机游戏只在旧界面推进|分数事件在 rounds.mjs:27 被 drain 丢弃，未形成课堂可消费的奖励记录。不能擅自设定兑换规则。|
|UI|课堂面板去液态玻璃和大圆角，操作面板自动淡出|Standalone/HUD 是独立预览。原主题的部分文字、图标和旧桌面仍保留，整套过场未进入主入口。|
|模型和道具|原稿场景资产保留。笔记本 GLB、两种线材的盘绕和展开文件已入库|实验桌加载盘绕版。原生 WhiteCable 和 MagSafe3 Actor 通过测试；原生 Classroom 仍使用 CableLine 占位，原稿也没有实例化这两个 Actor。收音机仅本地保留。|
|WebView、联机、音频|UE 模式未启动网页游戏与服务，音频禁用|原文件存在不代表可玩。还未验收多人、IME、真实网页交互或 UE 打包。|
|存档、开发工具|原生测试覆盖快照与重放，应用有会话内恢复|没有统一跨进程存档。BUNDES 为开发工具。|

## 高优先级缺陷

|来源与证据|影响与建议验收|
|---|---|
|原稿和两条后续路径均复现。simulation/round_controller.gd:90–101，presentation/main.gd:896–898、1329|上课按 P 打开商店再点下一节，重复四次以 0 分进入 CAMPAIGN_VICTORY。只允许已结算课程推进，课堂中查看商店应返回当前课。控制器和按钮都要校验。|
|三版无 WebView 的旧桌面路径均复现。presentation/main.gd:661–666|仅保持旧桌面前台 2.25 秒，现金增加 2、分数增加 12；迁移主入口需先切 O。奖励应依赖有效游戏进度并按事件去重，断连和空白页不得计分。|
|迁移版输入探针复现。presentation/round_devices.gd:75–109，main.gd:786–791|聚焦 Notes 时 H 变成字母 h，紧急隐藏不执行。F、O、T 同样被输入捕获。俯视时空格仍向电脑 Blockfall 发送 Fire。全局紧急键先行，编辑态提供显式退焦，战术视角拒绝设备输入。|
|迁移版启动实测一次失败、一次成功。UE5/Source/Cablefield/Rounds.cpp:40–62，Run.ps1:45–50|并行压力测试时首轮 UE 加载 RoundsMode，约 32 秒后在第 1 帧请求退出，动作日志为空，脚本报告 Missing Blockfall input or drop。重试七张新截图和三个动作通过。未确认究竟为连接失败还是超时。应拆分等待首帧、连接失败、掉线、输入断言，记录原因和阶段耗时。|
|三版探针复现。presentation/main.gd:613–628，round_devices.gd:41–63|向课堂传入 200 ms，课时只减少 50 ms；设备使用另一套累积器，单次上限 250 ms。原 HTTP 桥传 16 倍时间，当前设备链以 50 ms 步推进。先定义课程与设备倍率，再用同一时钟验证 15、30、60 FPS 和卡顿后结果。|
|迁移版静态核查。main.gd:537–575、1656–1675，round_devices.gd:56–61，Systems/DeviceOS/rounds.mjs:6–27|重开、换课设置的 phase2_need_reset 只被旧 HTTP 桥消费。新协议无重置字段，Host 常驻；切换设备也没有原 SelectDevice。三版探针在重开后见 controller live=true、DeviceSim live=false。需分别定义重开、下一节、重新开局的保留项，并等 Host 确认。|
|原稿问题部分修复。simulation/device_sim.gd:72–105，round_controller.gd:190–205、254–270|输入 powered=false、charging=false、50% 电量且有供电。原稿和整合版下一步又开机，870c5db 已保持关机，但三版仍推断充电。课堂根据电量阈值而非快照判定充电。需要把电源、充电、电量和负载一并纳入一致性检查。|
|双重网络和设备归属。simulation/wifi_sim.gd:43–72，presentation/round_devices.gd:56–61|课堂每步重算网络，遥测随后混入；新桥固定用 d1 网络。手机 d3 和平板 d2 所见链路可能不同，按 3 的课堂增强没有同名操作送入 Host。按当前设备选择网络，保留课堂效果但只由一个系统计算最终值。|

## 性能和兼容性

- 迁移版测试即使 64/64 通过，退出仍提示泄漏 1 个 CanvasItem，详细日志显示未进场景树的 Control。原稿和 d1192b6 未出现。此前在临时副本将 presentation/main.gd:34 的 rail 实例化延迟到第 922 行挂入 HUD 前，复测仍为 64/64，泄漏警告消失。后续已应用此修复，64 项测试复跑无该警告。该对照只证明测试退出时的问题，尚未证明持续游玩存在累积泄漏。

- presentation/ue_bridge.gd:20–27 每帧从 GPU 回读、转 RGBA8、经 TCP 发送，UE 再上传。1280 × 800 × 4 为每帧 4,096,000 字节。60 FPS 理论净数据量约 246 MB/s，不是实测吞吐量。每帧等待确认。先记录采集、传输、上传和输入延迟，再评估共享纹理或复用缓冲。
- Run.ps1 已按源码修改时间检查 UE 模块及设备桥，并在启动前整理运行目录。自动回放目前写死点击坐标，未覆盖不同缩放、实际键盘布局、IME 和窗口失焦。
- Git 同时含 systems 与 Systems、tools 与 Tools。当前 Windows 会合并同名目录。main.gd 已修正设备桥和取帧脚本的 Tools 路径大小写。大小写敏感系统需单独验证。
- 原生课堂和实验桌均可保留为验证工具。发布入口应清楚标记是哪条路径，避免把原生 Actor 单测、独立三屏帧率或网页文件存在性当成主课堂运行证明。

## 证据和复测

[三版本输出及 UE 结果](Results.txt) · [CTest](CTest.txt) · [原课堂探针](Probes/audit_base.gd) · [输入探针](Probes/audit_probe.gd)

Windows，UE 5.8，Godot 4.5.1。三个快照分别从 Git 导出 classroom 所需资源、脚本和 tests，隔离运行各自的 run_sim_tests.gd。每版 63/64，唯一失败为 vendor 文件存在性。只补回测试查找的三份同哈希文件，即三版均为 64/64。没有启动第三方服务。探针调用控制器、按键分发和按钮信号，输入探针使用构造的 Notes 和 Blockfall 窗口状态，不代表人工 GUI 全流程。

迁移版 CTest 8/8，UE 原生自动化 9/9，tests/round_devices.mjs 和独立 Blockfall 通过。未重跑完整 50 台十种子压力测试。此次审计没有修改游戏逻辑。

从仓库根执行，GODOT 指向 Godot 控制台版。先运行 UE5/Run.ps1 -Capture 生成隔离目录，再将 Probes 下两个 gd 文件复制至 UE5/Saved/Playable/tests。探针输出是观测值，不以退出码代替判断。

~~~powershell
git merge-tree --write-tree --name-only 870c5db d1192b6
git merge-tree --write-tree --name-only 870c5db c732556
node tests/round_devices.mjs
node Standalone/Blockfall/test.cjs
./UE5/Tools/Cablefield.ps1 Test
./UE5/Run.ps1 -Capture
$stage = 'UE5/Saved/Playable'
New-Item -ItemType Directory -Force "$stage/tests" | Out-Null
Copy-Item Docs/Audit/Probes/*.gd "$stage/tests" -Force
foreach ($probe in 'audit_base','audit_probe') {
    & $env:GODOT --headless --path $stage --script "res://tests/$probe.gd" --quit-after 10
}
~~~
