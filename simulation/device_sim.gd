class_name DeviceSim
extends RefCounted

## Dual-device physical simulation (Laptop + Drawer Smartphone).
## Supports direct telemetry sync from the Phase 1/2 C++20 + Fleet engine (Wh conservation & analytic thermal model)
## while retaining a deterministic offline fallback for headless tests.

var active_device: String = "laptop" # "laptop" or "phone"
var is_hidden: bool = false

var laptop_battery: float = 88.0
var laptop_wh: float = 46.29
var laptop_capacity_wh: float = 52.6
var laptop_watts: float = 18.0
var laptop_supply_w: float = 30.0
var laptop_thermal: float = 48.0
var laptop_throttled: bool = false
var laptop_perf: float = 1.0
var laptop_powered: bool = true

var phone_battery: float = 92.0
const PHONE_WH := 13.942
var phone_wh: float = PHONE_WH * 0.92
var phone_capacity_wh: float = PHONE_WH
var phone_watts: float = 4.2
var phone_thermal: float = 31.0
var phone_powered: bool = true

var snapshots: Dictionary = {}
var tablet_selected := false
var phase2_live: bool = false
var phase2_model_name: String = "Aero 13"

var power_bank_level: int = 0
var cooling_pad_level: int = 0


func configure(upgrades: Dictionary, product := {}) -> void:
	power_bank_level = int(upgrades.get("power_bank", 0))
	cooling_pad_level = int(upgrades.get("cooling_pad", 0))
	active_device = "laptop"
	is_hidden = false
	phase2_model_name = product.get("alias","Aero 13")
	laptop_capacity_wh = float(product.get("specs",{}).get("capacity_wh",52.6)) + float(power_bank_level) * 18.0
	laptop_battery = 88.0
	laptop_wh = laptop_capacity_wh * 0.88
	laptop_watts = 18.0
	laptop_supply_w = 30.0
	laptop_thermal = 42.0
	laptop_throttled = false
	laptop_perf = 1.0
	laptop_powered = true
	phone_capacity_wh = PHONE_WH
	phone_battery = 92.0
	phone_wh = phone_capacity_wh * 0.92
	phone_watts = 4.2
	phone_thermal = 31.0
	phone_powered = true
	release_telemetry()
	tablet_selected = false


func release_telemetry() -> void:
	phase2_live = false
	snapshots.clear()


func focused_device() -> String:
	return "tablet" if tablet_selected and active_device == "laptop" else active_device


func set_active_device(dev: String) -> void:
	if dev == "laptop" or dev == "phone":
		active_device = dev


func set_hidden(flag: bool) -> void:
	is_hidden = flag


func get_thermal_ratio() -> float:
	return clampf((laptop_thermal - 24.0) / 56.0, 0.0, 1.0)


func is_laptop_charging(power_supplied: bool) -> bool:
	if phase2_live:
		return power_supplied and snapshots["laptop"].get("charging", false)
	return power_supplied and laptop_battery < 98.0


func is_phone_charging(power_supplied: bool) -> bool:
	if phase2_live:
		return power_supplied and snapshots["phone"].get("charging", false)
	return power_supplied and phone_battery < 98.0


func apply_phase2_snapshot(payload: Dictionary, _power_supplied: bool) -> void:
	for key in ["laptop", "phone", "tablet"]:
		snapshots[key] = payload.get(key, {})
	var lap: Variant = payload.get("laptop", null)
	if lap is Dictionary:
		var ld: Dictionary = lap as Dictionary
		phase2_live = true
		phase2_model_name = String(ld.get("model_name", "Aero 13"))
		laptop_capacity_wh = maxf(1.0, float(ld.get("capacity_wh", 52.6)))
		laptop_wh = clampf(float(ld.get("battery_wh", laptop_wh)), 0.0, laptop_capacity_wh)
		laptop_battery = clampf(float(ld.get("battery_percent", (laptop_wh / laptop_capacity_wh) * 100.0)), 0.0, 100.0)
		laptop_watts = maxf(0.0, float(ld.get("consumption_w", laptop_watts)))
		laptop_supply_w = maxf(0.0, float(ld.get("external_supply_w", 0.0)))
		laptop_thermal = float(ld.get("temperature_c", laptop_thermal))
		laptop_throttled = bool(ld.get("throttled", false))
		var p_idx: float = float(ld.get("performance", 100.0))
		laptop_perf = p_idx / 100.0
		laptop_powered = bool(ld.get("powered", true))

	var ph: Variant = payload.get("phone", null)
	if ph is Dictionary:
		var pd: Dictionary = ph as Dictionary
		phone_capacity_wh = maxf(1.0, float(pd.get("capacity_wh", PHONE_WH)))
		phone_wh = clampf(float(pd.get("battery_wh", phone_wh)), 0.0, phone_capacity_wh)
		phone_battery = clampf(float(pd.get("battery_percent", (phone_wh / phone_capacity_wh) * 100.0)), 0.0, 100.0)
		phone_watts = maxf(0.0, float(pd.get("consumption_w", phone_watts)))
		phone_thermal = float(pd.get("temperature_c", phone_thermal))
		phone_powered = bool(pd.get("powered", true))


func step(dt: float, power_supplied: bool) -> Dictionary:
	if phase2_live:
		return {
			"laptop_battery": laptop_battery,
			"laptop_thermal": laptop_thermal,
			"laptop_perf": laptop_perf,
			"laptop_powered": laptop_powered,
			"phone_battery": phone_battery,
			"phone_powered": phone_powered,
		}

	var drain_mult: float = pow(0.75, float(power_bank_level))
	var cool_mult: float = 1.0 + float(cooling_pad_level) * 0.35

	# Offline fallback aligned with Phase 2 Wh & 65C/54C thermal hysteresis semantics
	if power_supplied:
		var charge_rate: float = 6.2 if active_device == "phone" or is_hidden else 3.4
		laptop_battery = minf(100.0, laptop_battery + charge_rate * dt)
		laptop_supply_w = 45.0
	else:
		var lap_drain: float = (3.4 if (active_device == "laptop" and not is_hidden) else 1.2) * drain_mult
		laptop_battery = maxf(0.0, laptop_battery - lap_drain * dt)
		laptop_supply_w = 0.0
	laptop_wh = laptop_capacity_wh * (laptop_battery / 100.0)
	laptop_watts = 26.5 if (active_device == "laptop" and not is_hidden and laptop_powered) else 6.8

	if active_device == "laptop" and not is_hidden and laptop_powered:
		var heat_rate: float = 3.2 + (1.4 if power_supplied else 0.0)
		var passive_cool: float = 1.35 * cool_mult
		laptop_thermal = clampf(laptop_thermal + (heat_rate - passive_cool) * dt, 24.0, 95.0)
	else:
		var cool_rate: float = 5.4 * cool_mult
		laptop_thermal = clampf(laptop_thermal - cool_rate * dt, 24.0, 95.0)

	if laptop_thermal >= 65.0:
		laptop_throttled = true
	elif laptop_thermal <= 54.0:
		laptop_throttled = false

	laptop_powered = power_supplied or laptop_battery > 0.1
	if not laptop_powered:
		laptop_perf = 0.0
	elif laptop_throttled:
		var over_t: float = clampf((laptop_thermal - 54.0) / 30.0, 0.0, 1.0)
		laptop_perf = lerpf(0.84, 0.45, over_t)
	else:
		laptop_perf = 1.0

	if power_supplied:
		phone_battery = minf(100.0, phone_battery + 5.8 * dt)
	else:
		var phone_drain: float = (1.35 if (active_device == "phone" and not is_hidden) else 0.35) * drain_mult
		phone_battery = maxf(0.0, phone_battery - phone_drain * dt)
	phone_wh = phone_capacity_wh * (phone_battery / 100.0)
	phone_powered = power_supplied or phone_battery > 0.1

	return {
		"laptop_battery": laptop_battery,
		"laptop_thermal": laptop_thermal,
		"laptop_perf": laptop_perf,
		"laptop_powered": laptop_powered,
		"phone_battery": phone_battery,
		"phone_powered": phone_powered,
	}
