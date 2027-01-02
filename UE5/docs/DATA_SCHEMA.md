# 数据约定 v1

Content/Cablefield/Data 下 UTF-8 JSON 的根字段为整数 version=1 与数组 items。round.json 按数组顺序加载四课。id 为来源标识，teacher_name 为显示名，duration 用秒，teacher_hp 为虚构点数，breaker_cap_amps 为模拟安培，patrol_speed 为米/秒，vision_range 为米，vision_half_angle_deg 为度，suspicion_rate 为点/秒，reward_cash 为整数，unplugs_strip 为布尔。wifi_base_ping 与 wifi_wave_amp 用毫秒，wifi_loss_base 为比例。waypoints 至少两个二维数对。equipment.json 保留 id、name、short_desc、cost、max_level 与 RGB accent，商城未接入。

逻辑沿用 Godot 平面 (x,z) 米。CF::World 映射为 UE (-100z,100x,高度厘米)。地图地面为零。插座、插排、教师、玩家和设备 ID 固定，1 玩家，2 教师，3 插座，4 插排，5 笔记本，6 手机。单支路上限 4 m，路径含 0.25 m 垂直余量。E 移动插排要求玩家距其不超过 2 m。

Config/DefaultGame.ini 提供四类设备档案，尺寸和接口位置单位 cm。当前只生成笔记本和手机。Saved/Classroom.json 使用 FJsonObjectConverter 读写完整局内状态，含版本、课次、剩余步、队列、两路随机状态、事件和小游戏。恢复时检查版本、课次、节点、队列长度、血量及电量等；存档仅供本地可信数据使用，不提供跨版本转换或外部不可信输入防护。
