import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {createServer} from 'node:net';

const probe = createServer().listen(0,'127.0.0.1');
await once(probe,'listening');
const port = probe.address().port;
await new Promise(resolve => probe.close(resolve));
const child = spawn(process.execPath,['Tools/phase2_bridge_host.mjs',...process.argv.slice(2)],{
  env:{...process.env,PHASE2_PORT:String(port)}, stdio:['ignore','pipe','inherit']
});
try {
  await Promise.race([once(child.stdout,'data'),once(child,'exit').then(()=>{throw Error('startup')})]);
  async function step(options) {
    const reply = await fetch('http://127.0.0.1:'+port+'/sync',{
      method:'POST',body:JSON.stringify({dt_ms:500,profile:{delay_us:5000,loss_ppm:0},...options}),
      signal:AbortSignal.timeout(5000)
    });
    const data = await reply.json();
    assert(data.ok,data.error);
    return data;
  }
  const first = await step({reset_round:true});
  const phone = await step({active_device:'phone',strip_connected:false});
  assert.equal(phone.laptop.sim_time_us-first.laptop.sim_time_us,500000);
  assert.deepEqual(phone.network,phone.phone.network_summary);
  assert.equal(phone.network.rtt_ms,null);
  for(const key of ['laptop','tablet','phone']) assert.equal(phone[key].external_supply_w,0);
  const next = await step({reset_round:true,upgrades:{power_bank:1}});
  assert.equal(next.laptop.capacity_wh,first.laptop.capacity_wh+18);
  assert.equal(next.laptop.sim_time_us,first.laptop.sim_time_us);
  assert(next.laptop.external_supply_w>0);
  console.log('PASS HTTP clock, per-device links, shared power, round reset');
} finally {
  child.kill();
}
