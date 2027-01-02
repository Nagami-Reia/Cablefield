import assert from 'node:assert/strict';
import { catalog, models } from './catalog.mjs';
import { Device } from './device.mjs';
import { Fleet, Phase1 } from './fleet.mjs';
const { ok, equal, deepEqual, throws } = assert;
function close(a, b) {
  ok(Math.abs(a - b) < 1e-8, a + ' vs ' + b);
}
const rows = [...models.values()];
deepEqual([...models.keys()].sort(), ['air','desk','folio','forge','mbp14','mini','plus','pocket','pro16','studio']);
throws(() => catalog([rows[0], rows[0]]));
for (const bad of [{ width_cm: 10 }, { mass_g: -1 }, { width_mm: '100mm' }])
  throws(() => catalog([{ ...rows[0], specs: bad }]));
throws(() => catalog([{ ...rows[0], sources: [] }]));
for (const r of rows)
  for (const k of Object.keys(r.specs))
    ok(r.sources.some((s) => s.fields.includes(k) && s.provenance === 'manufacturer'));
console.log('D01 D02 catalog and provenance');
const compute = { app_id: 'compute' },
  relay = { app_id: 'relay' };
function powered(options = {}) {
  const d = new Device('x', 'air', 'test', options);
  if (!d.p.capacity_wh) supply(d, 100);
  d.action('PowerOn');
  d.tick(500000);
  d.settle();
  return d;
}
function supply(d, w) {
  d.receive({ type: 'SupplyChanged', payload: { available: w > 0, delivered_w: w } });
}
function run(d, seconds) {
  d.tick(d.now + seconds * 1e6);
}
const d = powered(),
  initial = d.wh;
run(d, 360);
close(d.wh, initial - d.watts / 10);
const low = d.wh;
supply(d, d.watts + 5);
run(d, 360);
close(d.wh, low + 0.45);
supply(d, 1);
const high = d.wh;
run(d, 360);
close(d.wh, high - (d.watts - 1) / 10);
supply(d, 1000);
run(d, 7200);
equal(d.wh, d.p.capacity_wh);
supply(d, 0);
run(d, 1);
ok(d.awake);
const bare = powered({ capacity_wh: 0 });
supply(bare, 0);
bare.settle();
equal(bare.power, 'off');
const dying = powered();
dying.action('LaunchApp', relay);
dying.wh = 0.00001;
run(dying, 10);
equal(dying.wh, 0);
equal(dying.power, 'off');
equal(dying.running.size, 0);
ok(!dying.enabled);
console.log('D03 D04 D05 D06 Wh conservation, unplug, exhaustion');
const constrained = powered();
constrained.wh = 0.5;
run(constrained, 0.05);
ok(constrained.performance < constrained.p.performance_index);
const hot = powered();
hot.action('LaunchApp', compute);
run(hot, 600);
ok(hot.events.some((e) => e.payload.state === 'throttled'));
hot.action('CloseApp', compute);
run(hot, 500);
ok(hot.temp < 54 && hot.thermal !== 'throttled');
const multi = powered();
multi.action('LaunchApp', compute);
const single = multi.watts;
multi.action('LaunchApp', relay);
multi.action('FocusApp', compute);
const background = multi.watts;
close(
  [...multi.running.values()].reduce((s, a) => s + a.budget, 0),
  multi.performance,
);
multi.action('SplitView', { ...compute, other: 'relay' });
ok(multi.watts > background && background > single);
multi.action('CloseApp', relay);
close(multi.watts, single);
multi.receive({ type: 'ConnectionChanged', payload: { connected: true } });
run(multi, 3);
ok(!multi.out.some((c) => c.type === 'RequestTraffic'));
multi.action('LaunchApp', relay);
run(multi, 0.05);
const req = multi.out.at(-1);
equal(req.type, 'RequestTraffic');
multi.receive({
  type: 'RequestFinished',
  at_us: multi.now,
  cause_id: 'stale',
  payload: { ok: true },
});
equal(multi.running.get('relay').result, 'pending');
multi.receive({
  type: 'RequestFinished',
  at_us: multi.now,
  cause_id: req.command_id,
  payload: { ok: true },
});
equal(multi.running.get('relay').result, 'success');
run(multi, 4);
ok(multi.events.some((e) => e.payload.status === 'timeout'));
console.log('D07 D08 D09 thermal recovery, budgets, mock responses');
const command = (id, t, type, p = {}, device_id = 'd1') => ({
  command_id: id,
  at_us: t,
  actor_id: 'tester',
  type,
  payload: { device_id, ...p },
});
async function replay() {
  const f = new Fleet({ exchange: async () => [] });
  const act = (id, type, p = {}, dev) => f.submit(command(id, f.now, type, p, dev));
  ok(act('1', 'PowerOn').accepted);
  await f.advance(500000);
  ok(act('2', 'LaunchApp', compute).accepted);
  const before = f.snapshot();
  equal(act('2', 'PowerOff').reason_code, 'duplicate');
  ok(!act('3', 'SplitView', { ...compute, other: 'relay' }).accepted);
  deepEqual(before, f.snapshot());
  act('4', 'SelectDevice', {}, 'd2');
  equal(f.focus, 'd2');
  const [a, b] = f.snapshot();
  equal(a.applications.length, 1);
  equal(b.applications.length, 0);
  ok(a.battery_wh !== b.battery_wh);
  act('5', 'Sleep');
  await f.advance(1000000);
  equal(f.snapshot()[0].power_state, 'sleep');
  act('6', 'Wake');
  act('7', 'HideDevice');
  ok(!f.snapshot()[0].visibility.visible);
  act('8', 'RevealDevice');
  for (const condition of ['seized', 'damage']) {
    act(condition, 'ApplyDeviceCondition', { condition });
    ok(!f.snapshot()[0].network_enabled);
    act('restore' + condition, 'RestoreDeviceCondition', { condition });
    ok(f.snapshot()[0].network_enabled);
  }
  f.paused = true;
  const snapshot = f.snapshot();
  await f.advance(9000000);
  deepEqual(f.snapshot(), snapshot);
  f.paused = false;
  act('off', 'PowerOff');
  await f.advance(1500000);
  equal(f.snapshot()[0].power_state, 'off');
  return [f.snapshot(), f.drain()];
}
deepEqual(await replay(), await replay());
console.log('D10 D11 D12 D13 selection, lifecycle, restrictions, replay');
const bridge = new Phase1(process.argv[2]);
try {
  const f = new Fleet(bridge),
    d = f.devices.get('d1');
  f.devices.set('d3', new Device('d3', 'air', 'player', { capacity_wh: 0 }));
  const cable = (id, type) => command(id, f.now, type, { cable_id: 'c2', end: 1, port_id: 'p1' });
  await f.advance(0, [cable('pull', 'DisconnectPort')]);
  equal(d.supply, 0);
  ok(f.submit(command('bare-boot', 0, 'PowerOn', {}, 'd3')).accepted);
  ok(f.submit(command('boot', 0, 'PowerOn')).accepted);
  await f.advance(600000, [cable('plug', 'ConnectPort')]);
  ok(d.awake && d.snapshot().charging);
  ok(f.devices.get('d3').awake, 'batteryless boot must settle against awake demand');
  await f.advance(f.now, [
    command('bare-pull', f.now, 'DisconnectPort', { cable_id: 'c4', end: 1 }),
  ]);
  equal(f.devices.get('d3').power, 'off');
  const wh = d.wh;
  ok(f.submit(command('launch', f.now, 'LaunchApp', relay)).accepted);
  const result = await f.advance(1500000);
  ok(result.some((e) => e.type === 'NetworkSample') && d.summary.rtt_us > 0);
  equal(d.running.get('relay').result, 'success');
  ok(d.wh > wh);
  await f.advance(1600000, [
    cable('pull2', 'DisconnectPort'),
    command('ap', f.now, 'Fault', { node: 10, duration_us: 500000 }),
  ]);
  ok(d.awake && !d.connected && d.supply === 0);
  await f.advance(4000000, [cable('plug2', 'ConnectPort')]);
  ok(d.connected && d.snapshot().charging && d.running.get('relay').result === 'success');
  const history = f.drain();
  ok(history.every((e, i) => !i || e.at_us >= history[i - 1].at_us));
  console.log('D14 Phase 1 cable, charge, real request, AP outage, reconnect');
} finally {
  bridge.close();
}
