import http from 'node:http';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { Fleet, Phase1 } from './fleet.mjs';
import { models } from './catalog.mjs';

export async function desktop(path, port = 4176) {
  const sim = new Phase1(path),
    f = new Fleet(sim);
  const html = readFileSync(new URL('desktop.html', import.meta.url));
  const icons = new Map(['switch_device','close','power','split','hide','cable','wifi','speedtest'].map(name=>{
    const size = ['cable','wifi'].includes(name) ? 32 : 18;
    return ['/icons/'+name+'.png',readFileSync(new URL('../../assets/icons/silhouette/'+size+'/icon_'+name+'.png',import.meta.url))];
  }));
  const cables = (await sim.report()).state.cables;
  let serial = 0,
    queue = Promise.resolve();
  function cmd(type, payload) {
    return { command_id: 'ui/' + ++serial, at_us: f.now, actor_id: 'operator', type, payload };
  }
  for (const device_id of f.devices.keys()) f.submit(cmd('PowerOn', { device_id }));
  await f.advance(650000);
  for (const app_id of ['compute', 'relay'])
    f.submit(cmd('LaunchApp', { device_id: 'd1', app_id }));
  f.submit(cmd('SplitView', { device_id: 'd1', app_id: 'compute', other: 'relay' }));
  await f.advance(900000);
  async function step({ action, payload = {}, frames = 0 }) {
    let result = { accepted: true },
      external = [];
    const id = f.focus,
      d = f.devices.get(id);
    if (action === 'Cable') {
      const attached = cables['c' + (+id[1] + 1)].endpoints[1] != null;
      external.push(
        cmd(attached ? 'DisconnectPort' : 'ConnectPort', {
          cable_id: 'c' + (+id[1] + 1),
          end: 1,
          port_id: 'p' + id[1],
        }),
      );
    } else if (action === 'PauseClock') f.paused = !f.paused;
    else if (action) result = f.submit(cmd(action, { device_id: id, ...payload }));
    const events = await f.advance(
      f.now + Math.min(200, Math.max(0, frames | 0)) * 50000,
      external,
    );
    for (const e of events)
      if (['CableConnected', 'CableDisconnected'].includes(e.type)) cables[e.entity_id] = e.payload;
    const failed = events.find((e) => e.type === 'CommandFinished' && !e.payload.accepted);
    if (failed) result = failed.payload;
    const devices = f.snapshot().map((s) => ({
      ...s,
      name: models.get(s.model_id).model_name,
      kind: models.get(s.model_id).device_type,
      split: f.devices.get(s.instance_id).canSplit,
    }));
    return {
      devices,
      focus: f.focus,
      paused: f.paused,
      result,
      events: f
        .drain()
        .filter((e) => e.entity_id === f.focus)
        .slice(-8),
    };
  }
  const server = http.createServer(async (req, res) => {
    res.setHeader('Cache-Control', 'no-store');
    if (req.method === 'GET' && icons.has(req.url)) {
      res.setHeader('Content-Type','image/png');
      res.setHeader('Cache-Control','private, max-age=3600');
      res.end(icons.get(req.url));
      return;
    }
    if (req.method === 'GET' && req.url.split('?')[0] === '/') {
      res.setHeader('Content-Type', 'text/html; charset=utf-8');
      res.end(html);
      return;
    }
    if (
      req.method !== 'POST' ||
      req.url !== '/step' ||
      req.headers['content-type'] !== 'application/json'
    ) {
      res.writeHead(404);
      res.end();
      return;
    }
    try {
      let raw = '';
      for await (const chunk of req) {
        raw += chunk;
        if (raw.length > 4096) throw Error('size');
      }
      const task = queue.then(() => step(JSON.parse(raw)));
      queue = task.catch(() => {});
      res.setHeader('Content-Type', 'application/json');
      res.end(JSON.stringify(await task));
    } catch {
      res.writeHead(400);
      res.end();
    }
  });
  server.on('close', () => sim.close());
  return new Promise((resolve) => server.listen(port, '127.0.0.1', () => resolve(server)));
}
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const s = await desktop(process.argv[2]);
  console.log('http://127.0.0.1:' + s.address().port);
}
