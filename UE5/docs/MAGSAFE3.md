# USB-C 转 MagSafe 3 · 银色 2 m
参考 https://www.apple.com.cn/shop/product/mw613fe/a 与三张实拍，外形按比例估算。磁吸头宽 19.6 mm，外壳厚 4.52 mm，金属凸台厚 3.02 mm，外露 0.9 mm，五触点槽高 1.44 mm。非机械加工图。
MagSafe3.blend 与 GLB 为盘绕姿态，Extended 为展开姿态，独立静态版本。GLB 内嵌法线。build.py 在 Blender 5.3 后台工厂环境运行，extend.py 需以新生成的 MagSafe3.blend 为输入。import_ue.py 为首次导入脚本，依赖原 WhiteCable 资产，已有 UE 资源无需重跑。
UE5 关卡中放置 MagSafe3Cable，缩放保持 1。A 为 USB-C，B 为磁吸。TipA / TipB 为局部厘米坐标。SetEnd(EndB, WorldTip, Plugged) 接收世界位置，距离 6 至 200 cm。已连接 B 时请求超过 200 cm 触发 B 脱开并返回 false，A 端移动时带动脱落的 B。SetSourceLive 控制上游供电，SetFullyCharged 控制满电，双端接通显示 Amber 或 Green，否则 Off。PowerChanged 可绑定设备逻辑。GrabA/B 为射线检测盒。
16 段样条近似余线。调用方负责端口位置、吸附和电量输入，未绑定特定 MacBook 或充电器，无自动碰撞绕障、磁力物理或收放动画。
