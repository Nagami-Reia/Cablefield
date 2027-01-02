import assert from 'node:assert/strict';
import {Host} from '../Systems/DeviceOS/host.mjs';
import {binding,classroomModels} from '../Systems/Device/bindings.mjs';

assert.throws(()=>classroomModels('pocket'));
assert.throws(()=>classroomModels('studio')); // same pixels as mbp14, different chassis
const host=new Host(process.argv[2]||'external/phase2/device-bridge.exe',42,undefined,classroomModels());
try {
  const ids=['d1','d2','d3'];
  for(const id of ids) assert(host.act(id,'PowerOn').accepted);
  for(let i=0;i<13;i++) await host.step();
  for(const id of ids) assert(host.act(id,'open','notes').accepted);
  const phone=host.f.devices.get('d3');
  const view=()=>host.screenView('d3');
  const uid=id=>host.screenView(id).windows.notes.viewport_id;
  assert.equal(binding(phone,view()).mount,'drawer_phone_3d');
  assert.throws(()=>binding(phone,host.screenView('d2')));
  assert.throws(()=>binding(phone,{...screenView(),model_id:'pocket'}));
  assert.throws(()=>binding(phone,{...screenView(),pixels:[1179,2556]}));
  const wrongCore=view();
  wrongCore.cores.notes=host.screenView('d2').cores.notes;
  assert.throws(()=>binding(phone,wrongCore));
  const corrupted=view();
  corrupted.windows.notes.viewport_id=uid('d2');
  corrupted.cores.notes.text='foreign';
  assert.throws(()=>binding(phone,corrupted));
  assert.notEqual(view().cores.notes.text,'foreign');
  assert(!host.act('d1','Sleep',null,{device_id:'d3'}).accepted);
  assert(!host.act('d3','input','notes',{instance:uid('d2'),key:'X'}).accepted);
  const initial=host.screenView('d2').cores.notes.text;
  const old=uid('d3');
  assert(host.act('d3','input','notes',{instance:old,key:'Q'}).accepted);
  assert(host.act('d3','close','notes').accepted);
  assert(host.act('d3','open','notes').accepted);
  assert.notEqual(uid('d3'),old);
  assert(!host.act('d3','input','notes',{instance:old,key:'X'}).accepted);
  assert.equal(view().cores.notes.text,initial+'Q');
  assert.equal(host.screenView('d2').cores.notes.text,initial);
  console.log('PASS model, mount, snapshot, input and session ownership');
} finally {host.close()}
