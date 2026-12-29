# 应用流量

Data/Network/apps.json 中 rotation 根据客户端顺序循环分配主要应用。lesson(duration) 从当前模拟时刻开始按独立 traffic 随机流错开首次请求，以后按 interval_us 固定间隔启动请求。应用可以并发，第二台设备还在第 60 秒发起一次大文件下载。下载文件以字节计，其他时间参数以微秒计。若课程结束时仍有请求在途，报告仅包含已观察的结果。

online_game、conference 是双向 UDP。browser、leaderboard、video、update、sync 和 download 使用 HTTP 类事务。视频每个成功分段延长播放截止时间，buffer_us 表示当前剩余缓冲。更新与同步使用较低优先级。offline 不申请租约、不发包。程序内可调用 Apps::request(client,name,callback) 在同一设备额外启动请求。

默认应用是低负载的采样模型，不代表商业应用实测速率。UDP 的 timeout_us 同时表达时延容忍度。所有客户端访问同一个外部服务器，未实现视频码率自适应和多域名资源图。协议固定开销按模型常量处理。修改 rotation 和 applications 即可更换应用组合。
