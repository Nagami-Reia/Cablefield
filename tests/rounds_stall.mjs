// Exercise the actual UE receiver over loopback, without a running classroom.
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {createServer} from 'node:net';
import {once} from 'node:events';
import {join,resolve} from 'node:path';
import {setTimeout as delay} from 'node:timers/promises';

const engine = process.argv[2] || 'C:/Program Files/Epic Games/UE_5.8/Engine';
const server = createServer().listen(0,'127.0.0.1');
await once(server,'listening');
const connection = once(server,'connection');
const child = spawn(join(engine,'Binaries/Win64/UnrealEditor-Cmd.exe'),[
  resolve('UE5/Cablefield.uproject'),'/Engine/Maps/Entry?game=/Script/Cablefield.RoundsMode',
  '-game','-windowed','-ResX=1280','-ResY=800','-d3d11','-NoSplash','-nop4',
  '-nosound','-unattended','-stdout','-RoundsPort='+server.address().port
],{windowsHide:true,stdio:['ignore','pipe','inherit']});
let log='';
child.stdout.on('data',data=>{log=(log+data).slice(-60000)});
let peer, resumed=false;
const exit = once(child,'exit');
const timeout=setTimeout(()=>child.kill(),100000);
try {
  await Promise.race([exit, (async()=>{
    [peer]=await connection;
    const frame=Buffer.alloc(1280*800*4);
    async function sendFrame(){
      let response='';
      peer.write(frame);
      while(!response.includes('next\n')){
        const [chunk]=await once(peer,'data',{signal:AbortSignal.timeout(6000)});
        response+=chunk;
      }
    }
    await sendFrame();
    await delay(11000);
    await sendFrame();
    resumed=true;
    console.log('PASS receiver resumed after 11 seconds');
    peer.end();
    await exit;
  })()]);
  assert(resumed,'UE exited before the second frame');
  assert(log.includes('RoundsBridge failure=stream-stalled'),log.slice(-600));
  console.log('PASS stream timeout classified');
} finally {
  clearTimeout(timeout);
  peer?.destroy();
  server.close();
  if(child.exitCode===null) child.kill();
}
