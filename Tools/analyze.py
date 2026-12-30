"""From repository root: python Tools/analyze.py /path/to/netbench."""
import json
import os
import platform
import subprocess
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
from matplotlib import pyplot as plt
import numpy as np
import pandas as pd

dest = Path("Docs/Network")


def run(arg):
    return subprocess.check_output([sys.argv[1], str(arg)], text=True)


def performance():
    rows = []
    for count in (20, 50, 100, 500):
        trials = [json.loads(run(count)) for _ in range(3)]
        rows.append(sorted(trials, key=lambda row: row["wall_s"])[1])
    doc = f"""# 校园网络性能基线

运行环境为 {platform.system()} {platform.release()}，{platform.machine()}，CMake Release。每档 3 次独立进程，取墙钟时间居中的一次。固定种子 42。每个客户端在前 0.5 秒每 10 ms 同步发送 1 个 1000 B UDP 包至外网服务器，后 0.5 秒排空。每档总模拟时间为 1 秒。统计包含生成、传输、调度和丢弃，排除拓扑初始化及报告序列化。

|客户端|节点/链路|投递/生成|吞吐 Mbps|峰值排队包|事件数|事件/秒|墙钟秒|模拟倍速|峰值 RSS MiB|定时器 ns/项|总成本 µs/发包|
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
"""
    for row in rows:
        doc += ("|{clients}|{nodes}/{links}|{received}/{packets}|{mbps:.2f}|{peak_queue}|"
                "{events}|{events_s:.0f}|{wall_s:.5f}|{sim_wall:.2f}|{peak_mib:.2f}|"
                "{timer_ns:.1f}|{packet_us:.2f}|\n").format(**row)
    doc += """
事件数统计调度回调。峰值排队取单条链路的最大记录。定时器单测将同数量空回调以打散的时间戳入队并排空，计入堆操作及调用成本。总成本以全部生成包为分母，拥堵导致提前丢弃会降低单包处理量。RSS 为整个进程高水位，含定时器单测，平台不支持时为 −1。该基线没有持续在线性能承诺。

复现时从仓库根目录执行 `python Tools/analyze.py /path/to/netbench`，依赖 NumPy、Pandas、Matplotlib。
"""
    (dest / "PERFORMANCE_REPORT.md").write_text(doc, encoding="utf8")


def courses():
    samples = pd.DataFrame(json.loads(line) for line in run("courses").splitlines())
    assert len(samples) == samples.seed.nunique() == 1000
    defaults = Path(os.getenv("CF_NET_DATA", "Data/Network")) / "school_wifi.json"
    config = json.loads(defaults.read_text())
    targets = {f["node"]: f["probability"]*100 for f in config["faults"]}
    faults = pd.DataFrame((f for events in samples.faults for f in events),
                          columns=["node", "duration_us", "recovered_us"])
    doc = """# 45 分钟课程批量验证

种子 10000–10999，各运行一次 2700 秒离散事件模拟。按种子轮换 20/50 客户端与两种流量组合。每分钟第 30 秒轮换设备，探测组发 2 个 96 B UDP 包，突发组发 12 个 1400 B UDP 包，均发往校外。测试刻意使用稀疏负载，平均速率以整节课为分母，不能用于估计饱和容量。

|节点|配置目标/课|发生课程|实测比例|平均计划持续秒|成功探测/事件|平均恢复确认 ms|
|---|---:|---:|---:|---:|---:|---:|
"""
    rates = []
    for node, target in targets.items():
        group = faults[faults.node == node]
        hits = sum(any(f["node"] == node for f in events) for events in samples.faults)
        rates.append(hits/10)
        recovered = group.recovered_us.dropna()
        duration = f"{group.duration_us.mean()/1e6:.2f}" if len(group) else "—"
        lag = f"{recovered.mean()/1000:.2f}" if len(recovered) else "—"
        doc += (f"|{node}|{target}%|{hits}|{hits/10:.1f}%|{duration}|"
                f"{len(recovered)}/{len(group)}|{lag}|\n")
    doc += """
持续时间来自已调度故障窗口。窗口结束即从受影响侧发送双向探测，失败则间隔 1 秒重试，最多 10 秒，课末截断。恢复确认从计划结束算至首次成功收到回包，包含返程延迟。探测不计入负载指标。故障统计为模拟样本，未采集真实校园观测值。低频事件的抽样波动可能较大。

|客户端|流量|课数|平均有效 bit/s|成功包单向延迟 P50/P95/P99 ms|每课平均丢包率|每课丢包 P95/最大|
|---:|---|---:|---:|---:|---:|---:|
"""
    for (count, profile), group in samples.groupby(["clients", "profile"]):
        delays = np.concatenate(group.delays_us.to_list()) / 1000
        pct = "/".join(f"{v:.3f}" for v in np.percentile(delays, [50, 95, 99]))
        doc += (f"|{count}|{profile}|{len(group)}|{group.bps.mean():.3f}|{pct}|"
                f"{group.loss.mean():.4%}|{group.loss.quantile(.95):.4%}/{group.loss.max():.4%}|\n")
    doc += "\n![Fault frequency](fault-rates.png)\n\n原始逐课 JSON 行可通过 `netbench courses` 重建。\n"
    (dest / "STATISTICS.md").write_text(doc, encoding="utf8")
    x = np.arange(len(targets))
    plt.bar(x-.18, list(targets.values()), .36, label="Default target")
    plt.bar(x+.18, rates, .36, label="1,000 simulated lessons")
    plt.xticks(x, [f"{config['nodes'][str(n)]} {n}" for n in targets])
    plt.ylabel("Lessons with a fault (%)")
    plt.legend()
    plt.tight_layout()
    plt.savefig(dest / "fault-rates.png", dpi=130)


if __name__ == "__main__":
    performance()
    courses()
