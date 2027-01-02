import {binding} from './bindings.mjs';
const desktops = {
  air: {family:'mac', title:'MacBook Air', chip:'Apple M2', cpu:8, gpu:8},
  mbp14: {family:'mac', title:'MacBook Pro', chip:'Apple M4', cpu:10, gpu:10},
};

// Both transports publish the same units. Only Fleet owns device physics.
export function classroomSnapshot(device, snapshot = device.snapshot()) {
  const powered = ['awake', 'booting'].includes(snapshot.power_state);
  const connected = powered && snapshot.connection_state === 'connected' &&
    snapshot.network !== 'ISP DOWN' && snapshot.network_enabled;
  const sample = connected ? snapshot.network_summary : {};
  return {
    ...snapshot,
    ...binding(device,snapshot),
    desktop: desktops[device.model.model_id] && {
      ...desktops[device.model.model_id], model_id:device.model.model_id, diagonal:device.p.diagonal_in,
      ram:device.p.ram_gb, width_mm:device.p.width_mm, depth_mm:device.p.depth_mm,
    },
    capacity_wh: device.p.capacity_wh,
    model_name: device.model.model_name,
    powered,
    throttled: snapshot.thermal_state === 'throttled',
    network_summary: {
      ...sample, connected,
      rtt_ms: sample.rtt_us == null ? null : sample.rtt_us / 1000,
      loss_rate: sample.loss ?? null,
    },
  };
}

export function configureLaptop(fleet, upgrades = {}) {
  const d = fleet.devices.get('d1');
  const percent = d.percent;
  d.p = {...d.p,
    capacity_wh: d.p.capacity_wh + 18 * (upgrades.power_bank || 0),
    cooling_w_per_k: d.p.cooling_w_per_k * (1 + .35 * (upgrades.cooling_pad || 0)),
  };
  d.wh = d.p.capacity_wh * percent / 100;
}

export class ClassroomWifi {
  sequence = 0;
  async update(fleet, profile, submit) {
    if (!profile || (this.last?.delay_us === profile.delay_us &&
                     this.last?.loss_ppm === profile.loss_ppm)) return;
    const id = 'wifi/' + ++this.sequence;
    const events = await submit([{command_id:id, at_us:fleet.now, actor_id:'world',
      type:'SetWifiProfile', payload:profile}]);
    if (!events.some(e => e.type === 'CommandFinished' && e.cause_id === id && e.payload.accepted))
      throw Error('SetWifiProfile rejected. Rebuild device-bridge.');
    this.last = profile;
  }
}
