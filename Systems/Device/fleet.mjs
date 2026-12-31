import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { Device } from './device.mjs';
import { requireThat as check } from './catalog.mjs';

export class Phase1 {
  constructor(path,options={}) {
    this.init=options;
    this.child = spawn(path, [], { windowsHide: true, stdio: ['pipe', 'pipe', 'inherit'] });
    this.lines = createInterface({ input: this.child.stdout })[Symbol.asyncIterator]();
    this.child.on('error', (e) => {
      this.error = e;
    });
  }
  async exchange(until, commands) {
    check(!this.error && !this.child.stdin.destroyed, 'bridge');
    this.child.stdin.write(JSON.stringify({ until, commands,...this.init }) + '\n');
    this.init=null;
    const { value } = await this.lines.next();
    check(value, 'bridge_exit');
    const reply = JSON.parse(value);
    check(Array.isArray(reply), reply.error);
    return reply;
  }
  async report(){
    this.child.stdin.write('{"report":true}\n')
    return JSON.parse((await this.lines.next()).value)
  }
  close() {
    this.child.stdin.end();
  }
}

export class Fleet {
  constructor(adapter, ids = ['air', 'folio', 'pocket']) {
    this.adapter = adapter;
    this.now = 0;
    this.paused = false;
    this.focus = 'd1';
    this.devices = new Map(ids.map((m, i) => ['d' + (i + 1), new Device('d' + (i + 1), m)]));
    this.seen = new Set();
    this.seq = 0;
    this.log = [];
    this.collect('init');
  }
  submit({ command_id, at_us, actor_id, type, payload }) {
    try {
      check(
        typeof command_id === 'string' &&
          command_id &&
          typeof actor_id === 'string' &&
          actor_id &&
          payload &&
          typeof payload === 'object' &&
          !Array.isArray(payload),
        'command',
      );
      check(at_us === this.now, 'time');
      check(!this.seen.has(command_id), 'duplicate');
      check(!this.paused, 'paused');
      const d = this.devices.get(payload.device_id);
      check(d, 'device');
      if (type === 'SelectDevice') this.focus = d.id;
      else {
        check(payload.source !== 'school', 'protected_source');
        d.action(type, payload);
      }
      this.seen.add(command_id);
      this.collect(command_id);
      return { accepted: true, reason_code: 'OK' };
    } catch (e) {
      return { accepted: false, reason_code: e.message };
    }
  }
  collect(cause = 'tick') {
    this.school?.sync(cause);
    const batch = [...this.devices.values()].flatMap((d) => d.events.splice(0));
    for (const e of batch.sort((a, b) => a.at_us - b.at_us)) {
      const n = ++this.seq;
      this.log.push({ ...e, event_id: n, sequence: n, cause_id: cause, schema_version: 1 });
    }
  }
  drain() {
    return this.log.splice(0);
  }
  async exchange(until, commands) {
    const events = await this.adapter.exchange(until, commands);
    for (const e of events) {
      const d = this.devices.get(e.entity_id);
      if (d) {
        d.tick(e.at_us, true);
        d.receive(e);
        this.school?.receive(e);
      }
      if (e.type === 'CommandFinished' && !e.payload.accepted) {
        for (const device of this.devices.values()) device.receive(e);
      }
    }
    for (const d of this.devices.values()) d.tick(until, true);
    this.now = until;
    this.collect();
    return events;
  }
  async advance(until, external = []) {
    check(Number.isSafeInteger(until) && until >= this.now, 'time');
    if (this.paused) return [];
    if (this.school) check(!external.some(c=>c.type==='SelectNetworkPath'), 'protected_path');
    const result = [];
    do {
      const next = Math.min(until, this.now + 50000, this.school?.deadline() ?? Infinity);
      for (let pass = 0; pass < 6; pass++) {
        const commands = [...external];
        external = [];
        for (const d of this.devices.values())
          for (const c of d.out.splice(0)) commands.push({ ...c, at_us: this.now });
        if (commands.length===0 && (pass || this.now>0)) break;
        check(pass < 5, 'feedback_loop');
        result.push(...(await this.exchange(this.now, commands)));
        for (const d of this.devices.values()) d.settle();
        this.collect();
      }
      if (next > this.now) result.push(...(await this.exchange(next, [])));
      else break;
    } while (true);
    this.collect();
    return result;
  }
  snapshot() {
    return [...this.devices.values()].map((d) => d.snapshot());
  }
}
