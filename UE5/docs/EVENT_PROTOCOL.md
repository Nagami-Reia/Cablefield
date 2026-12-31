# 事件协议 v1

FCFGameEvent 以 Tick、Cause、Kind、Value 表示逻辑步、行动号、事件类型和数值。Cause=0 代表系统事件，其他值关联本局行动。Emit 先写 64 条滚动历史，再同步广播。跨回合分析须另存局次。

先处理玩家行动，再移动、更新供电及设备、无线网、教师、失败与铃响，最后更新小游戏。Damage 可立即触发 ELIMINATION。教师发现达到阈值发 Violation 和 CAUGHT，优先于同一步的 BellEnd、SURVIVAL。Breaker、TeacherUnplug 可导致 PowerLost。Applied / Rejected 的 Value 表示操作码。Inactive 表示阶段不符。SnakeScore 的 Value 为基础积分。
