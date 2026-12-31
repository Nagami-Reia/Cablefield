import {createServer} from 'node:net';
import {writeFileSync} from 'node:fs';
import {Host} from './host.mjs';

const [, , exe, portFile] = process.argv;
const host = new Host(exe);
const ids = [...host.f.devices.keys()];
for (const id of ids) host.act(id, 'PowerOn');
for (let i=0; i<13; ++i) await host.step();
let hidden=false;
async function sync({steps,actions,hide,supply}) {
  if (hide!==hidden) {
    for (const id of ids) host.act(id,hide?'HideDevice':'RevealDevice');
    hidden=hide;
  }
  for(const id of ids) {
    if (host.view(id).attached!==supply) await host.external(id,'plug');
  }
  for(const [id,op,app,arg] of actions){
    if (!ids.includes(id)) continue;
    const r=host.act(id,op,app,arg);
    if(process.argv.includes('--capture') && r.accepted && id==='d1' && app==='blockfall')
      console.log(op,arg?.key||'',host.view(id).cores.blockfall?.board.steps);
    if(!r.accepted) console.warn(id,op,r.reason_code);
  }
  for(let i=0;i<Math.min(steps,5);++i) await host.step();
  host.drain();
  return ids.map(id=>{
    const d=host.f.devices.get(id), s=host.view(id);
    const net=s.network_summary||{};
    return {...s,network_summary:{
        ...net,rtt_ms:net.rtt_ms??(net.rtt_us==null?null:net.rtt_us/1000),
        loss_rate:net.loss_rate??net.loss
      },capacity_wh:d.model.specs.capacity_wh,model_name:d.model.model_name,
      powered:['awake','booting'].includes(s.power_state),throttled:s.thermal_state==='throttled'};
  });
}
const timeout=setTimeout(()=>{server.close();host.close()},60000);
const server=createServer(socket=>{
  clearTimeout(timeout);
  server.close();
  socket.setNoDelay(true);
  socket.on('close',()=>host.close());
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
