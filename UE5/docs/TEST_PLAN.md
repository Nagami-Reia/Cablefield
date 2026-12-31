# 验收路径

先 Verify 校验原始文件、LFS 和 BUNDES。再 Test 强制 UBT 扫描新源文件，加载 Classroom，运行 Cablefield 过滤器。检查退出码、用例数量、运行日志和截图。不得用命令退出成功代替用例发现。回归范围见 [测试报告](TEST_REPORT.md)。正式模型集成、跨平台回放、长时间操作和打包分发需另设测试。
