import assert from 'node:assert/strict';
import {fixture} from './fixture.mjs';
import {policy} from './policy.mjs';

const exe=process.argv[2];
assert(exe,'pass device-bridge executable');
async function run(mode){
  const cfg=policy();
  cfg.fictional_radio['4G'].reverse_mbps=1;
  const {s,f,bridge,act,device,advance}=fixture({exe,cfg});
  const phone=s.state.phones.d3,d=f.devices.get('d3');
  try{
    act('SchoolDayStarted','runtime',{day:0});
    act('BringPhone');
    for(const id of ['d1','d2','d3'])device(id,'PowerOn');
    await advance(1000000);
    if(mode!=='control'){
      act('SetCellularEnabled','player',{enabled:true});
      act('SetHotspotEnabled','player',{enabled:true});
      for(const client_id of ['d1','d2','d3']){
        if(client_id!=='d3')act('AssociateHotspot','player',{client_id});
        act('SelectNetworkPath','player',{client_id,path:'mobile'});
      }
    }
    const path=await advance(300000);
    assert(!path.some(e=>e.type==='CommandFinished'&&!e.payload.accepted));
    const traffic=['d1','d2','d3'].map((id,i)=>({type:'RequestTraffic',command_id:'download/'+i,
      actor_id:id,at_us:f.now,payload:{device_id:id,profile:i===2?'online_game':'download'}}));
    const events=await f.advance(f.now+2000000,traffic);
    const {net}=await bridge.report();
    const link=(a,b)=>net.links.find(l=>l.src===a&&l.dst===b);
    const energy={wh:d.wh,temp:d.temp,watts:d.watts};
    if(mode==='control'){
      assert.equal(link(1,20).bytes,0);
      return energy;
    }
    assert.equal(phone.clients.length,2);
    const metrics=s.metrics('d3',2000000);
    assert.equal(metrics.endpoints.length,3);
    assert.equal(metrics.rx_bps,phone.rx_bytes*4);
    assert.equal(metrics.tx_bps,phone.tx_bytes*4);
    assert.equal(phone.rx_bytes,link(1,20).bytes);
    assert.equal(phone.tx_bytes,link(20,1).bytes);
    assert(phone.rx_bytes>10000 && phone.rx_bytes<=250000);
    assert(phone.shared.rx_bytes>0 && phone.own.tx_bytes>0);
    assert(link(20,100).bytes>0 && link(20,101).bytes>0);
    const entry=events.find(e=>e.type==='CellularTransfer');
    const prev=phone.rx_bytes+phone.tx_bytes;
    s.receive(entry);
    assert.equal(phone.rx_bytes+phone.tx_bytes,prev);
    if(mode==='off')device('d3','PowerOff');
    if(mode==='signal')act('SetSignalAvailable','runtime',{enabled:false});
    if(mode==='submit')act('SubmitPhone');
    if(mode==='empty'){
      d.supply=0;d.wh=d.p.cutoff_wh;
      d.settle();f.collect();
    }
    if(mode==='seize'){
      act('ReportViolation','homeroom',{event_id:'v',category:'unsubmitted',evidence:'observed'});
      act('ConfirmViolation','school',{event_id:'v'});
    }
    const back=await advance(400000);
    assert(!back.some(e=>e.type==='CommandFinished'&&!e.payload.accepted));
    assert(!phone.hotspot_enabled&&!phone.cellular_enabled&&!phone.clients.length);
    assert.equal(s.drain().filter(e=>e.type==='HotspotDisconnected').length,2);
    assert(back.some(e=>e.type==='NetworkPathChanged'&&e.entity_id==='d1'&&e.payload.ap===10));
    const result=await f.advance(f.now+1000000,[{...traffic[0],at_us:f.now,command_id:'fallback',
      payload:{device_id:'d1',profile:'online_game'}}]);
    assert(result.some(e=>e.type==='RequestFinished'&&e.cause_id==='fallback'&&e.payload.ok));
    assert.equal(phone.rx_bytes+phone.tx_bytes,prev);
    console.log(mode,energy,phone.rx_bytes,phone.tx_bytes);
    return energy;
  }finally{bridge.close()}
}
const baseline=await run('control');
console.log('control',baseline);
for(const mode of ['off','signal','submit','empty','seize']){
  const sample=await run(mode);
  assert(sample.watts>baseline.watts&&sample.temp>baseline.temp&&sample.wh<baseline.wh);
}

// Checkpoint with frames still in flight, then compare future accounting.
const {PhoneSession}=await import('./session.mjs');
const original=new PhoneSession(exe);
let loaded;
try{
  let i=0;
  function cmd(layer,type,device_id,p={},actor_id='player'){
    const r=original.submit(layer,{command_id:'replay/'+ ++i,type,at_us:original.fleet.now,actor_id,payload:{device_id,...p}});
    assert(r.accepted,r.reason_code);
  }
  cmd('school','SchoolDayStarted','d3',{day:0},'runtime');
  cmd('school','BringPhone','d3');
  for(const id of ['d1','d3'])cmd('fleet','PowerOn',id);
  await original.advance(1000000);
  for(const type of ['SetCellularEnabled','SetHotspotEnabled'])cmd('school',type,'d3',{enabled:true});
  cmd('school','AssociateHotspot','d3',{client_id:'d1'});
  cmd('school','SelectNetworkPath','d3',{client_id:'d1',path:'mobile'});
  await original.advance(1300000);
  await original.advance(1600000,[{type:'RequestTraffic',command_id:'pending',actor_id:'d1',
    at_us:1300000,payload:{device_id:'d1',profile:'download'}}]);
  const save=original.snapshot();
  loaded=await PhoneSession.load(exe,save);
  await original.advance(2100000);
  await loaded.advance(2100000);
  assert.deepEqual(loaded.snapshot(),original.snapshot());
  assert(loaded.school.state.phones.d3.rx_bytes>save.school.state.phones.d3.rx_bytes);
  console.log('P17 active bridge replay OK');
}finally{original.close();loaded?.close()}
