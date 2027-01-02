import {binding,classroomModels} from '../Device/bindings.mjs';
import { createServer } from 'node:net';
import { spawn, execFileSync } from 'node:child_process';
import { resolve, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { Host } from './host.mjs';
const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const optionalTools = resolve(root, '../cfdeps');
const portable = join(optionalTools, 'godot');
const engine =
  process.env.GODOT ||
  (existsSync(portable) && readdirSync(portable).find((n) => n.endsWith('_console.exe'))
    ? join(
        portable,
        readdirSync(portable).find((n) => n.endsWith('_console.exe')),
      )
    : 'godot');
for (const filename of ['Notebook', 'desk_workstation_kit', 'WhiteCable', 'MagSafe3']) {
  const file = join(root, filename==='desk_workstation_kit'?'assets/models/gltf':'Systems/DeviceOS/Models', filename + '.glb');
  if (!existsSync(file) || readFileSync(file).toString('ascii', 0, 4) !== 'glTF')
    throw Error('Missing model: ' + filename + '. Run git lfs pull');
}
const build = resolve(root, 'external/osbuild'),
  windows = process.platform === 'win32';
const exe = windows ? join(root,'external/phase2/device-bridge.exe') : join(build,'device-bridge');
if (!existsSync(exe) || process.argv.includes('--build')) {
  if(windows) execFileSync('pwsh',['-NoProfile','-File',join(root,'Tools/build_phase2_bridge.ps1')],{stdio:'inherit'});
  else {
  const localCM = join(optionalTools, 'tool/cmake/data/bin/cmake.exe');
  const cm = process.env.CMAKE || (existsSync(localCM) ? localCM : 'cmake');
  execFileSync(
    cm,
    ['-S', join(root, 'Systems/Device'), '-B', build, '-DCMAKE_BUILD_TYPE=Release'],
    { stdio: 'inherit' },
  );
  execFileSync(
    cm,
    ['--build', build, '--target', 'device-bridge', '--config', 'Release', '--parallel', '4'],
    { stdio: 'inherit' },
  );
}
}
const h = new Host(exe,42,undefined,classroomModels());
for (const id of h.f.devices.keys()) h.act(id, 'PowerOn');
for (let i = 0; i < 13; i++) await h.step();
const server = createServer((socket) => {
  server.close();
  socket.setNoDelay(true);
  let buffer = '',
    chain = Promise.resolve();
  socket.on('data', (chunk) => {
    buffer += chunk;
    while (buffer.includes('\n')) {
      const line = buffer.slice(0, buffer.indexOf('\n'));
      buffer = buffer.slice(line.length + 1);
      chain = chain
        .then(async () => {
          const { steps, actions } = JSON.parse(line);
          let error = '';
          for (const [id, op, app, arg] of actions) {
            if (['plug', 'isp', 'ap'].includes(op)) await h.external(id, op);
            else {
              const r = h.act(id, op, app, arg);
              if (!r.accepted) error = r.reason_code;
            }
          }
          for (let i = 0; i < Math.min(steps, 10); i++) await h.step();
          h.drain();
          socket.write(
            JSON.stringify({ error, devices: [...h.f.devices.keys()].map(id => {
              const view = h.screenView(id);
              return {...view,...binding(h.f.devices.get(id),view)};
            }) }) +
              '\n',
          );
        })
        .catch((e) => {
          console.error(e);
          socket.destroy();
        });
    }
  });
  socket.on('error', () => {});
});
server.listen(0, '127.0.0.1', () => {
  const args = ['--path', join(root, 'Systems/DeviceOS/Desk'), '--', '' + server.address().port];
  if (process.argv.includes('--capture')) args.push(join(root, 'Docs/Device/Captures'));
  const godot = spawn(engine, args, { stdio: 'inherit' });
  godot.on('error', (e) => {
    console.error(e);
    h.close();
    server.close();
    process.exitCode = 1;
  });
  godot.on('exit', (code) => {
    h.close();
    if (server.listening) server.close();
    process.exitCode = code || 0;
  });
});
