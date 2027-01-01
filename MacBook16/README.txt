MacBook Pro 16 英寸 · 2021 · 深空灰 · M1 Pro 外观道具

MBP16.glb 已内嵌贴图，默认打开。Open 和 Close 各 0.8 秒，单次播放，结束保持末帧。Display_Hinge 是屏幕转轴，0° 合盖，109° 打开。Blender 中绕局部 X 轴负向转动。MBP16.blend 时间轴第 1–25 帧开盖，第 35–59 帧合盖，30 fps。

Unreal 可先将 MBP16_Open.fbx 作为骨骼网格和动画导入，再用同一骨架导入 MBP16_Close.fbx 的动画。两份文件都包含机身和上盖，按文件名区分动作。使用帧 1–25。若通过 FBX 手动还原材质，将 Display.png 连接到 Display 材质的基础色和自发光，发光倍率 0.68。Legends.png 对应键帽及底部字样，Grille.png 对应扬声器。Anodized_Roughness 和 Anodized_NormalGL 使用线性数据，供 Space_Gray 金属材质使用，金属度约 0.65。使用 DirectX 法线时翻转绿色通道。

外形按实物尺寸制作，合盖约 355.7 × 248.1 × 16.8 mm。机身与上盖共 23,308 个三角面。下边框按用户要求缩窄，显示面 UV 已同步更新。Display.png 是自制抽象画面。按键为独立几何，合并在底座网格中。扬声器微孔采用平面贴图。模型只表现外观，未建内部芯片与主板。

参考资料
https://support.apple.com/en-us/111901
https://www.apple.com/newsroom/2021/10/apple-unveils-game-changing-macbook-pro/
https://www.ifixit.com/Guide/MacBook+Pro+16-Inch+2021+Battery+Replacement/150593
