# Phase 2 只读审计
main 709fcb81d0fcd6e588a2df48ed425a7cab40a2e0，原型 feat/playable-rounds 76b774e70fc194410b92f9e2df7b1a3c9fdfea18 与历史相同。基于 PR #1 交付 0426fc9962f65e23a8b25618239c88c459efecd5 叠加，未合并原型。

|源码|保留和适配|限制|
|---|---|---|
|simulation/device_sim.gd|set_active_device、set_hidden 和拔线后继续运行语义|双设备固定百分比增减、共用供电布尔值，无法按 W/Wh 守恒|
|content/round_defs.gd|回合时长交给宿主|原型 55 秒数学课及 Wi-Fi 基值不作为硬件规格|
|systems/macos/macos_desktop.gd|app_changed、set_active_app、set_boss_key、sync_telemetry 对应焦点、隐藏和快照|Godot 纹理、品牌桌面不移植|
|systems/minigame_sdk/minigame_base.gd|setup、set_focused、set_hidden、sync_environment、step_game 对应实例、visibility、performance、网络结果和 Tick|不移植计分、输入及绘制|
|Systems/Simulation/runtime.hpp、mock.hpp|直接复用 Runtime，mock 的无电池策略仅适合无电池设备|有电池时由设备决定无线启停，避免重复维护电网和网络|
