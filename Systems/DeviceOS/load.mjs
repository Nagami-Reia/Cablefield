import { Fleet, Phase1 } from '../Device/fleet.mjs';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
export const room = () =>
  JSON.parse(readFileSync(new URL('../../Data/Simulation/room.json', import.meta.url)));
export function lab(count) {
  const s = {
    ...room(),
    devices: {},
    cables: {},
    circuits: {},
    ports: {},
    strips: {},
    blocked: {},
    zones: {},
  };
  for (let i = 1; i <= count; i++) {
    const id = 'd' + i,
      grid = 'line' + Math.floor((i - 1) / 10);
    s.circuits[grid] = { limit: 1500, dwell: 200000, cooldown: 300000 };
    s.devices[id] = 0;
    s.ports['o' + i] = { owner: grid, end: 0, type: 'power', point: [0, i] };
    s.ports['p' + i] = { owner: id, end: 1, type: 'power', point: [1, i] };
    s.cables['c' + i] = {
      owner_id: 'room',
      endpoints: ['o' + i, 'p' + i],
      path_points: [],
      length_m: 2,
      type: 'power',
    };
  }
  return s;
}
export async function course(exe, seed) {
  const start = performance.now(),
    bridge = new Phase1(exe, { scene: lab(50), seed });
  try {
    const f = new Fleet(
      bridge,
      Array.from({ length: 50 }, (_, i) => ['air', 'folio', 'pocket'][i % 3]),
    );
    let commands = 0,
      events = 0,
      requests = 0,
      failures = 0,
      peakHeap = 0,
      loads = 0;
    function broadcast(type) {
      let i = 0;
      for (const device_id of f.devices.keys()) {
        const result = f.submit({
          command_id: 'load/' + ++commands,
          actor_id: 'tester',
          at_us: f.now,
          type,
          payload: { device_id, app_id: i++ % 5 === 0 ? 'relay' : 'compute' },
        });
        assert(result.accepted, result.reason_code);
      }
    }
    broadcast('PowerOn');
    for (let j = 1; j <= 2700; j++) {
      const es = await f.advance(j * 1000000);
      if (j === 1) broadcast('LaunchApp');
      events += es.length + f.drain().length;
      for (const e of es) {
        if (e.type === 'RequestFinished') {
          requests++;
          if (!e.payload.ok) failures++;
        }
        if (e.type === 'LoadChanged') loads++;
      }
      if (j % 30 === 0) {
        peakHeap = Math.max(peakHeap, process.memoryUsage().heapUsed);
        for (const d of f.devices.values())
          assert(
            d.supply > 0 &&
              d.awake &&
              Number.isFinite(d.temp + d.wh) &&
              d.wh >= 0 &&
              d.wh <= d.p.capacity_wh,
          );
      }
    }
    const { net, state, cpp_peak_KiB } = await bridge.report();
    assert(net.sent > 0 && requests > 0 && loads > 0 && state.sim_time_us === 2700000000);
    return {
      seed,
      cpp_peak_KiB,
      clock: state.sim_time_us,
      count: 50,
      requests,
      failures,
      loads,
      events,
      sent: net.sent,
      drops: net.drops,
      network_events: net.events,
      peakHeap,
      node_peak_KiB: process.resourceUsage().maxRSS,
      seconds: (performance.now() - start) / 1000,
    };
  } finally {
    bridge.close();
  }
}
