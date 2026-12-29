# WifiSim 分析

simulation/wifi_sim.gd 的 configure 读取回合和升级参数，step 返回 ping_ms、packet_loss、disconnected 和 boost_active。两个正弦分量叠加每 13 秒末尾的尖峰。升级每级乘 0.70，主动增强乘 0.25，持续 8 秒、冷却 12 秒。延迟下限 18 ms，丢包率限制在 0 到 65%，掉线还取决于峰值相位。该机制提供可预测的课堂压力，但没有链路发送或 RTT 探针，不能推导共享吞吐。
