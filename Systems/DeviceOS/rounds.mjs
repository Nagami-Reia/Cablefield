import {classroomModels} from '../Device/bindings.mjs';
import {createServer} from 'node:net';
import {writeFileSync} from 'node:fs';
import {Host} from './host.mjs';

import {classroomSnapshot, configureLaptop, ClassroomWifi} from '../Device/classroom.mjs';

const [, , exe, portFile] = process.argv;
const laptop = process.argv.includes('--mbp14') ? 'mbp14' : 'air';
let host, epoch, hidden, wifi;
async function boot(round, upgrades, model) {
  host?.close();
  host = new Host(exe,42,undefined,classroomModels(model));
  wifi = new ClassroomWifi();
  configureLaptop(host.f, upgrades);
  epoch = round;
  hidden = false;
  for (const id of host.f.devices.keys()) host.act(id, 'PowerOn');
  for (let i=0; i<13; ++i) await host.step();
}
async function sync({steps,actions,hide,supply,round=0,model=laptop,upgrades,profile,focus}) {
  if (epoch !== round) await boot(round, upgrades, model);
  if(host.f.devices.get('d1').model.model_id!==model) throw Error('cannot swap during class');
  await wifi.update(host.f, profile, async cmds => {
    await host.step(0, cmds);
    return host.events;
  });
  const ids = [...host.f.devices.keys()];
  if (ids.includes(focus) && host.f.focus !== focus) host.act(focus, 'SelectDevice');
  if (hide!==hidden) {
    for (const id of ids) host.act(id,hide?'HideDevice':'RevealDevice');
    hidden=hide;
  }
  for(const id of ids) {
    if ((host.cables[host.connections[id].cable]?.endpoints?.[1] != null) !== supply) await host.external(id,'plug');
  }
  for(const [id,op,app,arg] of actions){
    if (!ids.includes(id)) continue;
    const r=host.act(id,op,app,arg);
    if(process.argv.includes('--capture') && r.accepted && id==='d1' && app==='blockfall')
      console.log(op,arg?.key||'',host.screenView(id).cores.blockfall?.board.steps);
    if(!r.accepted) console.warn(id,op,r.reason_code);
  }
  for(let i=0;i<Math.min(steps,5);++i) await host.step();
  host.drain();
  return ids.map(id => classroomSnapshot(host.f.devices.get(id), host.screenView(id)));
}
const timeout=setTimeout(()=>{server.close();host?.close()},60000);
const server=createServer(socket=>{
  clearTimeout(timeout);
  server.close();
  socket.setNoDelay(true);
  socket.on('close',()=>host?.close());
  socket.on('error',console.error);
  let buf='', busy=false;
  socket.on('data',async chunk=>{
    buf+=chunk;
    if(buf.length>65536 || busy) return socket.destroy();
    if(!buf.endsWith('\n')) return;
    busy=true;
    try{
      const data=await sync(JSON.parse(buf));
      socket.write(JSON.stringify(data)+'\n');
      buf='';
    }catch(error){console.error(error);socket.destroy()}
    finally{busy=false}
  });
});
server.listen(0,'127.0.0.1',()=>writeFileSync(portFile,String(server.address().port)));
