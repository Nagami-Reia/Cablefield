# 配置与运行

在仓库根目录执行。需要 CMake 3.20+、C++20 编译器。首次配置下载固定 SHA256 的 nlohmann/json 3.11.3 与 Catch2 2.13.10，离线包使用额外参数 -DDEPS="$PWD/deps"。Python 只供校验和分析使用。

```sh
cmake -S Systems/Network -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j 4
ctest --test-dir build --output-on-failure
build/cablefield-net exercise > lesson.json
build/cablefield-net replay lesson.json > replay.json
build/cablefield-net ping --log packets.jsonl
build/cablefield-net trace
build/cablefield-net speedtest
build/cablefield-net simulate --seed 73 --clients 50 --fault 7 10000000 5000000
python3 -m pip install jsonschema numpy pandas matplotlib
python3 Tools/validate.py
python3 Tools/analyze.py build/netbench
```

Data/Network 下 school_wifi.json 合并拓扑、无线、基础设施、故障和诊断配置。apps.json 合并协议及应用配置。复制两份到新目录，执行 python3 Tools/validate.py 路径，再设置环境变量 CF_NET_DATA 为该目录。配置时间以微秒为主，故障 min_s、max_s 使用秒。--fault 后接节点、起始微秒与持续微秒，可重复。--log 逐事件输出，整课日志可能很大。

topology、clients、status 显示初态。simulate 和 report 执行普通课程，faults 只推进故障。exercise 额外叠加演练和测速。monitor 分时间段采样吞吐和主动探测，结束输出 JSON。netbench courses 输出逐课统计。完整结果位于 result，运行计划位于 plan。
