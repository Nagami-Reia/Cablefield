# 教室暗装配电箱 AL-03

箱体中心为墙面原点，Blender 以米存储，建模脚本输入为毫米。前方为 Blender −Y，导出后为 Godot +Z。使用 Blender 5.3 后台执行 build.py，可重新生成 ClassroomPanel.blend 及 assets/models/gltf/ClassroomPanel.glb。中文与英文字形在 Windows 本机转为几何体。无外链纹理或外部品牌模型。游戏关卡沿用原教室 GLB，加载时隐藏原配电箱与明管。背箱嵌入墙体，原墙网格未做破坏性布尔切割。

[施耐德中国天朗 12 位暗装箱尺寸说明](https://www.schneider-electric.cn/zh/faqs/FA416475/) 给出外廓 330 × 259.7 × 118.2 mm。参照[配电箱产品目录第 25 页](https://device.report/m/5b32bbfda81adb677c32117e7784bcc95121becf87533346469fa9c070936b46.pdf#page=25)确定前后比例。按游戏美术需要简化门、拨杆、背箱和四联开关。拨杆 Lever_00 至 Lever_07 与 Door 具有独立 X 轴转点。游戏角色按 B 查看，空格开合，鼠标点击或上下拖动。L 切换三组照明，R 复位跳闸分路，Esc 返回。查看时课堂继续计时。

## 计量和游戏假设

- [供电营业规则](https://zfxxgk.ndrc.gov.cn/upload/images/20242/20242188575243.pdf#page=25) 中的单相 220 V 偏差区间用于显示告警。进线和母线分开显示，忽略线路阻抗。断电时仍可读到上游进线电压。
- [正泰 NJVA1](https://www.chint.net/products/966?tp=2) 的默认过欠压切断点 270 和 170 V、恢复点 255 和 190 V、30 s 恢复延时作为模拟参考。0.2 s 滤波为玩法假设。独立保护器动作不会改变机械手柄位置。
- 过流按[施耐德 iK60 曲线](https://ckm-content.se.com/ckmContent/sfc/servlet.shepherd/document/download/0691H00000DxLluQAF)量级近似。热累积、冷却、磁脱扣时间及 4.5 秒复位锁定只用于游戏。总闸 32 A、灯路 10 A、插座与多媒体 16 A 为虚拟场景假设。防浪涌排插升级改为带独立电压保护和恢复延时，不改墙内额定值。
- 前四后两盏教室灯和两盏板灯按每盏 36 W 估计，参考[福州达明小学采购记录](https://www.gl.gov.cn/xjwz/zwgkml/zdlyxxgk/zfcg/zhbgg/zbgg_jyj/202608/t20260811_5357543.htm)。多媒体借用现有 MiniITX 屏幕，整组假定 120 W。总计 408 W。固定功率因数 0.95 和适配器效率 0.90 均为估算。设备仅计 external_supply_w，既不叠加电池放电，也不叠加机器内部消耗。
- 每模拟秒的电压事件率和插座瞬时故障率仅作测试及玩法参数，不代表学校实测概率。新游戏使用独立种子，重试保留本局种子，--fixed-line 复用课表种子。默认课堂不会因为普通笔记本充电而必然跳闸。
- 运行 tests/panel_grid.gd 验证开盖、拾取、拖动、联锁、故障和恢复。UE5/Run.ps1 -Capture 通过现有课堂桥接层验证实际显示和鼠标操作。此模型与参数只供游戏使用，不能作为实际配电设计或施工依据。
