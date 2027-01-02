extends SceneTree

func _initialize():
	var c := RoundController.new()
	c.start_campaign()
	c.buy_device("air")
	c.depart()
	var d := c.device_sim
	var w := c.wifi_sim
	var frame := {
		"ok":true, "epoch":c.round_epoch, "engine":"DeviceOS",
		"laptop":{"sim_time_us":100, "temperature_c":107, "powered":false,
			"charging":false, "battery_percent":40, "external_supply_w":10,
			"performance":1, "network_summary":{"connected":false}},
		"phone":{"external_supply_w":20, "charging":true,
			"network_summary":{"connected":true,"rtt_ms":0.5,"loss_rate":1.0}},
		"tablet":{"external_supply_w":30,"network_summary":{"connected":true}}
	}
	preload("res://tests/device_fixture.gd").frame(frame)
	var other = frame.duplicate(true)
	other.laptop.model_id="mbp14"
	other.laptop.pixels=[3024,1964]
	c.apply_phase2_telemetry(other)
	assert(d.snapshots.is_empty())
	for field in ["instance_id","model_id","pixels","os","mount","role","kind"]:
		var bad = frame.duplicate(true)
		bad.phone[field] = bad.tablet[field]
		c.apply_phase2_telemetry(bad)
		assert(d.snapshots.is_empty())
	c.apply_phase2_telemetry(frame)
	for i in 10:
		c.step(.05)
	assert(is_equal_approx(c.power_sim.current_amps,(408.0+60.0/.9)/(220*.95)))
	assert(d.laptop_thermal==107 and d.laptop_battery==40 and not d.laptop_powered)
	assert(not d.is_laptop_charging(true) and d.is_phone_charging(true))
	assert(is_equal_approx(d.laptop_perf,.01) and w.disconnected and not w.has_rtt)
	d.set_active_device("phone")
	c.step(.05)
	var delay = w.link_profile().delay_us
	c.activate_wifi_boost()
	c.step(.05)
	assert(w.link_profile().delay_us < delay and w.boost_remaining < 8)
	assert(w.ping_ms==.5 and w.packet_loss==1 and not w.disconnected)
	d.set_active_device("laptop")
	d.tablet_selected = true
	c.step(.05)
	assert(not w.has_rtt and not w.has_loss and not w.disconnected)
	c.power_sim.toggle_strip()
	c.step(.05)
	assert(is_equal_approx(c.power_sim.current_amps,408.0/(220*.95)))
	var late := frame.duplicate(true)
	for role in ["laptop","tablet","phone"]:
		late[role].sim_time_us = 99
	late.laptop.temperature_c = 0
	c.apply_phase2_telemetry(late)
	assert(d.laptop_thermal==107)
	c.release_telemetry()
	c.step(.05)
	assert(not w.live and not d.phase2_live and d.laptop_battery<40)
	c.restart_current_round()
	c.apply_phase2_telemetry(frame)
	assert(not c.phase2_bridge_live and d.snapshots.is_empty())
	print("PASS live metering, thermal, charging, active link, boost, fallback, epoch")
	quit()
