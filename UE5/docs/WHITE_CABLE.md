# WhiteCable · 1 m
参照 Apple 60W USB-C 充电线 (1 米) https://www.apple.com.cn/shop/product/mw493fe/a 和三张实拍制作。接头与编织线径按比例估算，非工程级尺寸。WhiteCable 为盘绕版，Extended 为展开版。GLB 内嵌贴图，FBX 配合 Weave_N.png 使用。Blender 5.3 在本目录运行 build.py，再打开 WhiteCable.blend 运行 extend.py 可重新生成。两种姿态独立保存，无收放动画。

UE 5.8 工程中从 C++ Classes / Cablefield 放置 WhiteCable，保持缩放 1。默认直线展开。编辑 TipA / TipB 局部厘米坐标，或调用 SetEnd(EndB, WorldTip, Plugged)。第一个参数为 false 时移动 A 端，true 移动 B 端。端点间距限 6 至 100 cm，失败返回 false。Visibility 检测盒标签 TipA、TipB。上游供电调用 SetSourceLive，双端均已插入且电源有效时 IsPowered 为真。蓝图子类实现 PowerChanged 处理供电变化。连接移动设备时需由调用方更新世界坐标。
线身用八段样条近似定长，弯曲平面随道具方向决定。接头朝向沿端点连线，未做端口自动对齐、全线物理碰撞、绕障、玩家背包或课堂设备绑定。当前仅展开版为交互 Actor，盘绕版为独立静态资产。Cablefield.WhiteCable 测试覆盖生成、网格存在、分端插拔、供电和超长拒绝。
