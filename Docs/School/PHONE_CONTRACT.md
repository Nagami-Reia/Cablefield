# 手机、保管和移动接入 v0.1

基线为 integration/vertical-slice 的 d1192b6。无引擎依赖。配置入口 Data/School/phone-policy.json，由 policy.mjs 的 validate 校验结构与取值，命令由 School.submit 和各领域模块校验。仅使用匿名角色 ID，输入须由可信宿主鉴权，禁止把未经校验的玩家输入直接交给底层设备或 C++ 桥。

## 宿主与时间

```js
import {PhoneSession} from './Systems/School/session.mjs';
const run = new PhoneSession(process.argv[2], {seed:42});
try {
  const result=run.submit('school',{command_id:'day0',actor_id:'runtime',
    at_us:0,type:'SchoolDayStarted',payload:{day:0}});
  if (!result.accepted) throw Error(result.reason_code);
  await run.advance(100000);
  console.log(run.school.status('d3','call'));
} finally {run.close()}
```

默认设备 d1 笔记本、d2 平板、d3 手机。自定义 models、owners 和 Phase 1 scene 时必须一一对应。也可在 Fleet 创建后、第一次 exchange 前绑定 new School(fleet,cfg)。Fleet.advance 使用同一微秒时钟，切分点包含许可到期。暂停时不接受命令也不推进。加速由宿主改变推进量。日序号独立于微秒，0 为周一。只处理调用者提交的上课日和边界，不推断墙上日期。

## 命令

统一使用 command_id、actor_id、at_us、type、payload。当前时刻立即判定，成功返回 accepted 和 OK。相同命令 ID 返回 duplicate。下列手机命令均需 payload.device_id。学校命令通过 school 层，Phase 2 开关机、启动应用和通用条件操作通过 fleet 层。

|执行者|命令与载荷|行为|
|---|---|---|
|runtime|SchoolDayStarted(day)、SchoolDayEnded、ClassStarted(course)、ClassEnded(course)、TermChanged(start,end)|显式开学期、日、课边界。schedule 为外部课表引用，假期和调休由 holidays、extra_days 设定|
|school|GrantCarryPermission、RevokeCarryPermission|学生级审批，授权要求 parent_consent、signed、application、pledge、submitted_to_teacher 均为 true，submitted_day 在首周且不晚于当前日|
|所有者|BringPhone、TakeHome|AtHome ↔ StudentHeld。可记录未获审批但实际携带，status 分开返回资格和未交事实|
|所有者或 homeroom|SubmitPhone|关机、进入 SchoolBox，添加 school 限制，不改变所有权|
|所有者或 activity_teacher|RequestTemporaryUse(start,end,purpose,activity)|普通请求由学生提交，活动申请必须由活动教师提交。时间为当前模拟轴上的微秒|
|homeroom 或 student_office|GrantTemporaryUse(purpose)|在 [start,end) 内领取并进入 AuthorizedTemporaryUse。活动审批仅学生处，普通审批仅班主任|
|所有者、homeroom、student_office|EndTemporaryUse|提前结束，超时或日终也自动回箱。status(id,purpose).permitted 独立判断用途，不替代硬件状态|
|学生、班主任或学校 / general_affairs|ReportStorageFault / RepairStorage|故障时阻止新上交、领取，不放出已有保管设备。报修记录供班主任与总务消费|
|homeroom、school|ReportViolation(event_id,evidence,category,use?)、ConfirmViolation(event_id)|报告须有证据，确认以事件 ID 幂等，分别统计 unsubmitted 和 use。无自动检测|
|homeroom、school|ReturnPhone|仅日终且无有效处罚可退回 StudentHeld。默认自动归还，manual 可改为人工|
|所有者|SetCellularEnabled(enabled)、SetHotspotEnabled(enabled)、AssociateHotspot(client_id)、DisassociateHotspot(client_id)、SelectNetworkPath(client_id,path)|先关联再选 mobile 或 campus。手机自身选 mobile 时 client_id 为手机自身，无需开启热点。客户端仅同所有者的笔记本或平板|
|runtime|SetSignalAvailable(enabled)、SettleUsage|信号开关；输出 UsageSettlement 供后续结算，不扣款也不清账|

常见拒绝原因包括 command、time、paused、duplicate、authority、owner、application、school_day、term、course、storage、custody、not_due、location、request、window、window_or_purpose、permit、evidence、submitted、unavailable、cellular、association、capacity、path。未授权操作不构成自动处罚。

## 优先级与制度来源

written 是提供的八条书面规则摘要。execution 仅含提供的未交手机处罚顺序。首次按一周、此后按学期末。教师个别规则仅预留 use 计数和独立来源条件，不自动执行。电脑、平板无自动上交义务。

defaults 全部为开发假设。按学生和类别计数，跨设备、课程、日切保留。reset_on_term 仅在 TermChanged 生效。last_school_day 取本周不晚于学期末的最后上课日，seven_days 取七个自然日后；没有对应日终时在下次上课日开始补办自动归还。confirmed_device 仅保管涉事机；all_phones 是可选扩大范围。revoke_after=0 禁止自动撤销，combine_use=false 禁止同案并计。寄宿、跨学期特殊情形和其他通讯工具待确认。

TeacherCustody 优先于普通保管及临时许可。Device.custodyLocks 将 school 与 legacy 或具名课堂限制分开。ApplyDeviceCondition / RestoreDeviceCondition 的 condition=seized 可带 source，外部不得使用保留值 school。damage 仍独立。归还不解除损坏、其他保管或自动开机。保管中停机清空运行应用，Device.active 与 DeviceOS 输入门禁继续有效。

## 接入、事件与存档

Phase1 初始化增加可选 mobile 清单。最多 80 个预注册便携 AP，编号 20–99，不参与校园默认分配。每个 AP 独立无线介质，独立到外网服务节点的有向上/下行队列。多个终端共享同一出口。手机自用也经该 AP。切换经既有 Net::roam、连接取消、租约释放和重连实现。桥内 SelectNetworkPath 使用 ap 整数，0 表示原校园 AP。该命令由设备适配层生成，宿主不要将其作为外部命令投递。切换后需要推进 Fleet 并查看桥接 CommandFinished、ConnectionChanged。掉电等物理变化由 Fleet 收集，最多一个 50 ms 交换步延迟。

成功串行发送经过蜂窝边时发 CellularTransfer，按包 ID 与 AP ID 组合去重，计链路字节，含协议包及独立重传包，不重复计无线接入段。DataUsageRecorded 区分 own/shared，方向以手机为准。metrics(id,window_us) 提供实测窗口收发速率及终端 RTT、丢包与抖动。抖动为最近最多 64 个 Phase 1 窗口均值之间的平均绝对变化，非原始逐包抖动。无线使用静态虚构 4G/5G 参数和有无信号，未实现连续信号场或真实运营商。DNS/DHCP 仍为统一仿真服务，移动路径也可能受其可达性影响。移动流量触发限时发射功率，发热与电量由 Device.tick 统一积分。

school.drain()、fleet.drain() 和 advance 返回的桥接事件分别消费。各流独立编号，按来源与 event_id 识别。学校流带 schema_version、sequence、at_us、entity_id、cause_id、payload。除命令事件外包括 CustodyChanged、PenaltyApplied、PenaltyExpired、ViolationConfirmed、HotspotAssociated、HotspotStateChanged、HotspotDisconnected、NetworkPathChanged、DataUsageRecorded、UsageSettlement。学校路径事件表示请求，桥接路径事件表示已执行。

School.snapshot() 记录规则、day、course、审批、来源限制、保管历史、处罚、用量与去重键。School.restore 仅供同一模拟时刻且已还原设备及网络的宿主。包含在途包时统一使用 PhoneSession.snapshot() 与 await PhoneSession.load(exe,saved)，通过种子、场景、配置及输入序列重新运行并深比较，重放时不重复向外投递历史事件。所有输入必须走该会话，命令与 advance 串行执行。只支持同版可信存档，重建时间与历史长度相关。事件、计费明细及去重账本需按存档周期保留，目前未实现跨账期压缩或热插拔新硬件。
