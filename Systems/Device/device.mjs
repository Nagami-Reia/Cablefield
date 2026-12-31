import { hardware, models, profiles, requireThat as check } from './catalog.mjs';
const apps = new Map(profiles.map((p) => [p.app_id, p]));
const clamp = (x, hi = 1) => Math.max(0, Math.min(x, hi));
const fields = ['cpu', 'gpu', 'memory_gb', 'storage_mbps'];
const zero = () => ({ cpu: 0, gpu: 0, memory_gb: 0, storage_mbps: 0 });

export class Device {
  constructor(id, model, owner = 'player', options = {}) {
    check(id && owner, 'identity');
    this.id = id;
    this.model = models.get(model);
    this.owner = owner;
    const p = (this.p = hardware(model, options));
    this.now = 0;
    this.power = 'off';
    this.wh = p.capacity_wh * 0.65;
    this.supply = 0;
    this.temp = p.ambient_c;
    this.thermal = 'cool';
    this.brightness = 0.65;
    this.hidden = false;
    this.orientation = this.model.device_type === 'Laptop' ? 'landscape' : 'portrait';
    this.damage = false;
    this.seized = false;
    this.custodyLocks = new Set();
    this.mobileWatts = 0;
    this.mobileBurst = 0;
    this.mobileUntil = 0;
    this.radio = true;
    this.connected = false;
    this.summary = {};
    this.fore = [];
    this.running = new Map();
    this.serial = 0;
    this.events = [];
    this.out = [];
    this.lastPercent = Math.floor(this.percent);
    this.wantsCharge = p.capacity_wh > 0;
    this.low = false;
    this.refresh();
  }
  get percent() {
    return this.p.capacity_wh ? (100 * this.wh) / this.p.capacity_wh : 0;
  }
  get awake() {
    return this.power === 'awake';
  }
  get active() {
    return this.awake && !this.seized && !this.damage;
  }
  get online() {
    return this.awake && this.radio && !this.damage && (!this.seized || !this.p.disable_seized);
  }
  get canSplit() {
    return this.p.split && (this.p.width_mm ?? 0) >= this.p.min_split_mm;
  }
  emit(type, payload = {}) {
    this.events.push({ at_us: this.now, entity_id: this.id, type, payload });
  }
  send(type, payload) {
    const command_id = this.id + ':' + ++this.serial;
    this.out.push({
      command_id,
      at_us: this.now,
      actor_id: this.id,
      type,
      payload: { device_id: this.id, ...payload },
    });
    return command_id;
  }
  result(a, status) {
    if (status !== a.result) this.emit('AppStateChanged', { instance_id: a.instance_id, status });
    a.result = status;
  }
  cancel(a) {
    a.request = null;
    if (a.online) this.result(a, 'unavailable');
  }
  transition(state, reason) {
    this.power = state;
    if (state === 'booting' || state === 'shutdown')
      this.until = this.now + (state === 'booting' ? this.p.boot_us : this.p.shutdown_us);
    if (state === 'shutdown' || state === 'off') {
      for (const a of this.running.values())
        this.emit('AppStateChanged', { instance_id: a.instance_id, status: 'stopped' });
      this.running.clear();
      this.fore = [];
    }
    this.emit('DeviceVisibilityChanged', this.visibility());
    this.emit(
      state === 'awake'
        ? 'DevicePoweredOn'
        : state === 'off'
          ? 'DevicePoweredOff'
          : 'PowerStateChanged',
      { state, reason },
    );
  }
  action(type, p = {}) {
    const id = p.app_id,
      a = this.running.get(id),
      profile = apps.get(id);
    const flag = () => {
      check(typeof p.enabled === 'boolean', 'boolean');
      return p.enabled;
    };
    if (!['ApplyDeviceCondition', 'RestoreDeviceCondition', 'PowerOff'].includes(type))
      check(!this.seized && !this.damage, 'restricted');
    switch (type) {
      case 'PowerOn':
        check(this.power === 'off', 'state');
        check(this.wh > this.p.cutoff_wh || this.supply > 0, 'empty');
        this.transition('booting');
        break;
      case 'PowerOff':
        check(['booting', 'awake', 'sleep'].includes(this.power), 'state');
        this.transition('shutdown');
        break;
      case 'Sleep':
        check(this.awake, 'state');
        this.transition('sleep');
        break;
      case 'Wake':
        check(this.power === 'sleep', 'state');
        this.transition('awake', 'wake');
        break;
      case 'ApplyDeviceCondition':
      case 'RestoreDeviceCondition':
        check(['damage', 'seized'].includes(p.condition), 'condition');
        if (p.condition === 'seized') {
          const source = p.source ?? 'legacy';
          if (type === 'ApplyDeviceCondition') this.custodyLocks.add(source);
          else this.custodyLocks.delete(source);
          this.seized = this.custodyLocks.size > 0;
        } else this.damage = type === 'ApplyDeviceCondition';
        this.emit('DeviceConditionChanged', { condition: p.condition, enabled: this[p.condition] });
        break;
      case 'HideDevice':
      case 'RevealDevice':
        this.hidden = type === 'HideDevice';
        break;
      case 'SetBrightness':
        check(Number.isFinite(p.value) && p.value >= 0 && p.value <= 1, 'brightness');
        this.brightness = p.value;
        break;
      case 'SetOrientation':
        check(['portrait', 'landscape'].includes(p.value), 'orientation');
        this.orientation = p.value;
        break;
      case 'SetWireless':
        this.radio = flag();
        break;
      case 'ShowHome':
        check(this.active,'inactive');this.fore=[];break;
      case 'SetWindows':{
        const ids=p.app_ids
        check(this.active && Array.isArray(ids)&&ids.length>0&&ids.length<=2&&new Set(ids).size===ids.length&&ids.every(k=>this.running.has(k)),'layout')
        check(ids.length===1||this.canSplit&&ids.every(k=>apps.get(k).split_view_supported),'split')
        this.fore=[...ids];break
      }
      default: {
        check(this.active, 'inactive');
        check(profile && profile.supported_device_types.includes(this.model.device_type), 'app');
        switch (type) {
          case 'Open':
          case 'Start':
          case 'LaunchApp':
            check(!a, 'already_open');
            check(this.performance >= profile.min_performance, 'performance');
            this.running.set(id, {
              profile,online:profile.requires_network,
              device_id: this.id,
              instance_id: this.id + '/' + ++this.serial,
              paused: false,
              next: this.now,
              result: profile.requires_network ? 'idle' : 'local',
            });
            this.fore = [id];
            break;
          case 'SplitView': {
            const other = this.running.get(p.other);
            check(
              this.canSplit &&
                a &&
                other &&
                a !== other &&
                a.profile.split_view_supported &&
                other.profile.split_view_supported,
              'split',
            );
            this.fore = [id, p.other];
            break;
          }
          case 'SetActivity':
            check(a&&profile.category==='game','activity');a.playing=flag();break;
          case 'MinimizeApp':
            check(a,'closed');this.fore=this.fore.filter(k=>k!==id);break
          case 'SetOnline':
            check(a&&profile.network_profile,'network');a.online=flag()
            if(!a.online){a.request=null;this.result(a,'local')}
            else a.next=this.now
            break
          case 'FocusApp':
            check(a, 'closed');
            this.fore = [id];
            break;
          case 'Pause':
          case 'Resume':
            check(a && a.paused === (type === 'Resume'), 'state');
            a.paused = !a.paused;
            if (a.paused) this.cancel(a);
            break;
          case 'Stop':
          case 'CloseApp':
            check(a, 'closed');
            this.running.delete(id);
            this.fore = this.fore.filter((x) => x !== id);
            if (!this.fore.length && this.running.size)
              this.fore = [this.running.keys().next().value];
            break;
          default:
            throw Error('type');
        }
        this.emit('AppStateChanged', { app_id: id, action: type });
      }
    }
    this.refresh();
    if (!['PowerOn', 'PowerOff', 'Sleep', 'Wake'].includes(type))
      this.emit('DeviceVisibilityChanged', this.visibility());
  }
  refresh() {
    const p = this.p,
      w = (this.work = zero());
    for (const [id, a] of this.running) {
      const front = this.fore.includes(id);
      a.window_state = front ? (this.fore.length === 2 ? 'split' : 'focused') : 'background';
      a.suspended_reason = (!front && a.profile.background_policy==='pause')?'background':a.paused
        ? 'paused'
        : this.seized
          ? 'seized'
          : this.damage
            ? 'damage'
            : !this.awake
              ? this.power
              : null;
      a.lifecycle = a.suspended_reason ? 'paused' : 'running';
      a.current_workload = zero();
      if (!a.suspended_reason)
        for (const k of fields) {
          const val = front && a.playing!==false
            ? a.profile.peak_workload[k] * (this.fore.length === 2 ? p.split_factor : 1)
            : a.profile.baseline_workload[k] * p.background;
          w[k] += val;
          a.current_workload[k] = val;
        }
    }
    const scale =
      (this.thermal === 'throttled' ? p.throttle : 1) * (this.low ? p.low_power_scale : 1);
    const cpu = clamp(w.cpu),
      gpu = clamp(w.gpu);
    const screen = this.hidden || this.seized ? 0 : this.brightness;
    this.watts = this.awake
      ? p.idle_w + p.screen_w * screen + scale * (cpu * p.cpu_peak_w + gpu * p.gpu_peak_w)
      : p[this.power === 'booting' ? 'boot_w' : this.power + '_w'];
    if (this.awake) this.watts += this.mobileWatts + (this.now < this.mobileUntil ? this.mobileBurst : 0);
    const ratio = Math.min(1, 1 / Math.max(1, w.cpu, w.gpu, w.memory_gb / p.ram_gb));
    const perf = this.active ? p.performance_index * scale * ratio : 0;
    if (this.performance !== perf) this.emit('PerformanceChanged', { performance: perf });
    this.performance = perf;
    let total = 0;
    for (const a of this.running.values()) {
      const q = a.current_workload;
      a.weight = q.cpu + q.gpu + q.memory_gb / p.ram_gb;
      total += a.weight;
    }
    for (const a of this.running.values()) a.budget = total ? (perf * a.weight) / total : 0;
    const demand = this.watts + (this.wantsCharge ? p.max_charge_w : 0);
    if (this.demand !== demand) {
      this.demand = demand;
      this.send('SetPowerDemand', { watts: demand });
    }
    if (this.enabled !== this.online) {
      this.enabled = this.online;
      this.send('SetClientEnabled', { enabled: this.enabled });
      if (!this.enabled) for (const a of this.running.values()) this.cancel(a);
    }
  }
  receive(e) {
    const p = e.payload;
    if (e.type === 'SupplyChanged') {
      check(Number.isFinite(p.delivered_w) && p.delivered_w >= 0, 'supply');
      this.supply = p.available ? p.delivered_w : 0;
      this.supplyReason = p.reason;
    }
    if (e.type === 'ConnectionChanged') {
      this.connected = p.connected;
      if (!this.connected) for (const a of this.running.values()) this.cancel(a);
    }
    if (e.type === 'NetworkSample') this.summary = { ...p, at_us: e.at_us };
    if (e.type === 'RequestFinished' || (e.type === 'CommandFinished' && !p.accepted))
      for (const a of this.running.values())
        if (a.request === e.cause_id) {
          a.request = null;
          a.lastRequest=e.cause_id; a.response_us = e.at_us - a.sent;
          this.result(
            a,
            p.ok
              ? 'success'
              : p.reason === 'cancelled' || e.type === 'CommandFinished'
                ? 'unavailable'
                : 'timeout',
          );
        }
  }
  settle() {
    const p = this.p;
    if (this.power !== 'off' && this.wh <= p.cutoff_wh && this.supply + 1e-9 < this.watts) {
      this.transition('off', 'insufficient_power');
      this.refresh();
    }
    for (const a of this.running.values())
      if (a.online && !a.suspended_reason) {
        if (!this.enabled || !this.connected) {
          this.cancel(a);
          continue;
        }
        if (a.request && this.now - a.sent >= p.timeout_us) {
          a.request = null;
          this.result(a, 'timeout');
        }
        if (!a.request && this.now >= a.next) {
          a.request = this.send('RequestTraffic', {
            app_instance_id: a.instance_id,
            profile: a.profile.profile,
          });
          a.sent = this.now;
          a.next = this.now + p.traffic_us;
          this.result(a, 'pending');
        }
      }
  }
  tick(until, deferDemand = false) {
    check(Number.isSafeInteger(until) && until >= this.now, 'time');
    const p = this.p;
    while (this.now < until) {
      const changing = this.power === 'booting' || this.power === 'shutdown';
      const end = Math.min(until, this.now + 50000, this.mobileUntil > this.now ? this.mobileUntil : Infinity, changing ? this.until : Infinity);
      const dt = (end - this.now) / 1e6;
      const surplus = this.supply - this.watts;
      const input = surplus < 0 ? surplus : Math.min(surplus, p.max_charge_w) * p.efficiency;
      this.wh = clamp(this.wh + (input * dt) / 3600, p.capacity_wh);
      const heat = this.supply + 1e-9 < this.watts && !this.wh ? this.supply : this.watts;
      const eq = p.ambient_c + heat / p.cooling_w_per_k;
      this.temp =
        eq + (this.temp - eq) * Math.exp((-dt * p.cooling_w_per_k) / p.thermal_mass_j_per_k);
      this.now = end;
      if (end === this.mobileUntil) this.refresh();
      const charge =
        p.capacity_wh > 0 &&
        (this.wantsCharge
          ? this.wh < p.capacity_wh
          : this.wh < p.capacity_wh * p.resume_charge_fraction);
      const low = p.capacity_wh > 0 && this.wh < p.capacity_wh * p.low_power_fraction;
      if (charge !== this.wantsCharge || low !== this.low) {
        this.wantsCharge = charge;
        this.low = low;
        this.refresh();
      }
      const band = Math.floor(this.percent);
      if (this.lastPercent !== band) {
        this.lastPercent = band;
        this.emit('BatteryChanged', { battery_wh: this.wh });
      }
      const state =
        this.temp >= p.hot_c || (this.thermal === 'throttled' && this.temp > p.recover_c)
          ? 'throttled'
          : this.temp >= p.warm_c
            ? 'warm'
            : 'cool';
      if (this.thermal !== state) {
        this.thermal = state;
        this.emit('ThermalStateChanged', { state });
        this.refresh();
      }
      if (changing && this.now >= this.until) {
        this.transition(this.power === 'booting' ? 'awake' : 'off');
        this.refresh();
      }
      // Wait for Phase 1 to settle a new demand before deciding a batteryless shutdown.
      const awaiting =
        deferDemand &&
        this.supply > 0 &&
        this.wh <= p.cutoff_wh &&
        this.out.some((c) => c.type === 'SetPowerDemand');
      if (!awaiting) this.settle();
    }
  }
  visibility() {
    return {
      visible: this.awake && !this.hidden && !this.seized,
      brightness: this.brightness,
      orientation: this.orientation,
      foreground: [...this.fore],
    };
  }
  snapshot() {
    const summary = this.now - this.summary.at_us >= this.summary.window_us ? {} : this.summary;
    return {
      instance_id: this.id,
      model_id: this.model.model_id,
      owner_id: this.owner,
      sim_time_us: this.now,
      power_state: this.power,
      battery_wh: this.wh,
      battery_health: 1,
      battery_percent: this.percent,
      charging: this.supply > this.watts && this.wh < this.p.capacity_wh && this.p.max_charge_w > 0,
      external_supply_w: this.supply,
      supply_reason: this.supplyReason,
      consumption_w: this.watts,
      temperature_c: this.temp,
      thermal_state: this.thermal,
      performance: this.performance,
      workload: { ...this.work },
      active_app: this.fore[0] ?? null,
      foreground_apps: [...this.fore],
      visibility: this.visibility(),
      network_enabled: this.enabled,
      connection_state: this.connected && this.enabled ? 'connected' : 'offline',
      network_summary: { ...summary },
      condition: { damage: this.damage, seized: this.seized },
      applications: [...this.running.values()].map(({ profile, ...a }) =>
        structuredClone({ ...a, app_id: profile.app_id }),
      ),
    };
  }
}
