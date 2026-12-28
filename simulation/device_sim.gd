class_name DeviceSim
extends RefCounted

## Pure simulation of the player's dual devices: Laptop (high draw, thermal) and Smartphone (offline, low draw).

var active_device: String = "laptop" # "laptop" or "phone"
var is_hidden: bool = false

var laptop_battery: float = 88.0
var laptop_thermal: float = 48.0
var laptop_perf: float = 1.0
var laptop_powered: bool = true

var phone_battery: float = 92.0
var phone_powered: bool = true

var power_bank_level: int = 0
var cooling_pad_level: int = 0


func configure(upgrades: Dictionary) -> void:
	power_bank_level = int(upgrades.get("power_bank", 0))
	cooling_pad_level = int(upgrades.get("cooling_pad", 0))
	active_device = "laptop"
	is_hidden = false
	laptop_battery = 88.0
	laptop_thermal = 48.0
	laptop_perf = 1.0
	laptop_powered = true
	phone_battery = 92.0
	phone_powered = true


func set_active_device(dev: String) -> void:
	if dev == "laptop" or dev == "phone":
		active_device = dev


func set_hidden(flag: bool) -> void:
	is_hidden = flag


func get_thermal_ratio() -> float:
	return clampf((laptop_thermal - 32.0) / 68.0, 0.0, 1.0)


func is_laptop_charging(power_supplied: bool) -> bool:
	return power_supplied and laptop_battery < 98.5


func is_phone_charging(power_supplied: bool) -> bool:
	return power_supplied and phone_battery < 98.5


func step(dt: float, power_supplied: bool) -> Dictionary:
	var drain_mult: float = pow(0.75, float(power_bank_level))
	var cool_mult: float = 1.0 + float(cooling_pad_level) * 0.35

	# Laptop battery
	if power_supplied:
		var charge_rate: float = 6.2 if active_device == "phone" or is_hidden else 3.4
		laptop_battery = minf(100.0, laptop_battery + charge_rate * dt)
	else:
		var lap_drain: float = (3.4 if (active_device == "laptop" and not is_hidden) else 1.2) * drain_mult
		laptop_battery = maxf(0.0, laptop_battery - lap_drain * dt)

	# Laptop thermal
	if active_device == "laptop" and not is_hidden and laptop_powered:
		var heat_rate: float = 3.8 + (1.6 if power_supplied else 0.0)
		var passive_cool: float = 1.35 * cool_mult
		laptop_thermal = clampf(laptop_thermal + (heat_rate - passive_cool) * dt, 32.0, 100.0)
	else:
		var cool_rate: float = 5.4 * cool_mult
		laptop_thermal = clampf(laptop_thermal - cool_rate * dt, 32.0, 100.0)

	laptop_powered = power_supplied or laptop_battery > 0.1
	if not laptop_powered:
		laptop_perf = 0.0
	elif laptop_thermal > 82.0:
		var over_t: float = clampf((laptop_thermal - 82.0) / 18.0, 0.0, 1.0)
		laptop_perf = lerpf(0.88, 0.45, over_t)
	else:
		laptop_perf = 1.0

	# Phone battery
	if power_supplied:
		phone_battery = minf(100.0, phone_battery + 5.8 * dt)
	else:
		var phone_drain: float = (1.35 if (active_device == "phone" and not is_hidden) else 0.35) * drain_mult
		phone_battery = maxf(0.0, phone_battery - phone_drain * dt)

	phone_powered = power_supplied or phone_battery > 0.1

	return {
		"laptop_battery": laptop_battery,
		"laptop_thermal": laptop_thermal,
		"laptop_perf": laptop_perf,
		"laptop_powered": laptop_powered,
		"phone_battery": phone_battery,
		"phone_powered": phone_powered,
	}
