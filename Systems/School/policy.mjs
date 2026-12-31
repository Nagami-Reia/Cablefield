import {readFileSync} from 'node:fs';
import {requireThat as check} from '../Device/catalog.mjs';

export function policy(){
  return JSON.parse(readFileSync(new URL('../../Data/School/phone-policy.json',import.meta.url)));
}
export const text = x => typeof x === 'string' && x.trim().length > 0;
export function validate(c){
  const d = c.defaults;
  const roles=['school','teacher','office','organizer','maintenance','clock'].map(k=>c.roles[k]);
  check(roles.every(text)&&new Set(roles).size===roles.length,'roles');
  check(c.schema_version===1 && ['last_school_day','seven_days'].includes(d.week) &&
    ['confirmed_device','all_phones'].includes(d.scope) && ['SchoolDayEnded','manual'].includes(d.return_on) &&
    Number.isSafeInteger(d.term_start) && d.term_start>=0 && Number.isSafeInteger(d.term_end) &&
    d.term_end>=d.term_start && Number.isInteger(d.revoke_after) && d.revoke_after>=0 &&
    typeof d.reset_on_term==='boolean' && typeof d.combine_use==='boolean' && d.fallback==='campus','policy');
  for(const field of ['school_days','holidays','extra_days'])
    check(Array.isArray(d[field]) && d[field].every(x=>Number.isSafeInteger(x)&&x>=0),'days');
  check(Array.isArray(c.execution.unsubmitted)&&c.execution.unsubmitted.length && c.execution.unsubmitted.every(x=>['week','term'].includes(x)),'penalty');
  for(const model of Object.values(c.models)){
    const r=c.fictional_radio[model.generation];
    check(typeof model.cellular==='boolean' && typeof model.hotspot==='boolean' &&
      Number.isInteger(model.limit) && model.limit>=0 && r && r.loss>=0 && r.loss<=1 &&
      ['mbps','reverse_mbps','prop_us','queue','idle_w','ap_w','transfer_w','tail_us'].every(k=>Number.isFinite(r[k])&&r[k]>0)&&['tail_us','queue','prop_us'].every(k=>Number.isSafeInteger(r[k])),'model');
  }
}
export function carry(c, p, day){
  check(['parent_consent','signed','application','pledge','submitted_to_teacher'].every(k=>p[k]===true) &&
    Number.isInteger(p.submitted_day) && p.submitted_day>=c.term_start &&
    p.submitted_day<=Math.min(day,c.term_start+6),'application');
}
export function allowed(phone,purpose,now){
  const permit=phone.active_use_permissions[0];
  return phone.location==='AuthorizedTemporaryUse' && permit?.purpose===purpose &&
    permit.device_id===phone.device_id && now>=permit.start && now<permit.end;
}
