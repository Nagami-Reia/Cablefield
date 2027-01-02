# 依赖与写入边界

旧项目由 presentation/main.gd 连接 round_controller、classroom_3d 和各小游戏。round_controller 读取 round_defs 和 equipment_defs，调度四个模拟器。Godot WRY 及外部服务未接入 UE。

```text
Config + round.json → CF::Simulation → SimulationState → Views → HUD / UMG
Enhanced Input → Submit → FIFO → Apply → Devices → Patrol → Play
                                     ↓
                                  GameEvent → 反馈
Classroom.umap → UE 碰撞 / 视线 → 注入查询
Legacy/Godot/content → convert.py → Content/Cablefield/Data
BUNDES.zip → Tools/bundes.py → .local
```

Simulation.h 是共享契约，更新后共同重建。Simulation.cpp、Systems.cpp、Classroom.cpp 可分工，测试整合后验收。运行时无 Python、BUNDES 或原生 WRY 依赖。
