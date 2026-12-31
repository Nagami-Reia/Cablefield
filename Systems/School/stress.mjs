import assert from 'node:assert/strict';
import {fixture} from './fixture.mjs';

async function scenario(seed,exe){
  let rng=seed;
  const pick=()=>((rng=(Math.imul(1664525,rng)+1013904223)>>>0)>>>16)%10;
  const students=Array.from({length:50},(_,i)=>'s'+i);
  const opts={seed,exe,models:students.flatMap(()=>['pocket','air']),owners:students.flatMap(v=>[v,v])};
  const {s,f,bridge,act,cmd,device,advance}=fixture(opts);
  let bytes=0,confirmed=0,blocked=0;
  const start=performance.now();
  try{
    for(const day of [0,1,2,3,4,7]){
      act('SchoolDayStarted','runtime',{day});
      const active=[];
      for(const [i,owner] of students.entries()){
        const id='d'+(2*i+1),client='d'+(2*i+2),x=s.state.phones[id];
        if(x.location==='TeacherCustody'){
          assert(!s.submit(cmd('ReturnPhone','homeroom',{},id)).accepted);
          blocked++;continue;
        }
        if(x.location==='AtHome')act('BringPhone',owner,{},id);
        if(pick()<3){
          const event_id=day+'/'+id;
          act('ReportViolation','homeroom',{category:'unsubmitted',evidence:'test',event_id},id);
          act('ConfirmViolation','school',{event_id},id);
          confirmed++;
        }else if(!exe || pick()<4)act('SubmitPhone',owner,{},id);
        else{
          active.push([id,client,owner]);
          device(id,'PowerOn');device(client,'PowerOn');
        }
      }
      if(exe){
        await advance(1000000);
        for(const [id,client_id,owner] of active){
          act('SetCellularEnabled',owner,{enabled:true},id);
          act('SetHotspotEnabled',owner,{enabled:true},id);
          act('AssociateHotspot',owner,{client_id},id);
          act('SelectNetworkPath',owner,{client_id,path:'mobile'},id);
        }
        await advance(250000);
        const es=await f.advance(f.now+500000,active.map(([id,client])=>cmd('RequestTraffic',client,{profile:'online_game'},client)));
        assert(es.some(e=>e.type==='CellularTransfer'));
        for(const [id,client,owner] of active){
          act('SubmitPhone',owner,{},id);device(client,'PowerOff');
        }
        await advance(500000);
        assert(!f.drain().some(e=>e.type==='CommandFinished'&&!e.payload.accepted));
      }
      act('SchoolDayEnded','runtime');
      for(const x of Object.values(s.state.phones)){
        assert(!x.clients.length&&!x.hotspot_enabled);
        assert.equal(x.location==='TeacherCustody',x.penalties.some(p=>p.active));
        assert(x.rx_bytes>=0&&x.tx_bytes>=0);
      }
      for(const d of f.devices.values())assert(!d.route||d.route==='campus');
      s.drain();f.drain();
    }
    assert.equal(Object.values(s.state.counts).reduce((v,c)=>v+c.unsubmitted,0),confirmed);
    for(const x of Object.values(s.state.phones))bytes+=x.rx_bytes+x.tx_bytes;
    const cpp=bridge?await bridge.report():null;
    if(cpp)assert.equal(bytes,cpp.net.links.filter(l=>(l.src===1&&l.dst>=20&&l.dst<70)||(l.dst===1&&l.src>=20&&l.src<70)).reduce((n,l)=>n+l.bytes,0));
    return {seed,confirmed,blocked,bytes,cpp_peak_KiB:cpp?.cpp_peak_KiB,ms:Math.round(performance.now()-start)};
  }finally{bridge?.close()}
}
for(let cycle=1;cycle<=Number(process.env.CYCLES??1);cycle++)for(let seed=1;seed<=10;seed++){
  const result=await scenario(seed,process.argv[2]);
  await new Promise(resolve=>setTimeout(resolve,30));
  global.gc?.();
  console.log(JSON.stringify({cycle,...result,heap:process.memoryUsage().heapUsed}));
}
