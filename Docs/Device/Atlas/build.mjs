import { readFileSync, writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const path = name => new URL(name, import.meta.url);
const read = name => readFileSync(path(name), 'utf8').replace(/\r\n/g, '\n');
const db = JSON.parse(read('catalog.json'));
const models = JSON.parse(read('../../../Data/Devices/models.json'));
const defaults = JSON.parse(read('../../../Data/Devices/defaults.json'));
const devices = new Map(db.devices.map(d => [d.id,d]));
const ids = new Set();
for (const d of [...db.devices, ...db.interfaces]) {
  assert(d.name && d.id && !ids.has(d.id), d.id);
  ids.add(d.id);
  assert(d.sources.length);
  for (const address of [...d.sources,d.sample?.url,d.battery_reference].filter(Boolean))
    assert.equal(new URL(address).protocol,'https:');
  if (d.sample) {
    for (const values of [d.sample.idle_min_avg_max_w,d.sample.load_avg_max_w])
      assert(values.every((v,i)=>v>=0 && (!i || v>=values[i-1])),d.id);
  }
}
for (const ui of db.interfaces) {
  const s = devices.get(ui.device)?.specs;
  assert(s?.width_px>0 && s.height_px>0,ui.id);
}
for (const m of models) {
  const d = devices.get(m.model_id);
  assert(d,m.model_id);
  const p = {...defaults,...m.specs,...m.tuning};
  d.game = {model_name:m.model_name,wh:p.capacity_wh,idle_w:p.idle_w,max_charge_w:p.max_charge_w};
}
const template = read('view.html');
assert.equal(template.split('__CATALOG__').length,2);
const html = template.replace('__CATALOG__',()=>JSON.stringify(db).replaceAll('<','\\u003c'));
if(process.argv.includes('--check')) assert(read('index.html')===html,'Rebuild Atlas');
else writeFileSync(path('index.html'),html);
console.log(devices.size,'devices',db.interfaces.length,'interfaces',models.length,'game models');
