# 小游戏适配

源 MiniGameBase 继承 Godot Control。UE 使用 FCFSnake 与 Simulation::Play、Apply、ResetSnake 作为首个适配。14 × 16 棋盘，方向输入禁止直接反向，基础间隔 145 ms，每食物缩短 4 ms，最低 85 ms。普通食物奖励 25 分、4 现金、4.5 能量，奖励芯片 60 分、10 现金、9 能量。手机玩法离线，切换、隐藏、无电或暂停时冻结。食物位置改由独立 GameSeed 驱动，和旧时间函数生成的位置不同。

Views::Device 输出负载，DeviceScreenInterface 为显示回调签名。当前由 HUD 读取模型绘制手机画面，未制作屏幕 Render Target。原 PC 游戏保留在 Legacy/Godot/systems/minigame_sdk。未发现 Blockfall。
