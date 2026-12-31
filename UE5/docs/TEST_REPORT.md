# 0.1.1-alpha 验证记录

2026-12-28 · Windows x64 · UE 5.8.4 · D3D11 · 1280 × 800

空白 CablefieldEditor、迁移后 CablefieldEditor 和 Cablefield Win64 Development 均编译通过。UE 编辑器命令行生成地图并以 -game 加载。连续两次七组测试全部成功，最终退出码 0。原始结果摘录见 [AUTOMATION.txt](migration/AUTOMATION.txt)。图形回归见 Saved/Screenshots/WindowsEditor/Classroom.png。

|UE Automation|实际覆盖|结果|
|---|---|---|
|ClockAndData|四课、非法索引、上下课、奖励、巡视、6 秒一次推进与 360 帧快照相同|通过|
|Combat|能量门槛、伤害来源、测试存档触发淘汰、重置|通过|
|Contracts|设备尺寸读取、视图隔离、隐藏时负载、网络延迟|通过|
|Inspection|遮挡回调、被发现、无胜利奖励|通过|
|Power|独立插拔、充放电、过长、跳闸与冷却复位|通过|
|Replay|私有观察、越权拒绝、队列及随机状态恢复、暂停、非法存档|通过|
|World|实机地图、HUD、导航投影，向控制器注入 Tab、W、C 并检查设备、位移和断电|通过|

其他验证包括 Blender 后台启动和四文件载入，32 项框架清单、15 项 unittest、合成比较，78 个原始 blob 的字节比对，以及单独本地克隆 LFS pull 与 fsck。上述测试未连接实际校园网络。

排错中出现过 SDK 缺失、旧构建清单未发现测试、浮点余量、地图曝光、导航容量和移动输入异常。已修正并复跑。原 Godot 十组测试未执行，模型替换仅验证数据隔离，未做正式模型换装、长时间压力、发行包或跨电脑测试。
