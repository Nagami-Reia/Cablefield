import {classroomModels} from '../Systems/Device/bindings.mjs';
import http from 'node:http';
import path from 'node:path';
import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { Fleet, Phase1 } from '../Systems/Device/fleet.mjs';
import {classroomSnapshot, configureLaptop, ClassroomWifi} from '../Systems/Device/classroom.mjs';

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

let wifi;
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

async function initSession(upgrades, model='air') {
  if (sim) {
    try { sim.close(); } catch {}
  }
  sim = new Phase1(bridgeExe);
  fleet = new Fleet(sim, classroomModels(model));
  wifi = new ClassroomWifi();
  configureLaptop(fleet, upgrades);
  serial = 0;
  lastStripConnected = true;
  lastHidden = false;
  lastFocus = 'd1';

  for (const device_id of ['d1', 'd3']) {
    fleet.submit(nextCmd('PowerOn', { device_id }));
  }
  await fleet.advance(650000);
  // Legacy desktop has no app workload feed. Only run its network probe.
  fleet.submit(nextCmd('LaunchApp', { device_id: 'd1', app_id: 'relay' }));
  await fleet.advance(900000);
  fleet.drain();
}

async function handleSync(body) {
  if (body.reset_round) {
    await initSession(body.upgrades,body.model);
  }

  if(body.model && fleet.devices.get('d1').model.model_id!==body.model) throw Error('model mismatch');
  await wifi.update(fleet, body.profile, cmds => fleet.advance(fleet.now, cmds));
  const external = [];
  const wantFocus = body.active_device === 'phone' ? 'd3' : 'd1';
  if (wantFocus !== lastFocus) {
    fleet.submit(nextCmd('SelectDevice', { device_id: wantFocus }));
    lastFocus = wantFocus;
  }

  const wantHidden = Boolean(body.hidden);
  if (wantHidden !== lastHidden) {
    fleet.submit(nextCmd(wantHidden ? 'HideDevice' : 'RevealDevice', { device_id: 'd1' }));
    fleet.submit(nextCmd(wantHidden ? 'HideDevice' : 'RevealDevice', { device_id: 'd3' }));
    lastHidden = wantHidden;
  }

  const wantStrip = body.strip_connected !== false;
  if (wantStrip !== lastStripConnected) {
    const cmdType = wantStrip ? 'ConnectPort' : 'DisconnectPort';
    external.push(nextCmd(cmdType, { cable_id: 'c2', end: 1, port_id: 'p1' }));
    external.push(nextCmd(cmdType, { cable_id: 'c3', end: 1, port_id: 'p2' }));
    external.push(nextCmd(cmdType, { cable_id: 'c4', end: 1, port_id: 'p3' }));
    lastStripConnected = wantStrip;
  }

  // Advance real Phase 1/2 microsecond clock (clamped 50ms..2000ms per sync call)
  const dtMs = Math.max(50, Math.min(2000, Number(body.dt_ms || 250)));
  await fleet.advance(fleet.now + Math.round(dtMs * 1000), external);
  const devEvents = fleet.drain();

  const d1 = classroomSnapshot(fleet.devices.get('d1'));
  const phone = classroomSnapshot(fleet.devices.get('d3'));

  return {
    ok: true,
    engine: 'phase1+phase2-cpp20',
    sim_time_s: Number((fleet.now / 1e6).toFixed(2)),
    laptop: d1,
    phone: phone,
    tablet: classroomSnapshot(fleet.devices.get("d2")),
    network: (wantFocus === "d3" ? phone : d1).network_summary,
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
