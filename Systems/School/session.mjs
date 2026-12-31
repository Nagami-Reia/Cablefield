// Full-fidelity checkpoint for hosts without C++ queue serialization.
// Persist only deterministic inputs. Never inject replayed transfer events.
import {Fleet,Phase1} from '../Device/fleet.mjs';
import {requireThat as check} from '../Device/catalog.mjs';
import {School} from './phone.mjs';
import {policy} from './policy.mjs';
import {isDeepStrictEqual} from 'node:util';

export class PhoneSession {
  constructor(exe,{models=['air','folio','pocket'],seed=42,cfg=policy(),scene,owners}={}){
    this.options=JSON.parse(JSON.stringify({models,seed,cfg,scene,owners}));
    this.log=[];
    this.bridge=new Phase1(exe,{seed,scene});
    this.fleet=new Fleet(this.bridge,models);
    if(owners)for(const [i,d] of [...this.fleet.devices.values()].entries())d.owner=owners[i];
    this.school=new School(this.fleet,cfg);
  }
  submit(layer,command){
    check(['school','fleet'].includes(layer),'layer');
    const result=this[layer].submit(command);
    if(result.accepted)this.log.push({layer,command:structuredClone(command)});
    return result;
  }
  async advance(until,external=[]){
    check(!this.fleet.paused,'paused');
    const events=await this.fleet.advance(until,external);
    this.log.push({until,external:structuredClone(external)});
    return events;
  }
  snapshot(){
    return JSON.parse(JSON.stringify({schema_version:1,options:this.options,inputs:this.log,
      school:this.school.snapshot(),devices:this.fleet.snapshot()}));
  }
  static async load(exe,save){
    check(save.schema_version===1&&Array.isArray(save.inputs),'snapshot');
    const session=new PhoneSession(exe,save.options);
    try{
      for(const e of save.inputs){
        if(e.layer)check(session.submit(e.layer,e.command).accepted,'replay_command');
        else await session.advance(e.until,e.external);
        session.fleet.drain();session.school.drain();
      }
      check(isDeepStrictEqual(save,session.snapshot()),'replay_mismatch');
      return session;
    }catch(err){session.close();throw err}
  }
  close(){this.bridge.close()}
}
