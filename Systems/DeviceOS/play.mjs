import {createServer} from 'node:net'
import {spawn,execFileSync} from 'node:child_process'
import {resolve,dirname,join} from 'node:path'
import {fileURLToPath} from 'node:url'
import {existsSync} from 'node:fs'
import {Host} from './host.mjs'
const root=resolve(dirname(fileURLToPath(import.meta.url)),'../..')
const build=resolve(root,'../osbuild'),windows=process.platform==='win32'
const exe=join(build,windows?'Release/device-bridge.exe':'device-bridge')
if(!existsSync(exe)||process.argv.includes('--build')){
 const cm=process.env.CMAKE||'cmake'
 execFileSync(cm,['-S',join(root,'Systems/Device'),'-B',build,'-DCMAKE_BUILD_TYPE=Release'],{stdio:'inherit'})
 execFileSync(cm,['--build',build,'--target','device-bridge','--config','Release','--parallel','4'],{stdio:'inherit'})
}
const h=new Host(exe)
for(const id of h.f.devices.keys())h.act(id,'PowerOn')
for(let i=0;i<13;i++)await h.step()
const server=createServer(socket=>{
 server.close()
 socket.setNoDelay(true)
 let buffer='',chain=Promise.resolve()
 socket.on('data',chunk=>{
 buffer+=chunk
 while(buffer.includes('\n')){
 const line=buffer.slice(0,buffer.indexOf('\n'));buffer=buffer.slice(line.length+1)
 chain=chain.then(async()=>{
 const {steps,actions}=JSON.parse(line)
 let error=''
 for(const [id,op,app,arg] of actions){
 if(['plug','isp','ap'].includes(op))await h.external(id,op)
 else{
 const r=h.act(id,op,app,arg)
 if(!r.accepted)error=r.reason_code
 }
 }
 for(let i=0;i<Math.min(steps,10);i++)await h.step()
 h.drain()
 socket.write(JSON.stringify({error,devices:[...h.f.devices.keys()].map(id=>h.view(id))})+'\n')
 }).catch(e=>{console.error(e);socket.destroy()})
 }
 })
 socket.on('error',()=>{})
})
server.listen(0,'127.0.0.1',()=>{
 const args=['--path',join(root,'Systems/DeviceOS/Desk'),'--',''+server.address().port]
 if(process.argv.includes('--capture'))args.push(join(root,'Docs/Device/Captures'))
 const godot=spawn(process.env.GODOT||'godot',args,{stdio:'inherit'})
 godot.on('error',e=>{console.error(e);h.close();server.close();process.exitCode=1})
 godot.on('exit',code=>{h.close();if(server.listening)server.close();process.exitCode=code||0})
})
