import assert from 'node:assert/strict';
import {Fleet,Phase1} from '../Device/fleet.mjs';
import {School} from './phone.mjs';
import {policy} from './policy.mjs';
import {lab} from '../DeviceOS/load.mjs';

export function fixture({models=['air','folio','pocket','plus'],exe,seed=42,cfg=policy(),owners}={}){
  const bridge=exe?new Phase1(exe,{scene:lab(models.length),seed}):null;
  const f=new Fleet(bridge,models);
  if(owners)for(const [i,d] of [...f.devices.values()].entries())d.owner=owners[i];
  const s=new School(f,cfg);
  let seq=0;
  const cmd=(type,actor_id='player',payload={},device_id='d3')=>({
    type,actor_id,command_id:'test/'+ ++seq,at_us:f.now,payload:{device_id,...payload}
  });
  const ok=r=>{assert.equal(r.accepted,true,r.reason_code);return r};
  const act=(...args)=>ok(s.submit(cmd(...args)));
  const device=(id,type,p={})=>ok(f.submit(cmd(type,'tester',p,id)));
  const advance=async delta=>{
    if(bridge)return f.advance(f.now+delta);
    if(f.paused)return;
    const until=f.now+delta;
    while(f.now<until){
      f.now=Math.min(until,s.deadline());
      for(const d of f.devices.values())d.tick(f.now);
      f.collect();
    }
  };
  return {s,f,bridge,cmd,act,device,advance};
}
