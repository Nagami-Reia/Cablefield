# BUNDES v0.6-alpha.1

原仓库压缩包具备入口、参考内核、测试、实验与清单。Tools/bundes.py 使用 Python 3.10+ 标准库核对 32 项并展开到 .local。Windows 上 RUNTIME/runtime、EXPERIMENTS/experiments 会被合并，适配脚本统一小写以确保 Python 包可发现。压缩包保持原值。

已读入口和 0.6 治理规则。Kernel 提供任务归属、范围、依赖、预算、授权、评审、返工、扩展和检查点。脚本使用现有 Kernel 按 Simulation.cpp、Systems.cpp、Classroom.cpp 划分工作，qa 依赖三者。bootstrap.json 仅记录准备状态，未虚构独立审批或真实并发执行。15 个单测及 compare.py 成功。无常驻服务，无自动 Git 操作，未加入运行期模块。
