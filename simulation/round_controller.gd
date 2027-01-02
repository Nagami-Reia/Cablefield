class_name RoundController
extends RefCounted

## Central state machine wiring PowerGridSim, WifiSim, DeviceSim, and TeacherAISim.

const PLAYER_DESK_XZ: Vector2 = Vector2(0.0, 2.86)
const TEACHER_ATTACK_ENERGY_COST: float = 40.0

enum State {
	TITLE,
	HOME,
	PLAYING,
	ROUND_CLEAR,
	PREP_SHOP,
	CAMPAIGN_VICTORY,
	GAME_OVER,
}

var state: State = State.TITLE
var current_round_index: int = 0
var current_round_cfg: Dictionary = {}
var bell_remaining: float = 55.0
var score: int = 0
var cash: int = 0
var store: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/home_store.json"))
var products := {}
var inventory := {}
var laptop_id := ""
var skill_energy: float = 50.0
var upgrades: Dictionary = {}

var last_win_mode: String = "" # "SURVIVAL" or "ELIMINATION"
var last_fail_reason: String = ""
var last_event_text: String = "准备上课！"
var event_banner_timer: float = 0.0

var power_sim: PowerGridSim = PowerGridSim.new()
var wifi_sim: WifiSim = WifiSim.new()
var device_sim: DeviceSim = DeviceSim.new()
var teacher_sim: TeacherAISim = TeacherAISim.new()
var line_seed_offset := 0
var round_epoch := 0
var round_elapsed := 0.0
var last_sample_us := -1
var phase2_bridge_live: bool:
	get:
		return device_sim.phase2_live
var phase2_engine_label: String = "LOCAL"


func _init() -> void:
	var rows = JSON.parse_string(FileAccess.get_file_as_string("res://Data/Devices/models.json"))
	for entry in store.products:
		for m in rows:
			if m.model_id == entry.model_id and m.device_type=="Laptop" and device_bindings.slots.d1.models.has(m.model_id) and entry.price>0:
				products[m.model_id] = entry.merged({"specs":m.specs,"ram":m.tuning.ram_gb,"alias":m.model_name})
	reset_upgrades()
	current_round_cfg = RoundDefs.get_round(0)
	_configure_sims_for_current_round()


func reset_upgrades() -> void:
	upgrades = {
		"power_bank": 0,
		"surge_strip": 0,
		"wifi_booster": 0,
		"cooling_pad": 0,
		"privacy_screen": 0,
		"overclock_mod": 0,
	}


func _configure_sims_for_current_round() -> void:
	round_epoch += 1
	round_elapsed = 0.0
	phase2_engine_label = "LOCAL"
	last_sample_us = -1
	current_round_cfg = RoundDefs.get_round(current_round_index)
	bell_remaining = float(current_round_cfg.get("duration", 55.0))
	var grid_config=current_round_cfg.duplicate()
	grid_config.line_seed+=line_seed_offset
	power_sim.configure(grid_config, upgrades)
	wifi_sim.configure(current_round_cfg, upgrades)
	device_sim.configure(upgrades, products.get(laptop_id,{}))
	teacher_sim.configure(current_round_cfg, upgrades)


func start_campaign() -> void:
	score = 0
	cash = int(store.cash)
	inventory = {"mini":true,"pro16":true}
	laptop_id = ""
	skill_energy = 50.0
	last_win_mode = ""
	last_fail_reason = ""
	reset_upgrades()
	current_round_index = 0
	_configure_sims_for_current_round()
	state = State.HOME

func buy_device(id: String) -> bool:
	if state!=State.HOME or not products.has(id) or inventory.has(id):
		return false
	var price := int(products[id].price)
	if price>cash:
		return false
	cash -= price
	inventory[id] = true
	laptop_id = id
	return true

func pack_device(id: String) -> bool:
	if state!=State.HOME or not inventory.has(id) or not products.has(id):
		return false
	laptop_id = id
	return true

func return_device(id: String) -> bool:
	if state!=State.HOME or not inventory.has(id) or not products.has(id):
		return false
	inventory.erase(id)
	cash += int(products[id].price)
	if laptop_id==id:
		laptop_id = ""
	return true

const EXTRAS := ["surge_strip","wifi_booster"]

func toggle_extra(id: String) -> bool:
	if state!=State.HOME or id not in EXTRAS:
		return false
	var price := int(EquipmentDefs.get_item(id).cost)
	if upgrades[id]==1:
		upgrades[id]=0
		cash+=price
		return true
	if laptop_id.is_empty() or cash<price:
		return false
	upgrades[id]=1
	cash-=price
	return true

func depart() -> bool:
	if state!=State.HOME or not inventory.has(laptop_id) or not products.has(laptop_id):
		return false
	start_round(0)
	return true


func start_round(index: int) -> void:
	if state==State.HOME and (not inventory.has(laptop_id) or not products.has(laptop_id)):
		return
	var rounds: Array[Dictionary] = RoundDefs.get_rounds()
	current_round_index = clampi(index, 0, rounds.size() - 1)
	_configure_sims_for_current_round()
	last_win_mode = ""
	last_fail_reason = ""
	state = State.PLAYING
	_set_event("开始 %s！" % String(current_round_cfg.get("short_title", "")), 2.5)


func restart_current_round() -> void:
	start_round(current_round_index)


func open_shop() -> void:
	if state == State.ROUND_CLEAR or state == State.PLAYING:
		state = State.PREP_SHOP


func can_advance() -> bool:
	return state in [State.ROUND_CLEAR, State.PREP_SHOP] and not last_win_mode.is_empty()


func resume_from_shop() -> void:
	if state == State.PREP_SHOP and last_win_mode.is_empty():
		state = State.PLAYING


func next_round() -> void:
	if can_advance() and current_round_index + 1 < RoundDefs.get_rounds().size():
		start_round(current_round_index + 1)


func buy_upgrade(item_id: String) -> bool:
	if state==State.HOME:
		return false
	var item: Dictionary = EquipmentDefs.get_item(item_id)
	if item.is_empty():
		return false
	var cur_lv: int = int(upgrades.get(item_id, 0))
	var max_lv: int = int(item.get("max_level", 1))
	var cost: int = int(item.get("cost", 999))
	if cur_lv >= max_lv or cash < cost:
		return false
	cash -= cost
	upgrades[item_id] = cur_lv + 1
	_set_event("已购入: %s (Lv.%d)" % [String(item.get("name", item_id)), cur_lv + 1], 2.0)
	return true


func set_active_device(dev: String) -> void:
	device_sim.set_active_device(dev)


func toggle_hide() -> bool:
	device_sim.set_hidden(not device_sim.is_hidden)
	_set_event("老板键伪装已开启！" if device_sim.is_hidden else "回到游戏界面", 1.4)
	return device_sim.is_hidden


func toggle_strip() -> bool:
	var connected: bool = power_sim.toggle_strip()
	_set_event("排插已插上供电" if connected else "排插已断开 (防查电/降负载)", 1.8)
	return connected


func reset_breaker() -> bool:
	var ok: bool = power_sim.try_reset_breaker()
	if ok:
		_set_event("断路器已成功复位！", 1.8)
	elif power_sim.relay_open:
		_set_event("进线电压异常，暂时无法复位",1.4)
	elif power_sim.tripped:
		_set_event("电闸冷却中 (%.1fs)" % power_sim.reset_cooldown, 1.2)
	return ok


func activate_wifi_boost() -> bool:
	var ok: bool = wifi_sim.trigger_boost()
	if ok:
		_set_event("Wi-Fi 稳频增强已启动 (8s)！", 2.0)
	return ok


func get_attack_damage() -> float:
	var oc_lv: int = int(upgrades.get("overclock_mod", 0))
	return 38.0 + float(oc_lv) * 18.0


func activate_teacher_attack() -> bool:
	if state != State.PLAYING:
		return false
	if skill_energy < TEACHER_ATTACK_ENERGY_COST:
		_set_event("技能能量不足 (需要 40)", 1.2)
		return false
	skill_energy = maxf(0.0, skill_energy - TEACHER_ATTACK_ENERGY_COST)
	var dmg: float = get_attack_damage()
	teacher_sim.take_damage(dmg, PLAYER_DESK_XZ)
	score += int(round(dmg * 3.0))
	_set_event("⚡ 过载冲击命中 %s！-%.0f HP 并击退眩晕 2.4s" % [teacher_sim.teacher_name, dmg], 2.4)
	if teacher_sim.hp <= 0.0:
		_finish_round_win("ELIMINATION")
	return true


func add_minigame_score(points: int, cash_gain: int, energy_gain: float) -> void:
	if state != State.PLAYING:
		return
	var oc_lv: int = int(upgrades.get("overclock_mod", 0))
	var mult: float = 1.0 + float(oc_lv) * 0.15
	score += int(round(float(points) * mult))
	cash += max(0, cash_gain)
	skill_energy = clampf(skill_energy + energy_gain, 0.0, 100.0)


func step(dt: float) -> void:
	if event_banner_timer > 0.0:
		event_banner_timer = maxf(0.0, event_banner_timer - dt)

	if state != State.PLAYING:
		return

	dt = clampf(dt, 0.0, bell_remaining)
	round_elapsed += dt
	bell_remaining -= dt
	if bell_remaining < 1e-9:
		bell_remaining = 0.0

	var p_res: Dictionary
	if phase2_bridge_live:
		p_res = power_sim.step_metered(dt, device_sim.snapshots)
		wifi_sim.apply_sample(network_for(device_sim.focused_device()))
	else:
		p_res = power_sim.step(
			dt,
			device_sim.active_device == "laptop" and not device_sim.is_hidden and device_sim.laptop_powered,
			device_sim.is_laptop_charging(power_sim.power_supplied),
			device_sim.is_phone_charging(power_sim.power_supplied),
			device_sim.get_thermal_ratio()
		)
		device_sim.step(dt, power_sim.power_supplied)
	if bool(p_res.get("just_tripped", false)):
		_set_event("%s跳闸　[B] 查看电箱　[R] 复位" % power_sim.trip_reason, 2.8)

	if p_res.get("relay_cut",false):
		_set_event("电压保护断开，等待电压恢复",2.5)
	wifi_sim.step(dt)

	var t_res: Dictionary = teacher_sim.step(
		dt,
		device_sim.active_device,
		device_sim.is_hidden,
		power_sim.strip_connected,
		PLAYER_DESK_XZ
	)

	if bool(t_res.get("unplugged_strip", false)):
		power_sim.unplug_by_teacher()
		_set_event("老师拔掉了过道带电排插！按 [C] 重新插上", 2.8)

	if bool(t_res.get("caught", false)):
		if teacher_sim.is_flanking_behind:
			last_fail_reason = "%s 从背后绕到你椅后抓了现行！" % teacher_sim.teacher_name
		else:
			last_fail_reason = "%s 发现你在课上偷玩设备！" % teacher_sim.teacher_name
		state = State.GAME_OVER
		return

	if bool(t_res.get("eliminated", false)):
		_finish_round_win("ELIMINATION")
		return

	if bell_remaining <= 0.0:
		_finish_round_win("SURVIVAL")


func _finish_round_win(mode: String) -> void:
	last_win_mode = mode
	var reward: int = int(current_round_cfg.get("reward_cash", 120))
	if mode == "ELIMINATION":
		reward += 60
		score += 500
	else:
		score += 250
	cash += reward

	var total_rounds: int = RoundDefs.get_rounds().size()
	if current_round_index + 1 >= total_rounds:
		state = State.CAMPAIGN_VICTORY
		_set_event("通关成功！全部 4 节课顺利下课", 4.0)
	else:
		state = State.ROUND_CLEAR
		_set_event("本节完成！奖励 ¥%d" % reward, 3.0)


func network_for(key: String) -> Dictionary:
	return device_sim.snapshots.get(key, {}).get("network_summary", {})


func release_telemetry() -> void:
	device_sim.release_telemetry()
	wifi_sim.release_telemetry()
	phase2_engine_label = "LOCAL"
	last_sample_us = -1


var device_bindings = preload("res://systems/DeviceOS/Desk/bindings.gd").new()

func apply_phase2_telemetry(payload: Dictionary) -> void:
	if not payload.get("ok", false) or payload.get("epoch", round_epoch) != round_epoch:
		return
	if not device_bindings.valid_roles(payload,device_sim.snapshots):
		return
	if state==State.HOME or (not laptop_id.is_empty() and payload.laptop.model_id!=laptop_id):
		return
	var engine := String(payload.get("engine", "phase1+phase2-cpp20"))
	var stamp := int(payload.laptop.get("sim_time_us", 0))
	if phase2_bridge_live and (engine != phase2_engine_label or stamp < last_sample_us):
		return
	last_sample_us = stamp
	phase2_engine_label = engine
	device_sim.apply_phase2_snapshot(payload, power_sim.power_supplied)
	wifi_sim.apply_sample(network_for(device_sim.focused_device()))


func _set_event(text: String, duration: float) -> void:
	last_event_text = text
	event_banner_timer = duration
