import {readFileSync} from 'node:fs';
import {models, profiles, requireThat as check} from './catalog.mjs';

export const slots = JSON.parse(readFileSync(new URL('../DeviceOS/Desk/bindings.json',import.meta.url)));
const apps = new Map(profiles.map(p=>[p.app_id,p]));
check(apps.size===profiles.length,'duplicate app');
export function classroomModels(laptop='air') {
  return ['d1','d2','d3'].map(id=>{
    const slot=slots[id];
    const model=id==='d1'?laptop:Object.keys(slot.models)[0];
    check(Object.hasOwn(slot.models,model),'unsupported classroom model');
    return model;
  });
}
for (const slot of Object.values(slots)) {
  for (const [id,[w,h]] of Object.entries(slot.models)) {
    const model=models.get(id);
    check(model?.manufacturer==='Apple' && model.device_type===slot.kind &&
      model.specs.width_px===w && model.specs.height_px===h,'asset mismatch '+id);
  }
}
export function binding(d,s) {
  const slot=slots[d.id];
  const pixels=slot?.models[d.model.model_id];
  check(pixels && s.instance_id===d.id && s.model_id===d.model.model_id &&
    d.model.device_type===slot.kind && (!s.kind || s.kind===slot.kind) &&
    pixels[0]===d.p.width_px && pixels[1]===d.p.height_px &&
    (!s.pixels || pixels.every((v,i)=>s.pixels[i]===v)), 'device mismatch');
  const seen=new Set();
  for (const a of s.applications) {
    check(apps.get(a.app_id)?.supported_device_types.includes(slot.kind) &&
      a.instance_id===d.running.get(a.app_id)?.instance_id &&
      a.instance_id.startsWith(d.id+'/') && !seen.has(a.app_id) &&
      (!s.windows || (s.windows[a.app_id]?.viewport_id===a.instance_id &&
        s.cores?.[a.app_id]?.viewport_id===a.instance_id)),'app mismatch');
    seen.add(a.app_id);
  }
  check(seen.size===d.running.size && (!s.active_app || seen.has(s.active_app)), 'incomplete apps');
  return {role:slot.role,kind:slot.kind,os:slot.os,mount:slot.mount,pixels:[...pixels]};
}
