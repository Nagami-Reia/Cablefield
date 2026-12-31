import { Host } from './host.mjs';
import assert from 'node:assert/strict';
const start = performance.now(),
  h = new Host(process.argv[2], 71);
let events = 0,
  score = 0,
  requests = 0,
  restarts = 0,
  thermal = 0;
function act(...args) {
  const r = h.act(...args);
  assert(r.accepted, r.reason_code);
}
try {
  for (const id of h.f.devices.keys()) act(id, 'PowerOn');
  for (let i = 0; i < 54000; i++) {
    if (i === 14)
      for (const id of h.f.devices.keys()) {
        const game = id === 'd1' ? 'star' : 'snake';
        if (id !== 'd3') act(id, 'open', 'notes');
        act(id, 'open', game);
        if (id !== 'd3') act(id, 'split', game, 'notes');
        if (id === 'd1') act(id, 'network', game);
      }
    if (i === 800 || i === 1600) await h.external('d1', 'plug');
    if (i === 1000) await h.external('d1', 'isp');
    for (const [id, d] of h.f.devices) {
      const app = d.running.get(d.fore[0]);
      if (!app) continue;
      const instance = app.instance_id,
        s = h.cores.get(instance);
      if (s.phase !== 'playing') {
        act(id, 'input', app.profile.app_id, { instance, key: 'Restart' });
        restarts++;
      } else if (s.kind === 'star') {
        if (i % 4 === 0) act(id, 'input', 'star', { instance, key: 'Fire' });
        if (i % 12 === 0)
          act(id, 'input', 'star', { instance, key: i % 288 < 144 ? 'Left' : 'Right' });
      }
    }
    await h.step();
    for (const e of h.drain()) {
      events++;
      if (e.type === 'Score') score++;
      if (e.type === 'RequestFinished') requests++;
      if (e.type === 'ThermalStateChanged') thermal++;
    }
  }
  const { net, cpp_peak_KiB } = await h.bridge.report();
  assert(h.f.now === 2700000000 && requests > 0 && score > 0 && thermal > 0);
  console.log(
    JSON.stringify({
      seed: 71,
      cpp_peak_KiB,
      time: h.f.now,
      events,
      score,
      requests,
      restarts,
      thermal,
      sent: net.sent,
      drops: net.drops,
      peakNodeKiB: process.resourceUsage().maxRSS,
      seconds: (performance.now() - start) / 1000,
    }),
  );
} finally {
  h.close();
}
