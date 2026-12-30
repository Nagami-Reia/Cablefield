import http from 'node:http';
import path from 'node:path';
import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { Fleet, Phase1 } from '../Systems/Device/fleet.mjs';
import { models } from '../Systems/Device/catalog.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');
const PORT = Number(process.env.PHASE2_PORT || 4177);

function resolveBridgeBinary() {
  const candidates = [
    process.argv[2],
    process.env.PHASE2_BRIDGE_EXE,
    path.join(REPO_ROOT, 'external', 'phase2', 'device-bridge.exe'),
    path.join(REPO_ROOT, 'build', 'Release', 'device-bridge.exe'),
    path.join(REPO_ROOT, 'build', 'device-bridge.exe'),
  ].filter(Boolean);
  for (const c of candidates) {
    if (existsSync(c)) return c;
  }
  return null;
}

const bridgeExe = resolveBridgeBinary();
if (!bridgeExe) {
  console.error('device-bridge.exe not found. Run tools/build_phase2_bridge.ps1 first.');
  process.exit(1);
}

let sim = null;
let fleet = null;
let serial = 0;
let lastStripConnected = true;
let lastHidden = false;
let lastFocus = 'd1';
let queue = Promise.resolve();

function nextCmd(type, payload) {
  return {
    command_id: `cf/${++serial}`,
    at_us: fleet.now,
    actor_id: 'player',
    type,
    payload,
  };
}

async function initSession() {
  if (sim) {
    try { sim.close(); } catch {}
  }
  sim = new Phase1(bridgeExe);
  // d1 = Aero 13 (Laptop, 52.6Wh), d2 = Pocket (Phone), d3 = Folio (standby classroom device)
  fleet = new Fleet(sim, ['air', 'pocket', 'folio']);
  serial = 0;
  lastStripConnected = true;
  lastHidden = false;
  lastFocus = 'd1';

  for (const device_id of ['d1', 'd2']) {
    fleet.submit(nextCmd('PowerOn', { device_id }));
  }
  await fleet.advance(650000);
  // Launch compute + relay on laptop (d1) to drive real Phase 1 C++20 network probes & Wh load
  fleet.submit(nextCmd('LaunchApp', { device_id: 'd1', app_id: 'compute' }));
  fleet.submit(nextCmd('LaunchApp', { device_id: 'd1', app_id: 'relay' }));
  fleet.submit(nextCmd('SplitView', { device_id: 'd1', app_id: 'compute', other: 'relay' }));
  // Launch lightweight app on drawer phone (d2)
  fleet.submit(nextCmd('LaunchApp', { device_id: 'd2', app_id: 'compute' }));
  await fleet.advance(900000);
  fleet.drain();
}

function summarizeDevice(snap) {
  const m = models.get(snap.model_id);
  const capWh = Number(m?.specs?.capacity_wh ?? 50);
  const net = snap.network_summary || {};
  const rttMs =
    typeof net.avg_rtt_ms === 'number'
      ? net.avg_rtt_ms
      : typeof net.rtt_ms === 'number'
        ? net.rtt_ms
        : typeof net.p50_ms === 'number'
          ? net.p50_ms
          : null;
  const loss =
    typeof net.loss_rate === 'number'
      ? net.loss_rate
      : typeof net.loss === 'number'
        ? net.loss
        : null;
  return {
    id: snap.instance_id,
    model_id: snap.model_id,
    model_name: m?.model_name || snap.model_id,
    power_state: snap.power_state,
    powered: snap.power_state === 'awake' || snap.power_state === 'booting',
    battery_wh: Number((snap.battery_wh ?? 0).toFixed(3)),
    capacity_wh: capWh,
    battery_percent: Number((snap.battery_percent ?? 0).toFixed(2)),
    charging: Boolean(snap.charging),
    external_supply_w: Number((snap.external_supply_w ?? 0).toFixed(2)),
    supply_reason: snap.supply_reason || 'ok',
    consumption_w: Number((snap.consumption_w ?? 0).toFixed(2)),
    temperature_c: Number((snap.temperature_c ?? 28).toFixed(2)),
    thermal_state: snap.thermal_state || 'cool',
    throttled: snap.thermal_state === 'throttled',
    performance: Number((snap.performance ?? 1).toFixed(3)),
    connection_state: snap.connection_state || 'connected',
    rtt_ms: rttMs,
    loss_rate: loss,
  };
}

async function handleSync(body) {
  if (body.reset_round) {
    await initSession();
  }

  const external = [];
  const wantFocus = body.active_device === 'phone' ? 'd2' : 'd1';
  if (wantFocus !== lastFocus) {
    fleet.submit(nextCmd('SelectDevice', { device_id: wantFocus }));
    lastFocus = wantFocus;
  }

  const wantHidden = Boolean(body.hidden);
  if (wantHidden !== lastHidden) {
    fleet.submit(nextCmd(wantHidden ? 'HideDevice' : 'RevealDevice', { device_id: 'd1' }));
    fleet.submit(nextCmd(wantHidden ? 'HideDevice' : 'RevealDevice', { device_id: 'd2' }));
    lastHidden = wantHidden;
  }

  const wantStrip = body.strip_connected !== false;
  if (wantStrip !== lastStripConnected) {
    const cmdType = wantStrip ? 'ConnectPort' : 'DisconnectPort';
    external.push(nextCmd(cmdType, { cable_id: 'c2', end: 1, port_id: 'p1' }));
    external.push(nextCmd(cmdType, { cable_id: 'c3', end: 1, port_id: 'p2' }));
    lastStripConnected = wantStrip;
  }

  // Advance real Phase 1/2 microsecond clock (clamped 50ms..2000ms per sync call)
  const dtMs = Math.max(50, Math.min(2000, Number(body.dt_ms || 250)));
  // Apply 20x time acceleration so 55-80s classroom rounds exhibit real Wh drain & thermal throttle!
  const simAccel = Math.max(1, Math.min(40, Number(body.time_scale || 18)));
  const advanceUs = Math.round(dtMs * 1000 * simAccel);
  const p1Events = await fleet.advance(fleet.now + advanceUs, external);
  const devEvents = fleet.drain();

  const snaps = fleet.snapshot();
  const d1 = summarizeDevice(snaps.find((s) => s.instance_id === 'd1') || snaps[0]);
  const d2 = summarizeDevice(snaps.find((s) => s.instance_id === 'd2') || snaps[1]);

  // Extract latest Phase 1 network probe RTT / loss from p1Events if emitted
  let probeRtt = d1.rtt_ms;
  let probeLoss = d1.loss_rate;
  for (let i = p1Events.length - 1; i >= 0; i--) {
    const ev = p1Events[i];
    if (ev.type === 'NetworkSample' && ev.payload) {
      if (typeof ev.payload.rtt_ms === 'number') probeRtt = ev.payload.rtt_ms;
      else if (typeof ev.payload.avg_rtt_ms === 'number') probeRtt = ev.payload.avg_rtt_ms;
      if (typeof ev.payload.loss_rate === 'number') probeLoss = ev.payload.loss_rate;
      break;
    }
    if (ev.type === 'RequestFinished' && ev.payload && typeof ev.payload.response_us === 'number') {
      probeRtt = Number((ev.payload.response_us / 1000).toFixed(1));
      break;
    }
  }

  return {
    ok: true,
    engine: 'phase1+phase2-cpp20',
    sim_time_s: Number((fleet.now / 1e6).toFixed(2)),
    laptop: d1,
    phone: d2,
    network: {
      rtt_ms: probeRtt,
      loss_rate: probeLoss,
      connected: d1.connection_state === 'connected',
    },
    recent_events: devEvents.slice(-4).map((e) => `${e.entity_id}:${e.type}`),
  };
}

await initSession();

const server = http.createServer(async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  if (req.method === 'GET' && req.url === '/healthz') {
    res.end(
      JSON.stringify({
        ok: true,
        engine: 'phase1+phase2-cpp20',
        bridge: path.basename(bridgeExe),
        sim_time_us: fleet.now,
      }),
    );
    return;
  }
  if (req.method === 'POST' && req.url === '/sync') {
    let raw = '';
    for await (const chunk of req) {
      raw += chunk;
      if (raw.length > 16384) {
        res.writeHead(413);
        res.end(JSON.stringify({ ok: false, error: 'payload_too_large' }));
        return;
      }
    }
    try {
      const body = raw ? JSON.parse(raw) : {};
      const task = queue.then(() => handleSync(body));
      queue = task.catch(() => {});
      const out = await task;
      res.end(JSON.stringify(out));
    } catch (err) {
      res.writeHead(400);
      res.end(JSON.stringify({ ok: false, error: String(err?.message || err) }));
    }
    return;
  }
  res.writeHead(404);
  res.end(JSON.stringify({ ok: false, error: 'not_found' }));
});

process.on('SIGINT', () => {
  try { sim?.close(); } catch {}
  server.close(() => process.exit(0));
});
process.on('SIGTERM', () => {
  try { sim?.close(); } catch {}
  server.close(() => process.exit(0));
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`[Phase1+2 Bridge] LIVE on http://127.0.0.1:${PORT} (${bridgeExe})`);
});
