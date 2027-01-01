# MacBook 课堂桌面

在 PowerShell 7 中从仓库根执行。首次启动加 -Build，自动回放加 -Capture。

~~~powershell
./UE5/Run.ps1 -Laptop mbp14
./UE5/Run.ps1 -Laptop air
~~~

默认使用 2024 年 14 英寸 Pro 的基础 M4 配置。air 保留项目已有 Aero 13 标识及 M2 Air 的电池与散热配置。课程重开沿用启动选择。O 仍切换旧桌面。原 Godot HTTP 入口和独立实验桌保留原界面。

## 硬件参考

| 参考机型 | 屏幕 | CPU / GPU | 内存 / 带宽 | 电池 | Geekbench 6 单核 / 多核 |
|---|---|---|---|---|---|
| [MacBook Air M2，2022](https://support.apple.com/zh-cn/111867) | 13.6″，2560 × 1664 | 8 / 8 | 8 GB，100 GB/s | 52.6 Wh | [2352 / 9680](https://browser.geekbench.com/macs/macbook-air-2022) |
| [MacBook Pro M4，2024](https://support.apple.com/zh-cn/121552) | 14.2″，3024 × 1964 | 10 / 10 | 16 GB，120 GB/s | 72.4 Wh | [3247 / 15196](https://browser.geekbench.com/macs/macbook-pro-14-inch-2024-10c-cpu) |

Geekbench 数据取自查询时的用户提交均值，会随样本更新。M4 的单核和多核成绩分别约为 M2 的 1.38 和 1.57 倍。游戏暂用 105 和 147 作为性能指数。CPU 测试不能直接推导 GPU 帧率、续航或实际温度。模型表中的功耗、充电限制、散热和热容均为玩法假设。实际运行状态仍由设备核心提供。

## 桌面与屏幕

参照 [Apple 的 Mac 桌面指南](https://support.apple.com/zh-cn/guide/mac-help/mh40612/mac)，顶部保留菜单栏，中间放应用窗口，底部程序坞直接启动六款现有应用。点击左上角或 About 查看硬件。右上角和活动监视器显示功耗、温度和网络。Window 菜单可显示桌面、切换应用和分屏。红黄绿控件负责关闭、最小化、最大化和还原。Esc 收起菜单。壁纸为项目着色器生成，图标使用项目现有素材和绘制图形。

模型复用原课堂的几何体，按机身宽度等比例缩放，未单独重建每款机身的接口和厚度。屏幕纹理共用 1280 × 832，按原生尺寸计算逻辑布局，投影和点击使用同一块屏幕几何。屏幕纵横比与 Pro 原生比例的偏差约 0.08%。机型元数据由 Systems/Device/classroom.mjs 分派，非 Mac 继续使用原界面。

## 验证

分别用两条启动命令加 -Capture 验证 UE5 课堂、桌面打开及 Blockfall 输入。运行以下命令使用真实 Host 快照检查两个型号的菜单、单窗口、分屏和状态面板。GODOT 指向 Godot 4.5.1 控制台版。

~~~powershell
$stage = 'UE5/Saved/Playable'
New-Item -ItemType Directory -Force "$stage/tests" | Out-Null
Copy-Item tests/mac_preview.gd "$stage/tests" -Force
node tests/mac_samples.mjs $stage
& $env:GODOT --path $stage --script res://tests/mac_preview.gd --quit-after 80
~~~
