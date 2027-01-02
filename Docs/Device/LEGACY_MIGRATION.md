# Phase 2.5 文件审计
main 709fcb81d0fcd6e588a2df48ed425a7cab40a2e0，PR1 0426fc9962f65e23a8b25618239c88c459efecd5，PR2 基线 daa18749002629309617dfe94ab982f16c242e8f。原型 76b774e70fc194410b92f9e2df7b1a3c9fdfea18，只读。
|文件|决定|依据及依赖|
|---|---|---|
|presentation/main.gd|ADAPT|_build_3d_device_viewports 和 _unhandled_input 的设备分发改为按实例索引。_sync_webview_projection 是覆盖层，不迁移本地服务器自动启动|
|presentation/classroom_3d.gd|REUSE|_raycast_quad_uv 逆矩阵、平面求交和 Y 翻转，改通用 QuadMesh 和相机引用。保留手机独立位置|
|systems/macos/macos_desktop.gd|REPLACE|保留 active_app、遥测与虚拟点击概念，去除品牌桌面纹理、菜单和图标|
|systems/minigame_sdk/minigame_base.gd|ADAPT|setup/step_game/handle_key_input/sync_environment 对应创建、推进、语义输入、预算快照。score_earned 不再发钱|
|systems/minigame_sdk/phone_neon_snake.gd|ADAPT|项目原型 14×16、自碰撞、145ms 起步每食物减 4ms 最低 85ms、25 分，独立随机流。重画，暂缓奖励芯片|
|systems/minigame_sdk/laptop_space_shooter.gd|ADAPT|三命、波次、射击与命中，替换全局键盘和绘制，不含伪装页|
|systems/minigame_sdk/laptop_stronghold_protocol.gd、vendor/stronghold-protocol、addons WebView|DEFER|package.json 自述 sganggs/Stronghold-Protocol 非官方同人复刻，GPL-3.0-or-later，LICENSE 为 GPLv3。无法确认角色、美术和分发权，依赖 Node、ws、独立服务与 WebView，全部不打包|
|Systems/Device/device.mjs、fleet.mjs|ADAPT|唯一设备生命周期和预算，扩展窗口命令。禁用旧 DeviceSim/WifiSim/PowerGridSim|
|Systems/Device/bridge.cpp|ADAPT|复用 C++ Runtime，注入场景及种子，独立报告线缆|
|Systems/Device/desktop.mjs|REUSE|独立诊断入口，不把 HTTP 面板贴到模型|
|Docs/Simulation/CONTRACT.md、Docs/Device/README.md|REUSE|微秒、同刻 FIFO、设备命令与应用关联保持 v1|

新增命令 MinimizeApp(app_id)、ShowHome、SetWindows(app_ids)、SetOnline(app_id,enabled)，均附 device_id。SetWindows 顺序为键盘焦点优先，最多两个可见应用。窗口坐标归表现层。宿主合流按时间、来源优先级及来源内序号，保留 cause_id。
