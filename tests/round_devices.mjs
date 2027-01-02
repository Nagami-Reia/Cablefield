import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {createConnection} from 'node:net';
import {once} from 'node:events';
import {mkdtemp,readFile,rm} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {createInterface} from 'node:readline';
import {setTimeout as delay} from 'node:timers/promises';

const temp=await mkdtemp(join(tmpdir(),'cf-rounds-'));
const portFile=join(temp,'port');
const child=spawn(process.execPath,['Systems/DeviceOS/rounds.mjs',process.argv[2]||'external/phase2/device-bridge.exe',portFile],{stdio:'inherit'});
let socket;
try {
  let port;
  for(let n=0;n<100 && !port;n++){
    port=Number(await readFile(portFile,'utf8').catch(()=>0));
    if(!port)await delay(100);
  }
  assert(port,'device host startup');
  socket=createConnection(port,'127.0.0.1');
  socket.setTimeout(5000,()=>socket.destroy());
  await once(socket,'connect');
  const lines=createInterface({input:socket})[Symbol.asyncIterator]();
  let round=1, delayUs=1000, model='air';
  async function step(actions=[],supply=true,hide=false){
    socket.write(JSON.stringify({model,steps:5,actions,supply,hide,round,profile:{delay_us:delayUs,loss_ppm:0},upgrades:{power_bank:round===2?1:0}})+'\n');
    return JSON.parse((await lines.next()).value);
  }
  let devices=await step([['d1','open','blockfall'],['d2','open','notes'],['d3','open','snake']]);
  assert.deepEqual(devices.map(s=>s.active_app),['blockfall','notes','snake']);
  assert.deepEqual(devices.map(s=>[s.instance_id,s.model_id,s.os,s.role]),[
    ['d1','air','macOS','laptop'],['d2','mini','iPadOS','tablet'],['d3','pro16','iOS','phone']
  ]);
  assert.deepEqual(devices[2].pixels,[1206,2622]);
  assert.equal(devices[2].capacity_wh,13.942);
  const instance=devices[0].windows.blockfall.viewport_id;
  const before=devices[0].cores.blockfall.board.steps;
  devices=await step(['Z','Fire'].map(key=>['d1','input','blockfall',{instance,key}]));
  assert.equal(devices[0].cores.blockfall.board.steps,before+1);
  devices=await step([],false);
  assert(devices.every(s=>!s.attached && s.external_supply_w===0));
  devices=await step([],true,true);
  assert(devices.every(s=>s.attached && !s.visibility.visible));
  devices=await step();
  assert(devices.every(s=>s.visibility.visible));
  devices=await step([['d1','Sleep']]);
  assert.equal(devices[0].powered,false);
  devices=await step([['d1','Wake']]);
  assert.equal(devices[0].powered,true);
  devices=await step([['d1','open','relay']]);
  for(let i=0;i<20 && !devices[0].network_summary.rtt_us;i++) devices=await step();
  const net=devices[0].network_summary;
  assert(net.rtt_us>0);
  assert.equal(net.rtt_ms,net.rtt_us/1000);
  assert.equal(net.loss_rate,net.loss);
  round++;
  const reset=await step();
  assert.equal(reset[0].capacity_wh,devices[0].capacity_wh+18);
  assert.equal(reset[0].active_app,null);
  assert.equal(reset[0].network_summary.rtt_ms,null);
  assert(reset[0].sim_time_us < devices[0].sim_time_us);
  async function measure(delay) {
    ++round;
    delayUs = delay;
    let [laptop] = await step([['d1','open','relay']]);
    for (let i=0;i<20 && !laptop.network_summary.rtt_us;i++) [laptop] = await step();
    assert(laptop.network_summary.rtt_us > 0);
    return laptop.network_summary.rtt_ms;
  }
  const low = await measure(1000);
  const high = await measure(20000);
  console.log('Wi-Fi RTT (ms)', low, high);
  assert(high > low);
  ++round;
  model='mbp14';
  const [pro]=await step();
  assert.equal(pro.model_id,model);
  assert.equal(pro.capacity_wh,72.4);
  assert.equal(pro.desktop.chip,'Apple M4');
  console.log('PASS three screens, Blockfall, shared power, hide/reveal, sleep/wake, network units');
} finally {
  socket?.destroy();
  if(child.exitCode===null) await Promise.race([once(child,'exit'),delay(1000)]);
  if(child.exitCode===null)child.kill();
  await rm(portFile,{force:true});
  await (await import('node:fs/promises')).rmdir(temp);
}
