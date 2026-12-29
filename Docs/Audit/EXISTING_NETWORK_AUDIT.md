# 原型审计

只读审计 Nagami-Reia/Cablefield 的 feat/playable-rounds，提交 76b774e70fc194410b92f9e2df7b1a3c9fdfea18。新分支从 main 6605bf3 分出。

simulation/round_controller.gd 第 33、59、142、203 行分别创建、初始化、激活增强、推进 WifiSim。simulation/device_sim.gd 的笔记本处理热量和供电，手机用于离线操作。两者没有独立包队列，也没有同学争抢无线资源的设备图。content/round_defs.gd 四组基线延迟为 55、85、220、160 ms，损失基线 3%、6%、22%、14%，波幅 45、75、160、120 ms。以上属于玩法配置，未作为实测网络数据。
