# 场景和资产

[主入口和控制](../../UE5/README.md) · [课堂实测](Captures/rounds.png)

主入口使用原工程 presentation/classroom_3d.gd、assets/models/gltf/classroom_prototype.glb 和原设备位置。UE5/Run.ps1 将原脚本和 Desk/screen.gd 放入运行目录。presentation/round_devices.gd 映射原笔记本和抽屉手机的 UV，平板借用电脑显示面。O 可回到原界面。课堂 HUD 面板改为平面和直角，操作面板按 I 显隐。Standalone/HUD 保存动态设计预览，未把整套动画移植到课堂。

## 三设备实验场景

从根目录运行 node Systems/DeviceOS/play.mjs。F1、F2、F3 聚焦，Esc 返回。F4 插拔，F5 断外网，F6 无线开关，F7 睡眠，F8 电源，F9 隐藏，F10 接入点故障。三台设备的 SubViewport 独立存在。它用于交叉核验多设备物理屏幕、拖拽和分屏，主入口仍为原教室。

[正常视角](Captures/desk.png) · [笔记本游戏](Captures/laptop.png) · [聚焦分屏](Captures/focus.png) · [平板横屏](Captures/tablet.png) · [手机](Captures/phone.png) · [三屏](Captures/three.png) · [拔线和断网](Captures/outage.png)

## 来源

- feat/playable-rounds 提供课桌套件、教室、人物、移动镜头及手机和笔记本脚本。实际课桌套件复用仓库 GLB，未重复存一份。
- feature/phase25-device-os 的本地工作树提供设备外壳、Notes、Relay、Signal Snake、Star Breaker、Blockworks 和实验场景。Systems/DeviceOS/Models 中另有用户工程的空屏笔记本与盘绕、展开的双 USB-C、MagSafe 3。实验场景摆放盘绕版。两根线的独立原生 Actor 在 UE5/Source/Cablefield/WhiteCable.cpp，原课堂中仍为原有线缆表现。
- migration/ue5-bootstrap 的 10f1717 提供原生课堂、自动化、线缆资产与独立 Blockfall。建模来源和本地收音机见 [资产说明](../../UE5/ArtSource/README.md)。收音机未上传，未摆入课堂。未引入外部网页游戏、品牌桌面纹理的新副本或新增第三方引擎依赖。
- 本次工作树保留原分支的既有文件，不代表第三方资源再分发权已核准。UE5/docs 是旧迁移记录。当前资源审计可用 Blender 运行 UE5/Tools/audit_assets.py。
