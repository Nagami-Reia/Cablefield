import {classroomModels} from '../Systems/Device/bindings.mjs';
import {Host} from '../Systems/DeviceOS/host.mjs';
import {classroomSnapshot} from '../Systems/Device/classroom.mjs';
import {writeFileSync} from 'node:fs';
import {join} from 'node:path';
import assert from 'node:assert/strict';

for(const model of ['air','mbp14']){
  const host=new Host('external/phase2/device-bridge.exe',42,undefined,classroomModels(model));
  try{
    host.act('d1','PowerOn');
    for(let i=0;i<13;i++) await host.step();
    const snapshot=()=>structuredClone(classroomSnapshot(host.f.devices.get('d1'),host.screenView('d1')));
    const home=snapshot();
    assert.equal(home.desktop.chip, model==='air'?'Apple M2':'Apple M4');
    assert.equal(home.capacity_wh,model==='air'?52.6:72.4);
    assert.equal(home.pixels[0],model==='air'?2560:3024);
    for (const id of ['d2','d3']) assert(!classroomSnapshot(host.f.devices.get(id),host.screenView(id)).desktop);
    assert(host.act('d1','open','blockfall').accepted);
    await host.step();
    const game=snapshot();
    assert(host.act('d1','open','notes').accepted);
    assert(host.act('d1','split','notes','blockfall').accepted);
    await host.step();
    if(process.argv[2]) writeFileSync(join(process.argv[2],model+'.json'),JSON.stringify([home,game,snapshot()]));
    console.log('PASS',model,home.size,home.performance,home.capacity_wh);
  } finally {host.close()}
}
