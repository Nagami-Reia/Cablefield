import {requireThat as check} from '../Device/catalog.mjs';
import {text} from './policy.mjs';

// Supply to Phase1 before its first exchange. Virtual AP IDs never enter the
// default campus association pool. Each phone owns one shared duplex uplink.
export function mobileConfig(fleet,cfg){
  const list=[];
  for(const d of fleet.devices.values()){
    const model=cfg.models[d.model.model_id];
    if(!model?.cellular) continue;
    const ap=20+list.length;
    check(ap<100,'ap_pool');
    const link=cfg.fictional_radio[model.generation];
    list.push({device_id:d.id,ap,channel:ap+100,link});
  }
  return list;
}

export function bill(phone,p){
  check(text(p.transfer_id) && ['tx','rx'].includes(p.direction) &&
    typeof p.shared==='boolean' && Number.isSafeInteger(p.bytes) && p.bytes>0,'transfer');
  if(Object.hasOwn(phone.usage_events,p.transfer_id)) return false;
  const k=p.direction+'_bytes';
  check(Number.isSafeInteger(phone[k]+p.bytes),'overflow');
  phone[k]+=p.bytes;
  phone[p.shared?'shared':'own'][k]+=p.bytes;
  Object.defineProperty(phone.usage_events,p.transfer_id,{value:{...p},enumerable:true});
  return true;
}

export class Hotspots {
  constructor(school){this.school=school}
  path(phone,d,mobile){
    const path=mobile?phone.device_id:'campus';
    if((d.route??'campus')===path)return;
    d.route=path;
    d.connected=false;
    d.summary={};
    const cause=d.send('SelectNetworkPath',{ap:mobile?phone.ap:0});
    this.school.event('NetworkPathChanged',d.id,{path,bridge_command:cause});
  }
  detach(phone,id,reason){
    const d=this.school.fleet.devices.get(id);
    if(d.route===phone.device_id)this.path(phone,d,false);
    phone.clients=phone.clients.filter(c=>c!==id);
    this.school.event('HotspotDisconnected',id,{phone:phone.device_id,reason});
  }
  sync(phone){
    const s=this.school,d=s.fleet.devices.get(phone.device_id);
    const radio=s.cfg.fictional_radio[s.cfg.models[d.model.model_id].generation];
    if(!d.active || !d.radio || !phone.signal || !s.held(phone)){
      phone.cellular_enabled=false;
    }
    if(!phone.cellular_enabled){
      phone.hotspot_enabled=false;
      if(d.route===d.id)this.path(phone,d,false);
    }
    for(const id of [...phone.clients]){
      const peer=s.fleet.devices.get(id);
      if(!phone.hotspot_enabled || !peer.active || !peer.radio)
        this.detach(phone,id,'unavailable');
    }
    const watts=(phone.cellular_enabled?radio.idle_w:0)+(phone.hotspot_enabled?radio.ap_w:0);
    if(d.mobileWatts!==watts){
      d.mobileWatts=watts;
      if(!phone.cellular_enabled)d.mobileUntil=0;
      d.refresh();
      s.event('HotspotStateChanged',d.id,{enabled:phone.hotspot_enabled,cellular:phone.cellular_enabled});
    }
  }
  command(phone,d,type,p){
    const s=this.school,m=s.cfg.models[d.model.model_id];
    const id=p.client_id, client=s.fleet.devices.get(id);
    if(type==='SetSignalAvailable'){
      check(typeof p.enabled==='boolean','boolean');
      phone.signal=p.enabled;
    }else if(type==='SetCellularEnabled'||type==='SetHotspotEnabled'){
      check(typeof p.enabled==='boolean','boolean');
      if(p.enabled)check(m.cellular&&d.active&&d.radio&&phone.signal&&s.held(phone),'unavailable');
      if(type==='SetCellularEnabled')phone.cellular_enabled=p.enabled;
      else{
        check(!p.enabled||(m.hotspot&&phone.cellular_enabled),'cellular');
        phone.hotspot_enabled=p.enabled;
      }
    }else if(type==='AssociateHotspot'){
      check(phone.hotspot_enabled&&client?.active&&client.radio&&
        ['Laptop','Tablet'].includes(client.model.device_type),'client');
      check(!Object.values(s.state.phones).some(x=>x.clients.includes(id)),'associated');
      check(phone.clients.length<m.limit,'capacity');
      phone.clients.push(id);
      s.event('HotspotAssociated',id,{phone:d.id});
    }else if(type==='DisassociateHotspot'){
      check(phone.clients.includes(id),'association');
      this.detach(phone,id,'manual');
    }else if(type==='SelectNetworkPath'){
      check(['campus','mobile'].includes(p.path),'path');
      check(client?.active&&client.radio&&(id===d.id||phone.clients.includes(id)),'association');
      check(p.path==='campus'||phone.cellular_enabled,'cellular');
      this.path(phone,client,p.path==='mobile');
    }else throw Error('type');
    this.sync(phone);
  }
}
