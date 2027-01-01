class_name PowerGridSim
extends RefCounted

## Pure simulation of the classroom wall breaker, shared aisle power strip, and load amps.

const BASE_ROOM_LOAD: float = 3.2
const RESET_COOLDOWN_DURATION: float = 4.5

var breaker_cap_amps: float = 15.0
var current_amps: float = 0.0
var load_ratio: float = 0.0
var strip_connected: bool = true
var tripped: bool = false
var reset_cooldown: float = 0.0
var warning: bool = false
var power_supplied: bool = true
var overload_dwell: float = 0.0


func configure(round_cfg: Dictionary, upgrades: Dictionary) -> void:
	var surge_lv: int = int(upgrades.get("surge_strip", 0))
	breaker_cap_amps = float(round_cfg.get("breaker_cap_amps", 15.0)) + float(surge_lv) * 2.0
	current_amps = BASE_ROOM_LOAD
	load_ratio = current_amps / maxf(breaker_cap_amps, 0.1)
	strip_connected = true
	tripped = false
	reset_cooldown = 0.0
	warning = false
	power_supplied = true
	overload_dwell = 0.0


func toggle_strip() -> bool:
	strip_connected = not strip_connected
	_refresh_power_supplied()
	return strip_connected


func unplug_by_teacher() -> void:
	if strip_connected:
		strip_connected = false
		_refresh_power_supplied()


func try_reset_breaker() -> bool:
	if not tripped:
		return false
	if reset_cooldown > 0.0:
		return false
	tripped = false
	overload_dwell = 0.0
	current_amps = BASE_ROOM_LOAD
	load_ratio = current_amps / maxf(breaker_cap_amps, 0.1)
	warning = load_ratio >= 0.85
	_refresh_power_supplied()
	return true


func step(
	dt: float,
	laptop_active: bool,
	laptop_charging: bool,
	phone_charging: bool,
	thermal_ratio: float
) -> Dictionary:
	var amps := BASE_ROOM_LOAD
	if strip_connected:
		amps += 5.4 if laptop_active else 1.4
		if laptop_charging:
			amps += 3.6
		if phone_charging:
			amps += 1.8
		amps += clampf(thermal_ratio, 0.0, 1.0) * 2.1
	return _step_breaker(dt, amps)


# Classroom balance units, not an electrical model of wall voltage.
const WATTS_PER_GAME_AMP := 10.0


func step_metered(dt: float, snapshots: Dictionary) -> Dictionary:
	var watts := 0.0
	if strip_connected:
		for device in snapshots.values():
			watts += maxf(0.0, float(device.get("external_supply_w", 0.0)))
	return _step_breaker(dt, BASE_ROOM_LOAD + watts / WATTS_PER_GAME_AMP)


func _step_breaker(dt: float, amps: float) -> Dictionary:
	var just_tripped: bool = false

	if reset_cooldown > 0.0:
		reset_cooldown = maxf(0.0, reset_cooldown - dt)

	if tripped:
		current_amps = 0.0
		load_ratio = 0.0
		warning = false
		power_supplied = false
		return {
			"just_tripped": false,
			"power_supplied": false,
			"warning": false,
			"load_ratio": 0.0,
			"current_amps": 0.0,
		}

	current_amps = amps
	load_ratio = current_amps / maxf(breaker_cap_amps, 0.1)
	warning = load_ratio >= 0.85

	if load_ratio > 1.0:
		overload_dwell += dt
		# Immediate trip once clearly overloaded or sustained above cap
		if load_ratio >= 1.08 or overload_dwell >= 0.35:
			tripped = true
			reset_cooldown = RESET_COOLDOWN_DURATION
			overload_dwell = 0.0
			warning = false
			just_tripped = true
	else:
		overload_dwell = maxf(0.0, overload_dwell - dt * 1.5)

	_refresh_power_supplied()

	return {
		"just_tripped": just_tripped,
		"power_supplied": power_supplied,
		"warning": warning,
		"load_ratio": load_ratio,
		"current_amps": current_amps,
	}


func _refresh_power_supplied() -> void:
	power_supplied = strip_connected and not tripped
