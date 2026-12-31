import {requireThat as check} from '../Device/catalog.mjs';
import {releaseDay} from './calendar.mjs';

export function move(s,x,location,reason){
  const d=s.fleet.devices.get(x.device_id);
  const lock=['TeacherCustody','SchoolBox'].includes(location);
  const previous=x.location;
  x.location=location;
  x.custodian=location==='TeacherCustody'?s.cfg.roles.teacher:
    location==='SchoolBox'?'box':x.owner_id;
  x.active_use_permissions=[];
  x.request=null;
  if(lock){
    if(d.power!=='off')d.transition('off',reason);
    d.action('ApplyDeviceCondition',{condition:'seized',source:'school'});
  }else if(d.custodyLocks.has('school')){
    d.action('RestoreDeviceCondition',{condition:'seized',source:'school'});
  }
  s.hotspots.sync(x);
  const record={day:s.state.day,at_us:s.fleet.now,previous,location,reason,
    custodian:x.custodian,cause_id:s.cause};
  x.custody_records.push(record);
  s.event('CustodyChanged',d.id,record);
}

export function returnPhone(s,x){
  const {day,ended}=s.state;
  check(['TeacherCustody','SchoolBox'].includes(x.location),'custody');
  check(ended && !x.penalties.some(p=>p.active),'not_due');
  move(s,x,'StudentHeld','ReturnPhone');
}

export function confirm(s,x,id){
  const st=s.state,report=st.reports.find(r=>r.id===id);
  check(report&&report.device_id===x.device_id,'evidence');
  if(report.confirmed)return;
  report.confirmed=true;
  const counts=st.counts[x.student_id]??={unsubmitted:0,use:0};
  const n=++counts[report.category];
  if(report.category==='unsubmitted'){
    if(st.defaults.combine_use&&report.use)counts.use++;
    const steps=s.cfg.execution.unsubmitted;
    const kind=steps[Math.min(n-1,steps.length-1)];
    if(st.defaults.revoke_after && n>=st.defaults.revoke_after)st.carry[x.student_id]=false;
    for(const item of Object.values(st.phones)){
      if(item.student_id!==x.student_id || (item!==x&&st.defaults.scope!=='all_phones'))continue;
      const penalty={event_id:id,penalty_start:st.day,release_condition:kind,
        release_at:releaseDay(st.defaults,st.day,kind),active:true};
      item.penalties.push(penalty);
      move(s,item,'TeacherCustody',id);
      s.event('PenaltyApplied',item.device_id,penalty);
    }
  }
  s.event('ViolationConfirmed',x.device_id,{id,category:report.category,count:n});
}

export function releaseDue(s,term=false){
  for(const x of Object.values(s.state.phones)){
    if(x.location==='AuthorizedTemporaryUse')move(s,x,'SchoolBox','window_end');
    for(const p of x.penalties){
      if(p.active&&(p.release_at<=s.state.day||(term&&p.release_condition==='term'))){
        p.active=false;
        s.event('PenaltyExpired',x.device_id,p);
      }
    }
    if(['TeacherCustody','SchoolBox'].includes(x.location)&&!x.penalties.some(p=>p.active)
        &&s.state.defaults.return_on==='SchoolDayEnded')returnPhone(s,x);
  }
}
