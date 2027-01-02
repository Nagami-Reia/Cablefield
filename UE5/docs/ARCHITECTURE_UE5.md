# UE5 架构

当前合并为一个 Cablefield 模块。Classroom 地图按默认 GameMode 创建本地 AClassController、AClassHUD 与 UClassPanel。控制器持有一份 CF::Simulation，接收输入，提供碰撞和视线查询，推进时间并读取只读视图。游戏规则不读取材质、帧率或模型。Blueprint 可调用 ToggleDevice、BatteryPercent。UE 的 PlayerState、GameState、子系统和 AIController 尚未分拆。切换关卡会丢失未保存的局内状态。

- Simulation.h/.cpp 管理课程、动作、事件、版本化存档和时钟。仅 Step 与交易式 Start、Restore 可更新局内状态。事件监听器应排队提交后续行动。
- Systems.cpp 移植 PowerGridSim、DeviceSim、WifiSim、TeacherAISim 与 Signal Snake。玩家碰撞按胶囊查询，教师沿配置路线移动，视锥结合 Visibility 射线。动态 Recast 网格用于导航验证，未接路径规划。UE 查询随地图改变，跨机器回放需固定配置与场景。
- Contracts.h/.cpp 定义设备和网络视图、外部传输、检测记录与长期状态接口。TransportInterface 和 Progression 不接服务器或数据库。单机只接受玩家 1。
- Classroom.cpp 是交互和视图适配层。UMG 顶栏、HUD 反馈、程序化输入、模型和相机都在此处。替换机身 Mesh 时按本地包围盒缩放，模型须居中并按 X 深度、Y 宽度、Z 高度对齐，屏幕和键盘仍单独生成。
- Tools 仅开发期运行。Legacy 只保存可追溯原件。BUNDES 与 Godot 插件都未链接到运行时。

课程按 Initializing → Preparation → ClassStart → Active → Settlement → Intermission → Completed 推进。准备期 2 秒为临时值，铃响和击败都可过关，检查被抓失败。N 进入下一节，T 按原重开逻辑保留货币、积分和能量。
