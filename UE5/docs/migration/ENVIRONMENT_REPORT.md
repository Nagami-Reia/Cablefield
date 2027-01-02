# 设备与工具

2026-12-28 初检。Windows 11 家庭中文版 10.0.26300 x64，Intel Core Ultra X7 358H，32 GiB RAM。C 盘约 315 GiB、D 盘约 440 GiB 可用。Intel Arc B390 驱动 32.0.101.8991。dxdiag 报告专用 128 MB、共享 18391 MB，DX12、DDI 12、最高 FL 12_2、WDDM 3.2。未按 WMI AdapterRAM 推算独显容量。

沿用 Epic Launcher 20.3.13、UE 5.8.4、Blender 5.3.0、Git 2.56.0.windows.4、LFS 3.8.1 和 UE Python 3.11.8。Git 在当前 Codex 环境可用，其他终端需检查 PATH。未依赖 Windows Store Python 别名。未额外安装可选 IDE 或 gh。

新装 VS 2022 Build Tools 17.14.47、MSVC 14.44.35230、Windows SDK 10.0.22621.0、.NET Framework SDK 4.8。首轮 MSI 被占用，稍后重试成功。独立 4.8.1 开发包取消后改用 VS 组件 4.8。按本机 Windows_SDK.json 和 UBT 实际编译验证。

使用 D3D11、TAA、动态普通阴影，关闭 Lumen、Nanite、虚拟阴影、运动模糊和自动曝光。图形测试已运行，无持续帧率或 DX12 高阶效果验收。
