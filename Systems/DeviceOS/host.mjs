import { Fleet, Phase1 } from '../Device/fleet.mjs';
import { profiles, requireThat as check } from '../Device/catalog.mjs';
import { create, input, tick, games } from './games.mjs';
import { room } from './load.mjs';
const registry = new Map(profiles.map((p) => [p.app_id, p]));
const clamp = (v, l, h) => Math.max(l, Math.min(v, h));
export function compatible(p, d, size, mode = 'full', inputMode = 'pointer') {
  check(p && [...games, 'notes', 'compute', 'relay'].includes(p.entrypoint), 'entrypoint');
  check(
    p.supported_device_types.includes(d.model.device_type) &&
      p.supported_orientations.includes(d.orientation),
    'unsupported',
  );
  check(p.input_modes.includes(inputMode) && p.supported_window_modes.includes(mode), 'mode');
  check(
    size.every((x, i) => x >= p.min_viewport[i]),
    'size',
  );
  check(d.p.performance_index >= p.min_performance, 'hardware');
}
class Shell {
  constructor(d) {
    this.kind = d.model.device_type;
    this.pixels = [d.p.width_px || 1600, d.p.height_px || 1200];
    this.windows = {};
    this.saves = new Map();
    this.split = 0.5;
    this.recent = false;
    this.z = 0;
    this.layout(d);
  }
  layout(d) {
    let [x, y] = this.pixels;
    if (x > y !== (d.orientation === 'landscape')) [x, y] = [y, x];
    const dpi = { Laptop: 2.28, Tablet: 2.8, Smartphone: 3 }[this.kind];
    const [w, h] = (this.size = [Math.round(x / dpi), Math.round(y / dpi)]),
      H = h - 104;
    const vertical = this.kind === 'Tablet' && h > w;
    if (d.fore.length < 2) this.pair = null;
    for (const [id, a] of d.running) {
      let win = this.windows[id];
      if (!win) {
        const [dw, dh] = a.profile.default_viewport;
        const width = Math.min(w, dw),
          height = Math.min(H, dh);
        this.windows[id] = win = {
          viewport_id: a.instance_id,
          z_order: ++this.z,
          normal: [
            Math.min(w - width, 40 + (this.z % 4) * 58),
            Math.min(h - 62 - height, 70 + (this.z % 3) * 32),
            width,
            height,
          ],
          base: this.kind === 'Laptop' ? 'float' : 'full',
        };
      }
      win.visible = d.fore.includes(id);
      win.focused = d.fore[0] === id;
      win.mode = win.visible && this.pair ? 'split' : win.base;
      if (win.mode === 'split') {
        const first = this.pair[0] === id,
          cut = Math.round((vertical ? H : w) * this.split);
        win.rect = vertical
          ? [0, 42 + (first ? 0 : cut + 4), w, first ? cut - 4 : H - cut - 4]
          : [first ? 0 : cut + 4, 42, first ? cut - 4 : w - cut - 4, H];
      } else win.rect = win.base === 'full' ? [0, 42, w, H] : win.normal;
    }
  }
}
export class Host {
  constructor(exe, seed = 42, scene = room(), models = ['air', 'mini', 'pocket']) {
    this.bridge = new Phase1(exe, { seed, scene });
    this.seed = seed;
    this.f = new Fleet(this.bridge, models);
    this.shell = new Map();
    this.cores = new Map();
    this.events = [];
    this.serial = 0;
    this.sequence = 0;
    this.cables = scene.cables;
    this.ports = scene.ports;
    this.connections = {};
    for (const d of this.f.devices.values()) {
      this.shell.set(d.id, new Shell(d));
      const name = Object.keys(scene.ports).find((k) => scene.ports[k].owner === d.id);
      this.connections[d.id] = {
        name,
        cable: Object.keys(scene.cables).find((k) => scene.cables[k].endpoints[1] === name),
      };
    }
  }
  close() {
    this.bridge.close();
  }
  listApps(id) {
    const d = this.f.devices.get(id),
      s = this.shell.get(id);
    return profiles
      .filter((p) => {
        try {
          compatible(p, d, s.size);
          return p.app_id !== 'compute';
        } catch {
          return false;
        }
      })
      .map((p) => ({ id: p.app_id, name: p.name }));
  }
  sync(d) {
    const sh = this.shell.get(d.id);
    for (const [id, w] of Object.entries(sh.windows))
      if (!d.running.has(id)) {
        const state = this.cores.get(w.viewport_id);
        if (state && registry.get(id).persistence_policy === 'session')
          sh.saves.set(id, JSON.stringify(state));
        this.cores.delete(w.viewport_id);
        delete sh.windows[id];
      }
    for (const [id, a] of d.running)
      if (!this.cores.has(a.instance_id)) {
        let seed = this.seed;
        for (const c of a.instance_id + id)
          seed = Math.imul(seed ^ c.charCodeAt(0), 16777619) >>> 0;
        this.cores.set(
          a.instance_id,
          sh.saves.has(id) ? JSON.parse(sh.saves.get(id)) : create(a.profile.entrypoint, seed),
        );
      }
    sh.layout(d);
    for (const [app, a] of d.running) {
      if (a.profile.category !== 'game') continue;
      const enabled = this.cores.get(a.instance_id).phase === 'playing';
      if (d.active && a.playing !== enabled) {
        const r = this.f.submit({
          type: 'SetActivity',
          actor_id: 'host',
          command_id: 'activity/' + ++this.serial,
          at_us: this.f.now,
          payload: { device_id: d.id, app_id: app, enabled },
        });
        check(r.accepted, r.reason_code);
      }
    }
  }
  act(id, op, app, arg) {
    try {
      const d = this.f.devices.get(id),
        s = this.shell.get(id);
      check(d, 'device');
      check(!arg || typeof arg !== 'object' ||
        (!Object.hasOwn(arg,'device_id') && !Object.hasOwn(arg,'app_id')), 'identity');
      const a = d.running.get(app),
        w = s.windows[app];
      const cmd = (type, extra = {}) => {
        const r = this.f.submit({
          type,
          actor_id: 'player',
          command_id: 'shell/' + ++this.serial,
          at_us: this.f.now,
          payload: { ...extra, device_id: id, app_id: app },
        });
        check(r.accepted, r.reason_code);
      };
      if (
        [
          'PowerOn',
          'PowerOff',
          'Sleep',
          'Wake',
          'HideDevice',
          'RevealDevice',
          'ApplyDeviceCondition',
          'RestoreDeviceCondition',
          'SetWireless',
          'SelectDevice',
        ].includes(op)
      )
        cmd(op, arg);
      else {
        check(d.active && !d.hidden, 'blocked');
        if (op === 'open' || op === 'focus') {
          compatible(registry.get(app), d, s.size);
          if (!a) {
            check(op === 'open', 'closed');
            cmd('LaunchApp');
          } else if (op === 'focus' && w.visible && d.fore.length === 2)
            cmd('SetWindows', { app_ids: [app, ...d.fore.filter((k) => k !== app)] });
          else cmd('FocusApp');
          if (w) w.z_order = ++s.z;
        } else if (op === 'home' || op === 'recent') cmd('ShowHome');
        else if (op === 'rotate') {
          check(s.kind === 'Tablet', 'orientation');
          cmd('SetOrientation', { value: d.orientation === 'portrait' ? 'landscape' : 'portrait' });
          s.split = 0.5;
        } else {
          check(a && w, 'closed');
          if (op === 'split') {
            check(app !== arg && d.running.has(arg) && d.canSplit, 'split');
            for (const k of [app, arg]) compatible(registry.get(k), d, s.size, 'split');
            cmd('SplitView', { other: arg });
            s.pair = [app, arg];
            s.split = 0.5;
          } else if (op === 'divider') {
            check(s.pair && Number.isFinite(arg), 'divider');
            const [x, y] = s.size,
              vertical = s.kind === 'Tablet' && y > x,
              span = vertical ? y - 104 : x;
            const min = s.pair.map(
              (k) => (registry.get(k).min_viewport[vertical ? 1 : 0] + 4) / span,
            );
            check(min[0] + min[1] <= 1, 'size');
            s.split = clamp(arg, Math.max(0.3, min[0]), Math.min(0.7, 1 - min[1]));
          } else if (op === 'rect') {
            check(
              w.mode === 'float' &&
                w.visible &&
                s.kind === 'Laptop' &&
                arg?.length === 4 &&
                arg.every(Number.isFinite),
              'rect',
            );
            const [W, H] = s.size,
              [mw, mh] = a.profile.min_viewport;
            const width = clamp(arg[2], mw, W),
              height = clamp(arg[3], mh, H - 104);
            w.normal = [
              clamp(arg[0], 0, W - width),
              clamp(arg[1], 42, H - 62 - height),
              width,
              height,
            ];
          } else if (op === 'float' || op === 'full') {
            check(s.kind === 'Laptop', 'mode');
            const others = [...d.running.keys()].filter((k) => k !== app);
            if (op === 'float' && others.length)
              cmd('SetWindows', { app_ids: [app, others.at(-1)] });
            else cmd('FocusApp');
            s.pair = null;
            w.base = op;
            w.z_order = ++s.z;
          } else if (op === 'input') {
            check(w.focused && !a.suspended_reason && arg?.instance === a.instance_id, 'instance');
            this.mutate(a, (core) => input(core, arg.key), 'input/' + ++this.serial);
          } else if (op === 'network') cmd('SetOnline', { enabled: !a.online });
          else {
            const type = {
              pause: 'Pause',
              resume: 'Resume',
              min: 'MinimizeApp',
              close: 'CloseApp',
            }[op];
            check(type, 'op');
            cmd(type);
          }
        }
      }
      s.recent = op === 'recent';
      this.sync(d);
      return { accepted: true, reason_code: 'OK' };
    } catch (e) {
      return { accepted: false, reason_code: e.message };
    }
  }
  mutate(a, fn, cause) {
    const core = this.cores.get(a.instance_id),
      score = core.score,
      phase = core.phase,
      round = core.round;
    fn(core);
    if (phase !== 'playing' || round !== core.round) return;
    for (const type of [
      ...(score !== core.score ? ['Score'] : []),
      ...(phase !== core.phase ? ['GameOver'] : []),
    ]) {
      this.record('game', {
        at_us: this.f.now,
        type,
        entity_id: a.instance_id,
        cause_id: cause,
        payload: { score: core.score, round: core.round },
      });
    }
  }
  record(source, e) {
    const sequence = ++this.sequence;
    this.events.push({
      ...e,
      source,
      source_sequence: e.sequence ?? sequence,
      sequence,
      event_id: sequence,
      schema_version: 1,
    });
  }
  drain() {
    return this.events.splice(0);
  }
  async step(dt = 50000, external = []) {
    check(Number.isSafeInteger(dt) && dt >= 0 && dt <= 50000, 'step');
    const es = await this.f.advance(this.f.now + dt, external);
    const all = [...es.map((e) => ['sim', e]), ...this.f.drain().map((e) => ['device', e])];
    for (const [src, e] of all.sort((a, b) => a[1].at_us - b[1].at_us)) {
      this.record(src, e);
      if (e.type === 'CableRemoved') delete this.cables[e.entity_id];
      if (['CableConnected', 'CableDisconnected', 'CableRouteChanged'].includes(e.type))
        this.cables[e.entity_id] = e.payload;
      if (e.type === 'RequestFinished' && e.payload.ok) {
        const a = this.f.devices.get(e.entity_id)?.running.get('star');
        if (a?.online && a.lastRequest === e.cause_id) this.cores.get(a.instance_id).shield = 1;
      }
    }
    if (this.ispDown && this.f.now >= this.checkAt) await this.pollISP();
    for (const d of this.f.devices.values()) {
      this.sync(d);
      for (const a of d.running.values())
        if (!a.suspended_reason && !d.hidden) {
          const core = this.cores.get(a.instance_id),
            prev = core.phase;
          this.mutate(a, (c) => tick(c, dt * Math.min(1, a.budget / 45)), 'tick/' + this.f.now);
          if (prev !== core.phase) this.sync(d);
        }
    }
  }
  async pollISP() {
    const r = await this.bridge.report();
    this.ispDown = !r.net.nodes.find((n) => n.id === 2).up;
    this.checkAt = this.f.now + 100000;
  }
  async external(id, op) {
    const port = this.connections[id];
    let type, payload;
    if (op === 'plug') {
      const attached = this.cables[port.cable]?.endpoints?.[1] != null;
      type = attached ? 'DisconnectPort' : 'ConnectPort';
      payload = { cable_id: port.cable, end: 1, port_id: port.name };
    } else {
      check(['isp', 'ap'].includes(op), 'op');
      type = 'Fault';
      payload = { node: op === 'isp' ? 2 : 10, duration_us: 8000000 };
    }
    const cid = 'world/' + ++this.serial;
    await this.step(0, [{ command_id: cid, actor_id: 'world', at_us: this.f.now, type, payload }]);
    const result = this.events.find((e) => e.type === 'CommandFinished' && e.cause_id === cid);
    check(result?.payload.accepted, result?.payload.reason_code || 'external');
    if (op === 'isp') await this.pollISP();
  }
  screenView(id) {
    const view=this.view(id);
    for (const app of view.applications)
      view.cores[app.app_id].viewport_id=app.instance_id;
    return view;
  }
  view(id) {
    const d = this.f.devices.get(id),
      sh = this.shell.get(id),
      s = d.snapshot();
    return {
      ...s,
      kind: sh.kind,
      size: [...sh.size],
      pixels: [...sh.pixels],
      windows: structuredClone(sh.windows),
      recent: sh.recent,
      apps: this.listApps(id),
      split: sh.pair?.slice() ?? null,
      attached: this.cables[this.connections[id].cable]?.endpoints?.[1] != null,
      network: !d.enabled
        ? 'RADIO OFF'
        : !d.connected
          ? 'NO AP'
          : this.ispDown
            ? 'ISP DOWN'
            : s.applications.some((a) => a.result === 'timeout')
              ? 'TIMEOUT'
              : 'AP LINK',
      cores: Object.fromEntries(
        s.applications.map((a) => [a.app_id, structuredClone(this.cores.get(a.instance_id))]),
      ),
    };
  }
}
