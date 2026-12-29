import { Device } from './device.mjs';
import { models } from './catalog.mjs';
import assert from 'node:assert/strict';
const ids = [...models.keys()];
let initialHeap;
for (let seed = 1; seed <= 10; seed++) {
  const start = performance.now();
  let rng = seed,
    events = 0,
    requests = 0,
    peakApps = 0,
    minWh = Infinity,
    maxTemp = 0;
  const random = () => (rng = (Math.imul(rng, 1664525) + 1013904223) >>> 0) / 4294967296;
  const devices = Array.from({ length: 50 }, (_, i) => {
    const d = new Device('test' + i, ids[i % 8]);
    d.wh = d.p.capacity_wh * (0.4 + random() * 0.55);
    d.action('PowerOn');
    return d;
  });
  for (let t = 50000; t <= 2700000000; t += 50000) {
    for (const d of devices) {
      d.tick(t);
      if (t === 500000) {
        d.action('LaunchApp', { app_id: 'compute' });
        d.action('LaunchApp', { app_id: 'relay' });
        if (d.canSplit) d.action('SplitView', { app_id: 'compute', other: 'relay' });
      }
      if (t % 60000000 === 0 && d.awake) d.action('SetBrightness', { value: random() });
      for (const c of d.out) {
        if (c.type === 'SetClientEnabled')
          d.receive({ type: 'ConnectionChanged', payload: { connected: c.payload.enabled } });
        if (c.type === 'RequestTraffic') {
          requests++;
          d.receive({
            type: 'RequestFinished',
            at_us: t,
            cause_id: c.command_id,
            payload: { ok: true },
          });
        }
      }
      events += d.events.length;
      d.events.length = 0;
      d.out.length = 0;
      minWh = Math.min(minWh, d.wh);
      maxTemp = Math.max(maxTemp, d.temp);
      peakApps = Math.max(peakApps, d.running.size);
      if (
        !(
          d.wh >= 0 &&
          d.wh <= d.p.capacity_wh &&
          Number.isFinite(d.temp + d.performance + d.watts) &&
          d.running.size <= 2
        )
      )
        throw Error('seed ' + seed);
    }
  }
  for (const d of devices) {
    if (d.awake) d.action('PowerOff');
    assert.equal(d.running.size, 0);
  }
  assert(events < 250000 && requests > 0);
  global.gc?.();
  const heap = process.memoryUsage().heapUsed;
  initialHeap ??= heap;
  if (global.gc) assert(heap - initialHeap < 8 * 1024 * 1024, 'post-GC growth seed ' + seed);
  console.log(
    JSON.stringify({
      seed,
      steps: 54000,
      devices: 50,
      requests,
      events,
      peakApps,
      minWh,
      maxTemp,
      heap,
      peakKiB: process.resourceUsage().maxRSS,
      wall_ms: performance.now() - start,
    }),
  );
}
