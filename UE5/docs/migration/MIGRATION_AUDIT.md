# 源工程审计

基准为 c50e9e0 的 93 个文件，另比对 53fc760。分类描述迁移方法，验证状态见 TEST_REPORT。路径以原分支为根。未找到独立总体任务书、Blockfall 或长期存档。G 限于此次可见树。

|模块|分类|依据与方法|风险或边界|
|---|---|---|---|
|Core|C|分离计时和单局状态，使用 50 ms 步长和单写入队列|商店和跨课进度需独立验证|
|Events|C|保留事件触发点，横幅改为有序事件并关联行动号|历史只保留最近 64 条|
|Data|B|转换四节课和六种装备，Vector2 和 Color 转数组|不执行 GDScript|
|AI|C|移植巡视、转向、视锥、怀疑和拔线，用玩家实时位置、UE 遮挡查询|未发现学生 AI|
|Combat|C|沿用能量、伤害、晕眩与奖励，按行动序列结算|抽象游戏数值|
|Infrastructure|C|保留负载、跳闸、冷却，新增双端点和长度检查|单支路，未模拟柔性线|
|Hardware|C|保留双设备充放电与热降频，拆分显示和数值|台式机和平板仅配置|
|Network|C|移植波动、尖峰、稳频与掉线公式，用课程时间与独立流|信号、带宽和拥塞为接口|
|Input|D|保留切换与隐藏意图，Enhanced Input 映射和冲突检查|WASD 按任务改为行走|
|Minigames|C|移植 Signal Snake，固定步长、独立种子、暂停与快照|未发现 Blockfall|
|UI|D|保留课堂反馈，改用 UMG 和 HUD|旧桌面与着色器暂缓|
|Maps|D|沿用课堂尺度与路线参考，编辑器生成静态关卡|非逐物体还原|
|Assets|E|保留源文件，先修 UV、碰撞和许可|未进入 UE Content|
|Persistence|G|新增版本化课堂快照，序列化队列和随机流|未发现完整长期存档|
|Tests|C|保留十组旧用例作为参考，迁移核心断言并增加实机注入|未运行 Godot 原测试|
|Tooling|A|直接使用框架，处理 Windows 大小写合并|不自动启动进程|
|Desktop|F|保留 Godot 桌面代码，审查 WebView 与分发条件|未导入扩展及本地服务|
|LaptopGames|F|原样保存两种玩法，先抽离 Control 绘制与输入|未接 UE 屏幕|

Blender 以禁用自动脚本执行的工厂配置读取两份 GLB、源文件和备份。classroom_prototype.glb 导入后尺寸约 8.78 × 10.32 × 3.46 m，545 网格、52 材质、518 网格无 UV 层。desk_workstation_kit.glb 为 0.791 × 1.053 × 0.993 m，59 网格中 52 个无 UV。均无骨架和动画动作。CSV 中 pivot_off_center 按局部包围盒中心偏离原点超过 0.001 统计，不能据此认定轴心错误。collision_named 只识别名称前缀。坐标按 Blender 导入后 Z 向上记录，PNG 按原始像素读取。未判定已有 UV 的重叠、密度或美术质量。
