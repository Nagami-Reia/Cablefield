import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { Host, compatible } from './host.mjs';
import { create, input, tick } from './games.mjs';
import { profiles } from '../Device/catalog.mjs';
const { ok, equal, deepEqual, throws } = assert;
const h = new Host(process.argv[2], 71);
const ids = ['d1', 'd2', 'd3'];
function act(...args) {
  const result = h.act(...args);
  ok(result.accepted, args + ' ' + result.reason_code);
}
function view(id) {
  return h.view(id);
}
function key(id, app, key) {
  act(id, 'input', app, { instance: view(id).windows[app].viewport_id, key });
}
async function advance(n) {
  for (let i = 0; i < n; i++) await h.step();
}
try {
  for (const id of ids) act(id, 'PowerOn');
  await advance(14);
  deepEqual(
    ids.map((id) => view(id).kind),
    ['Laptop', 'Tablet', 'Smartphone'],
  );
  const d = h.f.devices.get('d1');
  for (const patch of [
    { entrypoint: 'missing' },
    { supported_device_types: [] },
    { min_performance: 1e6 },
    { min_viewport: [9999, 100] },
  ])
    throws(() => compatible({ ...profiles[0], ...patch }, d, [800, 400]));
  ok(!h.act('d1', 'open', 'absent').accepted);
  console.log('O02 O03 shell and app compatibility');
  for (const kind of ['snake', 'star', 'blocks']) {
    const g = create(kind, 42);
    input(g, 'Fire');
    if (kind === 'blocks') for (let i = 0; i < 12; i++) input(g, 0);
    else {
      input(g, 'Left');
      if (kind === 'star') input(g, 'Fire');
      tick(g, 300000000);
    }
    ok(['solved', 'over'].includes(g.phase));
    input(g, 'Restart');
    equal(g.phase, 'playing');
    equal(g.score, 0);
  }
  for (const id of ids) {
    act(id, 'open', 'snake');
    key(id, 'snake', 'Fire');
  }
  key('d2', 'snake', 'Up');
  await advance(12);
  equal(view('d1').cores.snake.score, 25);
  equal(view('d2').cores.snake.score, 0);
  equal(view('d3').cores.snake.score, 25);
  ok(
    !h.act('d2', 'input', 'snake', {
      instance: view('d1').windows.snake.viewport_id,
      key: 'Restart',
    }).accepted,
  );
  const events = h.drain();
  equal(new Set(events.map((e) => e.event_id)).size, events.length);
  ok(
    events.some(
      (e) => e.type === 'Score' && e.source === 'game' && e.cause_id && !('cash' in e.payload),
    ),
  );
  ok(
    events.every(
      (e, i) => !i || (e.sequence > events[i - 1].sequence && e.at_us >= events[i - 1].at_us),
    ),
  );
  console.log('O04 O05 O16 O17 end, restart, independent scores and event IDs');
  const before = structuredClone(view('d1').cores.snake);
  act('d1', 'rect', 'snake', [-300, 18, 320, 300]);
  deepEqual(view('d1').windows.snake.rect, [0, 42, 320, 300]);
  act('d1', 'full', 'snake');
  equal(view('d1').windows.snake.mode, 'full');
  act('d1', 'float', 'snake');
  equal(view('d1').windows.snake.rect[2], 320);
  act('d1', 'min', 'snake');
  await advance(12);
  act('d1', 'open', 'snake');
  deepEqual(view('d1').cores.snake, before);
  const power = view('d1').consumption_w;
  act('d1', 'open', 'notes');
  key('d1', 'notes', 'A');
  ok(view('d1').cores.notes.text.endsWith('A'));
  act('d1', 'float', 'notes');
  equal(view('d1').foreground_apps.length, 2);
  act('d1', 'split', 'notes', 'snake');
  ok(view('d1').consumption_w > power);
  act('d1', 'focus', 'snake');
  act('d1', 'pause', 'snake');
  await advance(10);
  act('d1', 'resume', 'snake');
  deepEqual(view('d1').cores.snake, before);
  act('d1', 'close', 'snake');
  act('d1', 'open', 'snake');
  deepEqual(view('d1').cores.snake, before);
  console.log('O06 O09 O10 laptop bounds, layout budgets, note editing, pause and restore');
  act('d2', 'open', 'notes');
  act('d2', 'split', 'notes', 'snake');
  act('d2', 'rotate');
  act('d2', 'divider', 'notes', 0.6);
  equal(view('d2').visibility.orientation, 'landscape');
  ok(view('d2').windows.notes.rect[2] > view('d2').windows.snake.rect[2]);
  act('d3', 'open', 'notes');
  ok(!h.act('d3', 'split', 'notes', 'snake').accepted);
  act('d3', 'recent');
  equal(view('d3').active_app, null);
  act('d3', 'open', 'snake');
  console.log('O07 O08 tablet rotate and divider, phone single foreground');
  act('d1', 'open', 'star');
  key('d1', 'star', 'Fire');
  act('d1', 'network', 'star');
  await advance(8);
  equal(view('d1').cores.star.shield, 1);
  await h.external('d1', 'plug');
  await h.external('d1', 'isp');
  equal(view('d1').network, 'ISP DOWN');
  key('d3', 'snake', 'Restart');
  await advance(60);
  ok(view('d3').cores.snake.score > 0);
  equal(view('d1').applications.find((a) => a.app_id === 'star').result, 'timeout');
  ok(!view('d1').attached && view('d1').power_state === 'awake');
  await h.external('d1', 'plug');
  await advance(160);
  equal(view('d1').network, 'AP LINK');
  await h.external('d1', 'ap');
  key('d3', 'snake', 'Restart');
  await advance(13);
  ok(view('d3').cores.snake.score > 0 && view('d3').network === 'NO AP');
  await advance(172);
  equal(view('d1').applications.find((a) => a.app_id === 'star').result, 'success');
  console.log('O13 O14 powered play through disconnect, AP/ISP outage, shield and recovery');
  const optimal = view('d1').performance;
  let throttled = false;
  for (let i = 0; i < 9000 && !throttled; i++) {
    if (view('d1').cores.star.phase !== 'playing') key('d1', 'star', 'Restart');
    await h.step();
    throttled = d.thermal === 'throttled';
  }
  ok(throttled && d.performance < optimal);
  act('d1', 'home');
  await advance(5500);
  ok(d.thermal !== 'throttled');
  console.log('O15 actual star load throttles; background cooling recovers');
  for (let n = 0; n < 100; n++) {
    for (const id of ids) {
      for (const app of [...h.f.devices.get(id).running.keys()]) act(id, 'close', app);
      act(id, 'open', 'snake');
      act(id, 'open', 'notes');
      if (id !== 'd3') act(id, 'split', 'snake', 'notes');
    }
    await h.step();
    equal(h.cores.size, 6);
    equal(h.bridge.child.stdout.listenerCount('data'), 1);
    h.drain();
  }
  for (const id of ids) act(id, 'PowerOff');
  await advance(6);
  equal(h.cores.size, 0);
  equal(
    [...h.shell.values()].reduce((s, w) => s + Object.keys(w.windows).length, 0),
    0,
  );
  console.log('O20 100 cycles, 3 devices, zero residual instances/windows, one IPC listener');
  const source = (file) => readFileSync(new URL(file, import.meta.url), 'utf8').replace(/\r\n/g, '\n');
  const original = source('../../Standalone/Blockfall/Blockfall.html')
    .split('<script id="core">')[1].split('</script>')[0].trim();
  equal(source('./blockfall.mjs').trim(), original + '\nexport { Blockfall };');
  act('d1', 'PowerOn');
  await advance(14);
  act('d1', 'open', 'blockfall');
  const board = () => view('d1').cores.blockfall.board;
  const press = (k) => key('d1', 'blockfall', k);
  await advance(24);
  ok(board().y > 0);
  const x = board().x;
  press('Left');
  equal(board().x, x - 1);
  press('Right');
  equal(board().x, x);
  if (board().id === 2) press('Fire');
  press('Z');
  equal(board().r, 1);
  press('Down');
  const steps = board().steps;
  press('Fire');
  equal(board().steps, steps + 1);
  act('d1', 'close', 'blockfall');
  act('d1', 'open', 'blockfall');
  equal(board().steps, steps + 1);
  press('Fire');
  equal(board().steps, steps + 2);
  console.log('Blockfall standalone parity, gravity, movement, rotation, drop and session restore');
} finally {
  h.close();
}
