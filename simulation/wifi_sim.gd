class_name WifiSim
extends RefCounted

## Pure simulation of classroom Wi-Fi latency waves, packet loss spikes, and stabilizer boost.

const BOOST_DURATION: float = 8.0
const BOOST_COOLDOWN: float = 12.0

var base_ping: float = 55.0
var base_loss: float = 0.03
var wave_amp: float = 45.0
var booster_level: int = 0

var elapsed: float = 0.0
var ping_ms: float = 55.0
var packet_loss: float = 0.03
var disconnected: bool = false
var boost_remaining: float = 0.0
var boost_cooldown: float = 0.0


func configure(round_cfg: Dictionary, upgrades: Dictionary) -> void:
	base_ping = float(round_cfg.get("wifi_base_ping", 55.0))
	base_loss = float(round_cfg.get("wifi_loss_base", 0.03))
	wave_amp = float(round_cfg.get("wifi_wave_amp", 45.0))
	booster_level = int(upgrades.get("wifi_booster", 0))
	elapsed = 0.0
	boost_remaining = 0.0
	boost_cooldown = 0.0
	disconnected = false
	_recompute_metrics()


func trigger_boost() -> bool:
	if boost_cooldown > 0.0:
		return false
	boost_remaining = BOOST_DURATION
	boost_cooldown = BOOST_COOLDOWN
	_recompute_metrics()
	return true


func step(dt: float) -> Dictionary:
	elapsed += dt
	if boost_remaining > 0.0:
		boost_remaining = maxf(0.0, boost_remaining - dt)
	if boost_cooldown > 0.0:
		boost_cooldown = maxf(0.0, boost_cooldown - dt)

	_recompute_metrics()
	return {
		"ping_ms": ping_ms,
		"packet_loss": packet_loss,
		"disconnected": disconnected,
		"boost_active": boost_remaining > 0.0,
	}


func _recompute_metrics() -> void:
	var wave: float = (sin(elapsed * 0.65) * 0.5 + 0.5)
	var harmonic: float = (sin(elapsed * 1.9 + 1.1) * 0.5 + 0.5)
	var spike: float = 1.0 if fmod(elapsed, 13.0) > 10.6 else 0.0

	var upgrade_mult: float = pow(0.70, float(booster_level))
	var boost_mult: float = 0.25 if boost_remaining > 0.0 else 1.0

	var raw_ping: float = base_ping + wave * wave_amp + harmonic * (wave_amp * 0.28) + spike * (wave_amp * 0.55)
	var raw_loss: float = base_loss + wave * (base_loss * 0.85) + spike * 0.16

	ping_ms = maxf(18.0, raw_ping * upgrade_mult * boost_mult)
	packet_loss = clampf(raw_loss * upgrade_mult * boost_mult, 0.0, 0.65)
	disconnected = (boost_remaining <= 0.0) and (packet_loss >= 0.42) and (spike > 0.5) and (sin(elapsed * 3.7) > 0.72)
