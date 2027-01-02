# Cablefield 模型库

在 `models` 分支维护道具和场景模型。每套资产独占一个目录，贴图、动画、预览和源文件随模型一起提交。克隆前安装 Git LFS，切换到该分支后运行 `git lfs pull` 获取二进制文件。

| 目录 | 内容 | 使用说明 |
| --- | --- | --- |
| [MacBook16](MacBook16/) | 16 英寸深空灰 MacBook Pro | MBP16.glb 为窄下边框版，含开合动画。Notebook_Legacy.glb 是游戏早期版本 |
| [Anker140](Anker140/) | 140W 四口充电器 | 含插脚收放动画 |
| [MagSafe3](MagSafe3/) | USB-C 转 MagSafe 3 | MagSafe3 为盘绕版，Extended 为展开版 |
| [WhiteCable](WhiteCable/) | 白色数据线 | WhiteCable 为盘绕版，Extended 为展开版 |
| [Apple_Rustic](Apple_Rustic/) | 无叶苹果 | 略失水，带压痕和擦痕 |
| [Apple](Apple/) | 带叶苹果 | 新鲜版本 |
| [Book](Book/) | 《习近平谈治国理政》第一卷 | 中文平装，合书状态 |
| [Classroom](Classroom/) | 教室原型与桌面设备套件 | 从游戏项目收录的场景和道具 |

新增模型时优先提供 GLB、可编辑源文件和预览图。需要单独导入的贴图或动作可在同目录的说明里标明。游戏分支按需取用对应资产目录。

## 商店 UI 设计

下载 [StoreUI/index.html](StoreUI/index.html) 后用浏览器打开。单文件内嵌三张原稿与六张装备剪影。前两个标签可交互，演示资金在两页共享，刷新重置。出发按钮直接跳转到整备预览，不连接游戏或存档。基准画布为 1280 × 800。
