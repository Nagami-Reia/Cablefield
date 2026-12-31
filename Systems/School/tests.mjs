import assert from 'node:assert/strict';
import {test} from 'node:test';
import {fixture} from './fixture.mjs';
import {policy} from './policy.mjs';
import {releaseDay} from './calendar.mjs';

const day=(t,n)=>t.act('SchoolDayStarted','runtime',{day:n});
const end=t=>t.act('SchoolDayEnded','runtime');
function start(cfg=policy()){
  const t=fixture({cfg});
  day(t,0);t.act('BringPhone');return t;
}
function deny(t,...args){assert.equal(t.s.submit(t.cmd(...args)).accepted,false)}
function report(t,event_id='v',id='d3',category='unsubmitted'){
  t.act('ReportViolation','homeroom',{event_id,category,evidence:'observed'},id);
}
function confirm(t,event_id='v',id='d3'){
  t.act('ConfirmViolation','school',{event_id},id);
}
const application={parent_consent:true,signed:true,pledge:true,application:true,submitted_to_teacher:true,submitted_day:0};
test('P01 carry does not grant use',()=>{
  const t=start(),status=()=>t.s.status('d3','call');
  assert(!status().carry_permission);
  deny(t,'GrantCarryPermission','school',{...application,signed:false});
  t.act('GrantCarryPermission','school',application);
  assert(status().carry_permission&&!status().permitted);
  t.act('RevokeCarryPermission','school');
  assert(!status().carry_permission);
});
test('P02 submit shuts down and locks',async()=>{
  const t=start();t.device('d3','PowerOn');await t.advance(1000000);
  t.act('SubmitPhone');
  const d=t.f.devices.get('d3');
  assert(d.seized&&!d.active&&d.power==='off');
  assert.throws(()=>d.action('PowerOn',{}),/restricted/);
  assert.throws(()=>d.action('LaunchApp',{app_id:'relay'}),/restricted/);
  deny(t,'SetHotspotEnabled','player',{enabled:true});
  assert.deepEqual(t.s.state.counts,{});
});
test('P03 ordinary and punitive custody',()=>{
  const t=start();t.act('SubmitPhone');t.act('BringPhone','player',{},'d4');
  report(t,'v','d4');confirm(t,'v','d4');end(t);
  assert.equal(t.s.state.phones.d3.location,'StudentHeld');
  assert.equal(t.s.state.phones.d4.location,'TeacherCustody');
  deny(t,'ReturnPhone','homeroom',{},'d4');
});
test('P04 physical operation without detection',async()=>{
  const t=start();t.device('d3','PowerOn');await t.advance(1000000);
  assert(t.s.status('d3').unsubmitted&&t.f.devices.get('d3').active);
  assert.deepEqual(t.s.state.reports,[]);
  report(t);assert.deepEqual(t.s.state.counts,{});
});
test('P05 first confirmation',()=>{
  const t=start();report(t);confirm(t);
  const x=t.s.state.phones.d3;
  assert.equal(x.custodian,'homeroom');assert.equal(x.penalties[0].release_at,4);
  end(t);day(t,4);end(t);assert.equal(x.location,'StudentHeld');
});
test('P06 second handset, course and semester boundaries',()=>{
  const t=start();report(t);confirm(t);end(t);day(t,1);
  t.act('ClassStarted','runtime',{course:'c1'});t.act('ClassEnded','runtime',{course:'c1'});
  t.act('BringPhone','player',{},'d4');report(t,'second','d4');confirm(t,'second','d4');
  assert.equal(t.s.state.phones.d4.penalties[0].release_at,109);
  assert.equal(t.s.state.phones.d3.penalties.length,1);
  assert.equal(t.s.status('d4').school_offense_counts.unsubmitted,2);
  end(t);day(t,109);end(t);
  assert.equal(t.s.status('d4').school_offense_counts.unsubmitted,2);
  assert(!t.f.devices.get('d4').seized);
  t.act('TermChanged','runtime',{start:112,end:200});assert.deepEqual(t.s.state.counts,{});
});
test('P07 duplicate evidence and independent categories',()=>{
  const t=start();report(t,'u','d3','use');confirm(t,'u');
  report(t);const cmd=t.cmd('ConfirmViolation','school',{event_id:'v'});
  assert(t.s.submit(cmd).accepted);assert(!t.s.submit(cmd).accepted);confirm(t);
  assert.equal(t.s.state.phones.d3.penalties.length,1);
  assert.deepEqual(t.s.state.counts.player,{unsubmitted:1,use:1});
});
test('P08 approval binds device, window, role, purpose',async()=>{
  const t=start();t.act('SubmitPhone');
  const p={purpose:'call',start:20,end:41,activity:true};
  t.act('RequestTemporaryUse','activity_teacher',p);
  deny(t,'GrantTemporaryUse','student_office',p);
  await t.advance(20);deny(t,'GrantTemporaryUse','homeroom',p);
  deny(t,'GrantTemporaryUse','student_office',p,'d4');
  deny(t,'GrantTemporaryUse','student_office',{purpose:'other'});
  t.act('GrantTemporaryUse','student_office',p);
  assert(t.s.status('d3','call').permitted&&!t.s.status('d3','game').permitted);
  await t.advance(21);assert(t.f.devices.get('d3').seized);
  const q={purpose:'call',start:41,end:70};
  t.act('RequestTemporaryUse','player',q);t.act('GrantTemporaryUse','homeroom',q);
  t.act('EndTemporaryUse');assert(t.f.devices.get('d3').seized);
});
test('P09 sources remain independent',()=>{
  const t=start();report(t);confirm(t);
  t.device('d3','ApplyDeviceCondition',{condition:'damage'});
  t.device('d3','ApplyDeviceCondition',{condition:'seized'});
  t.device('d3','RestoreDeviceCondition',{condition:'seized'});
  const d=t.f.devices.get('d3');assert(d.seized&&d.damage);
  end(t);day(t,4);end(t);assert(!d.seized&&d.damage);
});
test('P10 storage fault',()=>{
  const t=start();t.act('SubmitPhone');t.act('ReportStorageFault');
  deny(t,'ReturnPhone','player');deny(t,'RepairStorage','player');
  assert(t.f.devices.get('d3').seized);t.act('RepairStorage','general_affairs');
  assert(t.s.drain().some(e=>e.type==='ReportStorageFault'));
});
test('P11 holidays, pause, explicit days, seven days',async()=>{
  const cfg=policy();cfg.defaults.holidays=[4];
  const t=start(cfg);report(t);confirm(t);
  assert.equal(t.s.state.phones.d3.penalties[0].release_at,3);
  t.f.paused=true;deny(t,'SchoolDayEnded','runtime');await t.advance(50000);assert.equal(t.f.now,0);
  t.f.paused=false;end(t);deny(t,'SchoolDayStarted','runtime',{day:5});
  day(t,3);end(t);assert(!t.f.devices.get('d3').seized);
  cfg.defaults.week='seven_days';assert.equal(releaseDay(cfg.defaults,3,'week'),10);
});
test('P16 directional accounting, transfer idempotence',()=>{
  const t=start();
  for(const [id,direction,shared,bytes] of [['a','tx',false,18],['b','rx',true,900],['b','rx',true,900]])
    t.s.receive({type:'CellularTransfer',entity_id:'d3',at_us:0,cause_id:id,payload:{transfer_id:id,direction,bytes,shared}});
  const x=t.s.state.phones.d3;
  assert.equal(x.rx_bytes,900);assert.equal(x.own.tx_bytes,18);assert.equal(x.shared.rx_bytes,900);
  t.act('SettleUsage','runtime');assert.equal(t.s.drain().find(e=>e.type==='UsageSettlement').payload.total,918);
});
test('P17 JSON restart, resume and replay',()=>{
  function run(){
    const t=start();t.act('GrantCarryPermission','school',application);
    t.s.receive({type:'CellularTransfer',entity_id:'d3',at_us:0,payload:{transfer_id:'1',direction:'rx',bytes:7,shared:false}});
    report(t);confirm(t);end(t);
    return t;
  }
  const a=run(),b=run();
  assert.deepEqual(a.s.snapshot(),b.s.snapshot());
  const saved=JSON.parse(JSON.stringify(a.s.snapshot()));
  const resumed=fixture();resumed.s.restore(saved);assert.deepEqual(resumed.s.snapshot(),saved);
  for(const t of [a,resumed]){
    t.s.submit({command_id:'next',actor_id:'runtime',type:'SchoolDayStarted',payload:{day:4},at_us:0});
    assert(t.s.submit({command_id:'end',actor_id:'runtime',type:'SchoolDayEnded',payload:{},at_us:0}).accepted);
  }
  assert.deepEqual(resumed.s.snapshot(),a.s.snapshot());
});
test('caps, path selection, disassociation and depleted battery',async()=>{
  const cfg=policy();cfg.models.pocket.limit=1;
  const t=start(cfg);
  for(const id of ['d1','d2','d3'])t.device(id,'PowerOn');
  await t.advance(1000000);
  t.act('SetCellularEnabled','player',{enabled:true});
  t.act('SetHotspotEnabled','player',{enabled:true});
  t.act('AssociateHotspot','player',{client_id:'d1'});
  deny(t,'AssociateHotspot','player',{client_id:'d2'});
  t.act('SelectNetworkPath','player',{client_id:'d1',path:'mobile'});
  t.act('DisassociateHotspot','player',{client_id:'d1'});
  assert.equal(t.f.devices.get('d1').route,'campus');
  const phone=t.f.devices.get('d3');
  phone.wh=phone.p.cutoff_wh+0.000001;
  await t.advance(100000);
  assert.equal(phone.power,'off');
  assert(!t.s.state.phones.d3.hotspot_enabled);
});
test('manual return, activity approval and alternate policy defaults',()=>{
  const cfg=policy();Object.assign(cfg.defaults,{return_on:'manual',combine_use:true,revoke_after:1});
  const t=start(cfg);
  t.act('GrantCarryPermission','school',application);
  t.act('ReportViolation','school',{event_id:'v',category:'unsubmitted',evidence:'record',use:true});
  confirm(t);
  assert(!t.s.status('d3').carry_permission);
  assert.equal(t.s.status('d3').school_offense_counts.use,1);
  end(t);day(t,4);end(t);
  assert(t.f.devices.get('d3').seized);
  t.act('ReturnPhone','homeroom');
  assert(!t.f.devices.get('d3').seized);
});
