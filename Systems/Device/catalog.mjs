import { readFileSync } from 'node:fs';
const read = (file) =>
  JSON.parse(readFileSync(new URL('../../Data/' + file + '.json', import.meta.url)));
const schema = read('Devices/model.schema');
export const defaults = read('Devices/defaults'),
  profiles = read('Apps/profiles');
export function requireThat(ok, reason) {
  if (!ok) throw Error(reason);
}

// Only the JSON Schema keywords used by model.schema.json.
function validate(s, v, path) {
  const fail = () => {
    throw Error('invalid ' + path);
  };
  if (s.enum && !s.enum.includes(v)) fail();
  switch (s.type) {
    case 'object':
      if (
        !v ||
        typeof v !== 'object' ||
        Array.isArray(v) ||
        s.required.some((k) => !Object.hasOwn(v, k))
      )
        fail();
      for (const [k, value] of Object.entries(v)) {
        if (!Object.hasOwn(s.properties, k)) fail();
        validate(s.properties[k], value, path + '.' + k);
      }
      break;
    case 'array':
      if (!Array.isArray(v)) fail();
      v.forEach((x) => validate(s.items, x, path));
      break;
    case 'string':
      if (
        typeof v !== 'string' ||
        v.length < s.minLength ||
        (s.pattern && !new RegExp(s.pattern).test(v))
      )
        fail();
      break;
    case 'boolean':
      if (typeof v !== 'boolean') fail();
      break;
    case 'integer':
    case 'number':
      if (
        !Number.isFinite(v) ||
        v < s.minimum ||
        v <= s.exclusiveMinimum ||
        (s.type === 'integer' && !Number.isSafeInteger(v))
      )
        fail();
  }
}
export function catalog(rows) {
  const map = new Map();
  for (const m of rows) {
    validate(schema, m, 'model');
    requireThat(!map.has(m.model_id), 'duplicate');
    requireThat(!Object.keys(m.tuning).some(k => Object.hasOwn(m.specs,k)), 'tuning overrides specs');
    const fields = m.sources.flatMap((s) => s.fields);
    requireThat(
      fields.every((k) => Object.hasOwn(m.specs, k)) &&
        Object.keys(m.specs).every((k) => fields.includes(k)),
      'source',
    );
    map.set(m.model_id, m);
  }
  return map;
}
export const models = catalog(read('Devices/models'));
export function hardware(id, overrides = {}) {
  const m = models.get(id);
  requireThat(m, 'model');
  const p = { ...defaults, ...m.specs, ...m.tuning, ...overrides };
  for (const k of [
    ...Object.keys(defaults),
    ...Object.keys(m.tuning).filter((k) => typeof m.tuning[k] === 'number'),
  ])
    requireThat(Number.isFinite(p[k]) && p[k] >= 0, 'range:' + k);
  requireThat(
    p.cooling_w_per_k > 0 &&
      p.thermal_mass_j_per_k > 0 &&
      p.ram_gb > 0 &&
      p.efficiency <= 1 &&
      p.throttle <= 1 &&
      p.low_power_scale <= 1 &&
      p.low_power_fraction <= 1 &&
      p.resume_charge_fraction <= 1 &&
      p.hot_c > p.recover_c &&
      p.traffic_us > 0,
    'limits',
  );
  return p;
}
const appSchema = read('Apps/profile.schema');
const known = new Set();
for (const a of profiles) {
  validate(appSchema, a, 'app');
  requireThat(a.app_id && !known.has(a.app_id) && (!a.requires_network || a.profile), 'app_id');
  known.add(a.app_id);
  for (const k of Object.keys(a.peak_workload))
    requireThat(a.peak_workload[k] >= a.baseline_workload[k], 'workload');
}
