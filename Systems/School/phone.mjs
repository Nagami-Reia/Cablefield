import {requireThat as check} from '../Device/catalog.mjs';
import {calendar} from './calendar.mjs';
import {policy,validate,carry,allowed,text} from './policy.mjs';
import {move,returnPhone,releaseDue,confirm} from './custody.mjs';
import {Hotspots,mobileConfig,bill} from './hotspot.mjs';

const boundaries=['SchoolDayStarted','SchoolDayEnded','ClassStarted','ClassEnded','TermChanged'];
const copy=structuredClone;
export class School {
  constructor(fleet,cfg=policy()){
    validate(cfg);
    check(!fleet.school && !fleet.now,'init');
    this.fleet=fleet;
    this.cfg=copy(cfg);
    this.state={schema_version:1,day:-1,ended:true,course:null,defaults:copy(cfg.defaults),
      phones:{},counts:{},carry:{},reports:[],storage_fault:false,last_applied_event_ids:[],sequence:0};
    this.hotspots=new Hotspots(this);
    this.events=[];
    this.seen=new Set();
    const mobile=mobileConfig(fleet,cfg);
    if(fleet.adapter?.init)fleet.adapter.init.mobile=mobile;
    for(const d of fleet.devices.values()){
      if(d.model.device_type!=='Smartphone')continue;
      check(Object.hasOwn(cfg.models,d.model.model_id)&&text(d.owner)&&!(d.owner in Object.prototype)&&!Object.values(cfg.roles).includes(d.owner),'phone_model');
      this.state.phones[d.id]={student_id:d.owner,device_id:d.id,owner_id:d.owner,location:'AtHome',
        custodian:d.owner,ap:mobile.find(m=>m.device_id===d.id)?.ap,signal:true,
        active_use_permissions:[],request:null,custody_records:[],penalties:[],
        cellular_enabled:false,hotspot_enabled:false,clients:[],
        plan_id:cfg.defaults.plan_id,usage_period:cfg.defaults.period,usage_events:{},
        tx_bytes:0,rx_bytes:0,own:{tx_bytes:0,rx_bytes:0},shared:{tx_bytes:0,rx_bytes:0}};
    }
    fleet.school=this;
  }
  held(x){return ['StudentHeld','AuthorizedTemporaryUse'].includes(x.location)}
  status(id,purpose=''){
    const x=this.state.phones[id],d=this.fleet.devices.get(id);
    return {model_id:d.model.model_id,total_bytes:x.tx_bytes+x.rx_bytes,
      carry_permission:this.state.carry[x.student_id]===true,
      permitted:allowed(x,purpose,this.fleet.now),unsubmitted:!this.state.ended&&x.location==='StudentHeld',
      effective_constraints:[...d.custodyLocks,...(d.damage?['damage']:[])],
      school_offense_counts:this.state.counts[x.student_id]??{unsubmitted:0,use:0},
      rule_scope:this.state.defaults.scope,power:d.power,network_path:d.route??'campus'};
  }
  metrics(id,window_us=1000000){
    check(Number.isSafeInteger(window_us)&&window_us>0,'window');
    const x=this.state.phones[id],end=this.fleet.now;
    const totals={rx:0,tx:0};
    for(const t of Object.values(x.usage_events)){
      if(t.at_us>end-window_us&&t.at_us<=end)totals[t.direction]+=t.bytes;
    }
    const endpoints=[id,...x.clients].filter(k=>this.fleet.devices.get(k).route===id);
    return {at_us:end,window_us,rx_bps:totals.rx*8e6/window_us,tx_bps:totals.tx*8e6/window_us,
      endpoints:endpoints.map(k=>{
        const d=this.fleet.devices.get(k),summary=d.snapshot().network_summary;
        const samples=(x.probes?.[k]??[]).filter(q=>q.at_us>end-window_us);
        let delta=0;
        for(let i=1;i<samples.length;i++)delta+=Math.abs(samples[i].rtt_us-samples[i-1].rtt_us);
        return {device_id:k,connected:d.connected,rtt_us:summary.rtt_us??null,loss:summary.loss??null,
          jitter_us:samples.length>1?delta/(samples.length-1):null};
      })};
  }
  event(type,entity_id,payload,cause_id=this.cause??'tick',at_us=this.fleet.now){
    this.events.push({schema_version:1,event_id:++this.state.sequence,sequence:this.state.sequence,
      at_us,entity_id,type,payload:copy(payload),cause_id});
  }
  drain(){return this.events.splice(0)}
  deadline(){
    let next=Infinity;
    for(const x of Object.values(this.state.phones))
      next=Math.min(next,x.active_use_permissions[0]?.end??Infinity);
    return next;
  }
  sync(cause){
    this.cause=cause;
    for(const x of Object.values(this.state.phones)){
      if(x.active_use_permissions[0]?.end<=this.fleet.now)move(this,x,'SchoolBox','window_end');
      this.hotspots.sync(x);
    }
    this.cause=null;
  }
  receive(e){
    if(e.type==='NetworkSample'&&Number.isFinite(e.payload.rtt_us)){
      const phone=this.state.phones[this.fleet.devices.get(e.entity_id)?.route];
      if(phone&&phone.ap===e.payload.ap){
        const probes=phone.probes??={};
        const q=probes[e.entity_id]??=[];
        q.push({at_us:e.at_us,rtt_us:e.payload.rtt_us});
        if(q.length>64)q.shift();
      }
    }
    if(e.type!=='CellularTransfer')return;
    const x=this.state.phones[e.entity_id],d=this.fleet.devices.get(e.entity_id);
    check(x&&d,'meter');
    if(!bill(x,{...e.payload,at_us:e.at_us}))return;
    const r=this.cfg.fictional_radio[this.cfg.models[d.model.model_id].generation];
    if(x.cellular_enabled){
      d.mobileUntil=e.at_us+r.tail_us;
      d.mobileBurst=r.transfer_w;
      d.refresh();
    }
    this.event('DataUsageRecorded',d.id,e.payload,e.cause_id,e.at_us);
  }
  submit(cmd){
    try{
      const {command_id:id,type,actor_id:actor,at_us,payload:p}=cmd;
      check(text(id)&&text(actor)&&text(type)&&p&&typeof p==='object'&&!Array.isArray(p),'command');
      check(!this.fleet.paused,'paused');
      check(at_us===this.fleet.now,'time');
      check(!this.seen.has(id),'duplicate');
      this.cause=id;
      this.execute(type,actor,p);
      this.seen.add(id);
      this.state.last_applied_event_ids.push(id);
      this.event(type,p.device_id??'school',{...p,actor_id:actor});
      this.fleet.collect(id);
      return {accepted:true,reason_code:'OK'};
    }catch(e){return {accepted:false,reason_code:e.message}}
    finally{this.cause=null}
  }
  execute(type,actor,p){
    const st=this.state,r=this.cfg.roles;
    const auth=(...roles)=>check(roles.includes(actor),'authority');
    if(boundaries.includes(type)){
      auth(r.clock);
      calendar(st,type,p);
      if(type==='SchoolDayEnded'||type==='TermChanged')releaseDue(this,type==='TermChanged');
      if(type==='SchoolDayStarted')for(const phone of Object.values(st.phones)){
        for(const penalty of phone.penalties){
          if(penalty.active&&penalty.release_at<st.day){
            penalty.active=false;
            this.event('PenaltyExpired',phone.device_id,penalty);
          }
        }
        if(st.defaults.return_on==='SchoolDayEnded'&&phone.location==='TeacherCustody'&&!phone.penalties.some(p=>p.active))
          move(this,phone,'StudentHeld','missed_release');
      }
      return;
    }
    if(type==='ReportStorageFault'||type==='RepairStorage'){
      if(type==='RepairStorage')auth(r.maintenance);
      else auth(r.teacher,r.school,...Object.values(st.phones).map(x=>x.owner_id));
      st.storage_fault=type==='ReportStorageFault';
      return;
    }
    check(Object.hasOwn(st.phones,p.device_id),'phone');
    const x=st.phones[p.device_id],id=x.student_id,d=this.fleet.devices.get(x.device_id);
    switch(type){
      case 'GrantCarryPermission':
        auth(r.school);carry(st.defaults,p,st.day);st.carry[id]=true;break;
      case 'RevokeCarryPermission':
        auth(r.school);st.carry[id]=false;break;
      case 'BringPhone':
        auth(id);check(x.location==='AtHome','location');
        move(this,x,'StudentHeld',type);break;
      case 'TakeHome':
        auth(id);check(st.ended&&x.location==='StudentHeld','location');
        move(this,x,'AtHome',type);break;
      case 'SubmitPhone':
        auth(id,r.teacher);
        check(!st.ended&&!st.storage_fault&&x.location==='StudentHeld','storage');
        move(this,x,'SchoolBox',type);break;
      case 'ReturnPhone':
        auth(r.teacher,r.school);returnPhone(this,x);break;
      case 'RequestTemporaryUse': {
        auth(p.activity?r.organizer:id);
        check(x.location==='SchoolBox'&&!st.storage_fault&&!st.ended,'storage');
        check(text(p.purpose)&&Number.isSafeInteger(p.start)&&Number.isSafeInteger(p.end)&&
          p.start>=this.fleet.now&&p.end>p.start,'window');
        x.request={device_id:x.device_id,purpose:p.purpose,start:p.start,end:p.end,
          activity:!!p.activity,requester:actor,return_to:'SchoolBox'};
        break;
      }
      case 'GrantTemporaryUse': {
        const q=x.request;
        check(q&&x.location==='SchoolBox'&&!st.storage_fault,'request');
        auth(q.activity?r.office:r.teacher);
        check(q.purpose===p.purpose&&q.start<=this.fleet.now&&this.fleet.now<q.end,'window_or_purpose');
        move(this,x,'AuthorizedTemporaryUse',type);
        x.active_use_permissions=[{...q,approver:actor}];break;
      }
      case 'EndTemporaryUse':
        auth(id,r.teacher,r.office);check(x.location==='AuthorizedTemporaryUse','permit');
        move(this,x,'SchoolBox',type);break;
      case 'ReportViolation':
        auth(r.school,r.teacher);
        check(!st.ended&&text(p.event_id)&&text(p.evidence)&&['use','unsubmitted'].includes(p.category),'evidence');
        check(!st.reports.some(v=>v.id===p.event_id),'duplicate');
        if(p.category==='unsubmitted')check(x.location==='StudentHeld','submitted');
        st.reports.push({id:p.event_id,device_id:x.device_id,category:p.category,reporter:actor,
          use:p.use===true,evidence:p.evidence,day:st.day,confirmed:false});break;
      case 'ConfirmViolation':
        auth(r.teacher,r.school);confirm(this,x,p.event_id);break;
      case 'SettleUsage':
        auth(r.clock);
        this.event('UsageSettlement',x.device_id,{period:x.usage_period,plan_id:x.plan_id,
          tx_bytes:x.tx_bytes,rx_bytes:x.rx_bytes,total:x.tx_bytes+x.rx_bytes});break;
      default:
        auth(type==='SetSignalAvailable'?r.clock:id);
        if(p.client_id)check(this.fleet.devices.get(p.client_id)?.owner===id,'owner');
        this.hotspots.command(x,d,type,p);
    }
  }
  snapshot(){
    return copy({schema_version:1,at_us:this.fleet.now,policy:this.cfg,state:this.state,
      devices:Object.values(this.state.phones).map(x=>({...x,...this.status(x.device_id)}))});
  }
  // The host restores its Fleet at the same boundary before attaching this state.
  restore(saved){
    check(saved.schema_version===1&&saved.state?.schema_version===1&&saved.at_us===this.fleet.now,'snapshot');
    validate(saved.policy);
    for(const [id,x] of Object.entries(saved.state.phones)){
      check(this.state.phones[id]?.owner_id===x.owner_id&&x.device_id===id&&
        x.clients.every(k=>this.fleet.devices.has(k)),'identity');
    }
    check(Object.keys(saved.state.phones).length===Object.keys(this.state.phones).length,'identity');
    this.state=copy(saved.state);
    this.cfg=copy(saved.policy);
    this.seen=new Set(this.state.last_applied_event_ids);
    this.events=[];
    for(const x of Object.values(this.state.phones)){
      const d=this.fleet.devices.get(x.device_id);
      if(['TeacherCustody','SchoolBox'].includes(x.location)){
        if(d.power!=='off')d.transition('off','restore');
        if(!d.custodyLocks.has('school'))d.action('ApplyDeviceCondition',{condition:'seized',source:'school'});
      }
    }
  }
}
