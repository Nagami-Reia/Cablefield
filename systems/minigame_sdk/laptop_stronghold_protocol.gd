class_name LaptopStrongholdProtocol
extends MiniGameBase

## 《卫戍协议：盟约》 (Stronghold Protocol: Alliance) — Clean-room native GDScript auto-chess + tower defense
## built to run natively inside the MacBook Pro 14" (592x332) cutout.

const ARENA_W: float = 592.0
const ARENA_H: float = 332.0

const GRID_COLS: int = 8
const GRID_ROWS: int = 4
const GRID_X: float = 8.0
const GRID_Y: float = 28.0
const TILE_W: float = 55.0
const TILE_H: float = 46.0

const MAX_ROUNDS: int = 14
const MAX_BENCH: int = 5
const SHOP_COUNT: int = 4

const ALLIANCE_INFO: Dictionary = {
	"铁卫": {"color": Color("60A5FA"), "thresholds": [2, 4]},
	"突击": {"color": Color("F97316"), "thresholds": [2, 4]},
	"鹰眼": {"color": Color("FACC15"), "thresholds": [2, 4]},
	"秘术": {"color": Color("A78BFA"), "thresholds": [2, 4]},
}

const OP_DEFS: Array[Dictionary] = [
	{"id": "anvil", "name": "铁砧", "role": "重装", "pos": "ground", "alliance": "铁卫", "cost": 3, "hp": 420.0, "atk": 24.0, "aspd": 0.9, "block": 3, "range": 1, "sp_max": 7.0, "color": Color("475569"), "accent": Color("60A5FA")},
	{"id": "swift", "name": "迅刃", "role": "先锋", "pos": "ground", "alliance": "突击", "cost": 2, "hp": 250.0, "atk": 32.0, "aspd": 1.25, "block": 2, "range": 1, "sp_max": 6.0, "color": Color("0F766E"), "accent": Color("F97316")},
	{"id": "thunder", "name": "雷霆", "role": "近卫", "pos": "ground", "alliance": "突击", "cost": 4, "hp": 310.0, "atk": 54.0, "aspd": 1.05, "block": 2, "range": 1, "sp_max": 6.0, "color": Color("7C2D12"), "accent": Color("F97316")},
	{"id": "arrow", "name": "凛矢", "role": "狙击", "pos": "high", "alliance": "鹰眼", "cost": 2, "hp": 160.0, "atk": 44.0, "aspd": 1.35, "block": 0, "range": 3, "sp_max": 6.5, "color": Color("1E3A5F"), "accent": Color("FACC15")},
	{"id": "cannon", "name": "重炮", "role": "狙击", "pos": "high", "alliance": "鹰眼", "cost": 4, "hp": 180.0, "atk": 68.0, "aspd": 0.72, "block": 0, "range": 3, "sp_max": 8.0, "color": Color("451A03"), "accent": Color("FACC15")},
	{"id": "frost", "name": "霜脉", "role": "术师", "pos": "high", "alliance": "秘术", "cost": 3, "hp": 150.0, "atk": 38.0, "aspd": 0.95, "block": 0, "range": 3, "sp_max": 6.0, "color": Color("312E81"), "accent": Color("A78BFA")},
	{"id": "feather", "name": "白羽", "role": "医疗", "pos": "high", "alliance": "铁卫", "cost": 3, "hp": 170.0, "atk": 34.0, "aspd": 0.85, "block": 0, "range": 3, "sp_max": 7.0, "color": Color("14532D"), "accent": Color("45D882")},
	{"id": "pulse", "name": "脉冲", "role": "特种", "pos": "both", "alliance": "秘术", "cost": 3, "hp": 220.0, "atk": 36.0, "aspd": 1.0, "block": 1, "range": 2, "sp_max": 5.5, "color": Color("4C1D95"), "accent": Color("38BDF8")},
]

const EQUIP_DEFS: Array[Dictionary] = [
	{"id": "atk_core", "name": "攻核", "desc": "+25%ATK", "color": Color("FFB41E")},
	{"id": "iron_plate", "name": "铁甲", "desc": "+40%HP", "color": Color("60A5FA")},
	{"id": "sp_chip", "name": "充能", "desc": "+35%SP", "color": Color("45D882")},
]

var wave_round: int = 1
var phase: String = "PREP" # "PREP" or "COMBAT"
var target_hp: int = 20
var gold: int = 10
var shop_level: int = 1
var max_deploy: int = 3
var shop_frozen: bool = false
var combat_speed_2x: bool = false

var deployed: Array[Dictionary] = []
var bench: Array[Dictionary] = []
var shop_offers: Array[Dictionary] = []
var equip_bag: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var effects: Array[Dictionary] = []

var spawn_queue: Array[Dictionary] = []
var spawn_timer: float = 0.0
var elapsed: float = 0.0
var banner_text: String = ""
var banner_timer: float = 0.0
var leak_flash: float = 0.0
var kills_total: int = 0
var merges_total: int = 0

# Selection & 4-Way Deployment Facing Wheel
var selected_bench_idx: int = -1
var selected_equip_idx: int = -1
var selected_deployed_uid: int = -1
var wheel_active: bool = false
var wheel_cell: Vector2i = Vector2i(-1, -1)
var wheel_source_bench: int = -1
var wheel_source_uid: int = -1

var _next_uid: int = 1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super._ready()
	_rng.seed = 20261228
	restart_game()


func _get_op_def(op_id: String) -> Dictionary:
	for d: Dictionary in OP_DEFS:
		if String(d["id"]) == op_id:
			return d
	return OP_DEFS[0]


func _make_unit(op_id: String, star: int = 1) -> Dictionary:
	var def: Dictionary = _get_op_def(op_id)
	var mult: float = 1.8 if star >= 2 else 1.0
	var hp_val: float = float(def["hp"]) * mult
	var u: Dictionary = {
		"uid": _next_uid,
		"id": op_id,
		"name": String(def["name"]),
		"role": String(def["role"]),
		"pos": String(def["pos"]),
		"alliance": String(def["alliance"]),
		"cost": int(def["cost"]),
		"star": star,
		"hp_max": hp_val,
		"hp": hp_val,
		"atk": float(def["atk"]) * mult,
		"aspd": float(def["aspd"]),
		"block": int(def["block"]),
		"range": int(def["range"]),
		"sp_max": float(def["sp_max"]),
		"sp": 0.0,
		"atk_cd": 0.0,
		"redeploy_cd": 0.0,
		"cell": Vector2i(-1, -1),
		"facing": "left", # "left", "right", "up", "down"
		"equip": "",
		"color": def["color"],
		"accent": def["accent"],
	}
	_next_uid += 1
	return u


func restart_game() -> void:
	game_score = 0
	wave_round = 1
	phase = "PREP"
	target_hp = 20
	gold = 10
	shop_level = 1
	max_deploy = 3
	shop_frozen = false
	combat_speed_2x = false
	kills_total = 0
	merges_total = 0
	banner_text = ""
	banner_timer = 0.0
	leak_flash = 0.0

	deployed.clear()
	bench.clear()
	enemies.clear()
	projectiles.clear()
	effects.clear()
	spawn_queue.clear()
	equip_bag.clear()
	_clear_selection()

	# Rich instant-playable Round 1 setup: 2 deployed + 1 bench + 4 shop cards
	var u1: Dictionary = _make_unit("anvil", 1)
	u1["cell"] = Vector2i(3, 1)
	u1["facing"] = "left"
	deployed.append(u1)

	var u2: Dictionary = _make_unit("arrow", 1)
	u2["cell"] = Vector2i(4, 0)
	u2["facing"] = "left"
	deployed.append(u2)

	bench.append(_make_unit("swift", 1))
	equip_bag.append(EQUIP_DEFS[0].duplicate())
	_refresh_shop_offers(true)
	queue_redraw()


func _clear_selection() -> void:
	selected_bench_idx = -1
	selected_equip_idx = -1
	selected_deployed_uid = -1
	wheel_active = false
	wheel_cell = Vector2i(-1, -1)
	wheel_source_bench = -1
	wheel_source_uid = -1


func _refresh_shop_offers(force: bool = false) -> void:
	if shop_frozen and not force:
		return
	shop_offers.clear()
	for i in range(SHOP_COUNT):
		var pick: Dictionary = OP_DEFS[_rng.randi_range(0, OP_DEFS.size() - 1)]
		shop_offers.append({
			"id": String(pick["id"]),
			"name": String(pick["name"]),
			"role": String(pick["role"]),
			"alliance": String(pick["alliance"]),
			"cost": int(pick["cost"]),
			"color": pick["color"],
			"accent": pick["accent"],
			"bought": false,
		})


func _is_high_ground(cell: Vector2i) -> bool:
	return cell.y == 0 or cell.y == 3


func _is_boost_tile(cell: Vector2i) -> bool:
	return cell == Vector2i(4, 0) or cell == Vector2i(4, 3)


func _is_gate_tile(cell: Vector2i) -> bool:
	return (cell.x == 0 or cell.x == GRID_COLS - 1) and (cell.y == 1 or cell.y == 2)


func _can_deploy_on_tile(unit: Dictionary, cell: Vector2i) -> bool:
	if cell.x < 1 or cell.x >= GRID_COLS - 1 or cell.y < 0 or cell.y >= GRID_ROWS:
		return false
	for d: Dictionary in deployed:
		if int(d["uid"]) != int(unit["uid"]) and Vector2i(d["cell"]) == cell:
			return false
	var pos_type: String = String(unit["pos"])
	if pos_type == "both":
		return true
	if pos_type == "high":
		return _is_high_ground(cell)
	return not _is_high_ground(cell)


func _get_alliance_counts() -> Dictionary:
	var counts: Dictionary = {"铁卫": 0, "突击": 0, "鹰眼": 0, "秘术": 0}
	for d: Dictionary in deployed:
		var a: String = String(d["alliance"])
		counts[a] = int(counts.get(a, 0)) + 1
	return counts


func _unit_effective_stats(unit: Dictionary) -> Dictionary:
	var counts: Dictionary = _get_alliance_counts()
	var atk: float = float(unit["atk"])
	var hp_max: float = float(unit["hp_max"])
	var aspd: float = float(unit["aspd"])
	var sp_rate: float = 1.0

	var cell: Vector2i = Vector2i(unit["cell"])
	if _is_boost_tile(cell):
		atk *= 1.20
		aspd *= 1.20

	var eq: String = String(unit.get("equip", ""))
	if eq == "atk_core":
		atk *= 1.25
	elif eq == "iron_plate":
		hp_max *= 1.40
	elif eq == "sp_chip":
		sp_rate *= 1.35

	var iron_n: int = int(counts.get("铁卫", 0))
	var strike_n: int = int(counts.get("突击", 0))
	var eagle_n: int = int(counts.get("鹰眼", 0))
	var mystic_n: int = int(counts.get("秘术", 0))

	if iron_n >= 4:
		hp_max *= 1.55
	elif iron_n >= 2:
		hp_max *= 1.25
	if strike_n >= 4:
		aspd *= 1.45
	elif strike_n >= 2:
		aspd *= 1.20
	if String(unit["pos"]) == "high" or String(unit["role"]) == "狙击":
		if eagle_n >= 4:
			atk *= 1.55
		elif eagle_n >= 2:
			atk *= 1.25
	if mystic_n >= 2:
		sp_rate *= 1.35

	return {"atk": atk, "hp_max": hp_max, "aspd": aspd, "sp_rate": sp_rate}


func _get_attack_cells(cell: Vector2i, facing: String, rng_len: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var fwd := Vector2i.LEFT
	var side := Vector2i.UP
	match facing:
		"right":
			fwd = Vector2i.RIGHT
			side = Vector2i.DOWN
		"up":
			fwd = Vector2i.UP
			side = Vector2i.RIGHT
		"down":
			fwd = Vector2i.DOWN
			side = Vector2i.LEFT
	for step in range(0, rng_len + 1):
		for lateral in [-1, 0, 1]:
			if step == 0 and lateral != 0 and rng_len == 1:
				continue
			var c: Vector2i = cell + fwd * step + side * lateral
			if c.x >= 0 and c.x < GRID_COLS and c.y >= 0 and c.y < GRID_ROWS:
				if not cells.has(c):
					cells.append(c)
	return cells


func recruit_operator_by_id(op_id: String, cost_override: int = -1) -> bool:
	var def: Dictionary = _get_op_def(op_id)
	var cost: int = int(def["cost"]) if cost_override < 0 else cost_override
	if gold < cost:
		_show_banner("补给不足")
		return false

	# Count existing 1-star copies to allow merge even if bench is full
	var matching_count: int = _count_star1_copies(op_id)
	if bench.size() >= MAX_BENCH and matching_count < 2:
		_show_banner("整备区已满")
		return false

	gold -= cost
	bench.append(_make_unit(op_id, 1))
	_check_auto_merge(op_id)
	queue_redraw()
	return true


func _count_star1_copies(op_id: String) -> int:
	var c: int = 0
	for u: Dictionary in deployed:
		if String(u["id"]) == op_id and int(u["star"]) == 1:
			c += 1
	for b: Dictionary in bench:
		if String(b["id"]) == op_id and int(b["star"]) == 1:
			c += 1
	return c


func _check_auto_merge(op_id: String) -> void:
	while _count_star1_copies(op_id) >= 3:
		var removed: int = 0
		var anchor_deployed: Dictionary = {}
		# Keep a deployed anchor if one exists
		for i in range(deployed.size() - 1, -1, -1):
			if String(deployed[i]["id"]) == op_id and int(deployed[i]["star"]) == 1:
				if anchor_deployed.is_empty():
					anchor_deployed = deployed[i]
					removed += 1
				elif removed < 3:
					deployed.remove_at(i)
					removed += 1
		for i in range(bench.size() - 1, -1, -1):
			if removed >= 3:
				break
			if String(bench[i]["id"]) == op_id and int(bench[i]["star"]) == 1:
				bench.remove_at(i)
				removed += 1

		if not anchor_deployed.is_empty():
			var def: Dictionary = _get_op_def(op_id)
			anchor_deployed["star"] = 2
			anchor_deployed["hp_max"] = float(def["hp"]) * 1.8
			anchor_deployed["hp"] = anchor_deployed["hp_max"]
			anchor_deployed["atk"] = float(def["atk"]) * 1.8
		else:
			bench.append(_make_unit(op_id, 2))
		gold += 2
		merges_total += 1
		_award_score(120, 14, 14.0)
		_show_banner("晋升精锐 ★2! (+¥2)")


func open_facing_wheel_for_bench(bench_idx: int, cell: Vector2i) -> bool:
	if bench_idx < 0 or bench_idx >= bench.size():
		return false
	if deployed.size() >= max_deploy:
		_show_banner("部署上限已满")
		return false
	var u: Dictionary = bench[bench_idx]
	if not _can_deploy_on_tile(u, cell):
		return false
	wheel_active = true
	wheel_cell = cell
	wheel_source_bench = bench_idx
	wheel_source_uid = -1
	queue_redraw()
	return true


func confirm_facing(dir_str: String) -> bool:
	if not wheel_active:
		return false
	if wheel_source_bench >= 0 and wheel_source_bench < bench.size():
		var u: Dictionary = bench[wheel_source_bench]
		u["cell"] = wheel_cell
		u["facing"] = dir_str
		u["hp"] = float(_unit_effective_stats(u)["hp_max"])
		deployed.append(u)
		bench.remove_at(wheel_source_bench)
		_clear_selection()
		queue_redraw()
		return true
	elif wheel_source_uid >= 0:
		for d: Dictionary in deployed:
			if int(d["uid"]) == wheel_source_uid:
				d["facing"] = dir_str
				_clear_selection()
				queue_redraw()
				return true
	_clear_selection()
	return false


func start_wave_combat() -> void:
	if phase == "COMBAT":
		combat_speed_2x = not combat_speed_2x
		return
	phase = "COMBAT"
	wheel_active = false
	enemies.clear()
	projectiles.clear()
	spawn_queue.clear()
	spawn_timer = 0.15

	# Reset operator HP & SP for the new wave
	for d: Dictionary in deployed:
		var st: Dictionary = _unit_effective_stats(d)
		d["hp_max"] = float(st["hp_max"])
		d["hp"] = d["hp_max"]
		d["redeploy_cd"] = 0.0
		d["atk_cd"] = 0.0

	var is_boss_wave: bool = (wave_round % 4 == 0)
	var count: int = 5 + wave_round * 2
	for i in range(count):
		var lane: int = 1 if i % 2 == 0 else 2
		var etype: String = "bug"
		var hp_val: float = 95.0 + float(wave_round) * 28.0
		var spd: float = 0.72
		var e_atk: float = 14.0 + float(wave_round) * 3.0
		if i % 4 == 2 and wave_round >= 2:
			etype = "shield"
			hp_val *= 1.85
			spd = 0.50
		elif i % 3 == 1:
			etype = "hound"
			hp_val *= 0.80
			spd = 1.05
		spawn_queue.append({
			"type": etype,
			"name": "源石虫" if etype == "bug" else ("盾卫" if etype == "shield" else "猎犬"),
			"lane": lane,
			"x": 0.25,
			"y": float(lane),
			"hp": hp_val,
			"hp_max": hp_val,
			"atk": e_atk,
			"atk_cd": 0.0,
			"speed": spd,
			"slow_timer": 0.0,
			"blocked_by": -1,
			"is_boss": false,
		})
	if is_boss_wave:
		var bhp: float = 520.0 + float(wave_round) * 85.0
		spawn_queue.append({
			"type": "boss",
			"name": "领袖 Boss",
			"lane": 1,
			"x": 0.2,
			"y": 1.0,
			"hp": bhp,
			"hp_max": bhp,
			"atk": 38.0 + float(wave_round) * 5.0,
			"atk_cd": 0.0,
			"speed": 0.36,
			"slow_timer": 0.0,
			"blocked_by": -1,
			"is_boss": true,
		})
	_show_banner("第 %d 波作战开始!" % wave_round)
	queue_redraw()


func _finish_wave_victory() -> void:
	phase = "PREP"
	combat_speed_2x = false
	var reward_gold: int = 5 + mini(5, wave_round)
	gold += reward_gold
	_award_score(160 + wave_round * 25, 16, 16.0)
	if equip_bag.size() < 4:
		var eq_def: Dictionary = EQUIP_DEFS[(wave_round - 1) % EQUIP_DEFS.size()].duplicate()
		equip_bag.append(eq_def)
	wave_round = 1 if wave_round >= MAX_ROUNDS else wave_round + 1
	_refresh_shop_offers(false)
	_show_banner("波次肃清! 补给 +%d" % reward_gold)


func get_debug_state() -> Dictionary:
	return {
		"phase": phase,
		"wave_round": wave_round,
		"gold": gold,
		"target_hp": target_hp,
		"deployed": deployed.size(),
		"bench": bench.size(),
		"enemies": enemies.size(),
		"spawn_queue": spawn_queue.size(),
		"merges": merges_total,
		"kills": kills_total,
		"score": game_score,
		"wheel_active": wheel_active,
		"is_powered": is_powered,
		"is_hidden": is_hidden,
	}


func handle_key_input(event: InputEventKey) -> bool:
	if not is_focused or is_hidden or not is_powered:
		return false
	if event.pressed and not event.echo:
		if wheel_active:
			match event.keycode:
				KEY_UP:
					return confirm_facing("up")
				KEY_DOWN:
					return confirm_facing("down")
				KEY_LEFT:
					return confirm_facing("left")
				KEY_RIGHT:
					return confirm_facing("right")
				KEY_ESCAPE:
					_clear_selection()
					queue_redraw()
					return true
		elif event.keycode == KEY_SPACE:
			start_wave_combat()
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if is_hidden or not is_powered:
		return

	var sx: float = size.x / ARENA_W
	var sy: float = size.y / ARENA_H
	var p := Vector2(mb.position.x / maxf(sx, 0.01), mb.position.y / maxf(sy, 0.01))
	_handle_click(p)


func _handle_click(p: Vector2) -> void:
	# 1. Facing Wheel active
	if wheel_active:
		var wc: Vector2 = _tile_center(wheel_cell)
		var d: Vector2 = p - wc
		if d.length() <= 44.0 and d.length() >= 8.0:
			if absf(d.x) > absf(d.y):
				confirm_facing("right" if d.x > 0.0 else "left")
			else:
				confirm_facing("down" if d.y > 0.0 else "up")
			return
		_clear_selection()
		queue_redraw()
		return

	# 2. Battlefield grid click
	if p.x >= GRID_X and p.x < GRID_X + float(GRID_COLS) * TILE_W and p.y >= GRID_Y and p.y < GRID_Y + float(GRID_ROWS) * TILE_H:
		var cx: int = clampi(int((p.x - GRID_X) / TILE_W), 0, GRID_COLS - 1)
		var cy: int = clampi(int((p.y - GRID_Y) / TILE_H), 0, GRID_ROWS - 1)
		var cell := Vector2i(cx, cy)

		# Equip chip attachment
		if selected_equip_idx >= 0 and selected_equip_idx < equip_bag.size():
			for u: Dictionary in deployed:
				if Vector2i(u["cell"]) == cell:
					u["equip"] = String(equip_bag[selected_equip_idx]["id"])
					equip_bag.remove_at(selected_equip_idx)
					_show_banner("装备已安装: %s" % String(u["name"]))
					_clear_selection()
					queue_redraw()
					return

		# Deploying from bench
		if selected_bench_idx >= 0 and selected_bench_idx < bench.size():
			if open_facing_wheel_for_bench(selected_bench_idx, cell):
				return

		# Clicking existing deployed operator opens facing wheel
		for u: Dictionary in deployed:
			if Vector2i(u["cell"]) == cell:
				selected_deployed_uid = int(u["uid"])
				wheel_active = true
				wheel_cell = cell
				wheel_source_bench = -1
				wheel_source_uid = int(u["uid"])
				queue_redraw()
				return
		_clear_selection()
		queue_redraw()
		return

	# 3. Equipment chips in right sidebar (x=454..584, y=156..210)
	if p.x >= 454.0 and p.x <= 584.0 and p.y >= 156.0 and p.y <= 210.0:
		var ei: int = int((p.x - 456.0) / 42.0)
		if ei >= 0 and ei < equip_bag.size():
			selected_equip_idx = -1 if selected_equip_idx == ei else ei
			selected_bench_idx = -1
			queue_redraw()
			return

	# 4. Bench slots (x=8..162, y=236..322)
	if p.x >= 8.0 and p.x <= 162.0 and p.y >= 236.0 and p.y <= 322.0:
		var bi: int = int((p.x - 8.0) / 30.8)
		if bi >= 0 and bi < bench.size():
			selected_bench_idx = -1 if selected_bench_idx == bi else bi
			selected_equip_idx = -1
			queue_redraw()
			return

	# 5. Shop cards (x=168..448, y=236..322)
	if p.x >= 168.0 and p.x <= 448.0 and p.y >= 236.0 and p.y <= 322.0:
		var si: int = int((p.x - 168.0) / 70.0)
		if si >= 0 and si < shop_offers.size():
			var offer: Dictionary = shop_offers[si]
			if not bool(offer["bought"]):
				if recruit_operator_by_id(String(offer["id"]), int(offer["cost"])):
					offer["bought"] = true
			return

	# 6. Action buttons (x=454..584, y=220..324)
	if p.x >= 454.0 and p.x <= 584.0:
		if p.y >= 220.0 and p.y <= 258.0:
			start_wave_combat()
			return
		if p.y >= 264.0 and p.y <= 290.0:
			if p.x < 518.0:
				if gold >= 2:
					gold -= 2
					_refresh_shop_offers(true)
			else:
				shop_frozen = not shop_frozen
			queue_redraw()
			return
		if p.y >= 296.0 and p.y <= 324.0:
			if gold >= 4 and max_deploy < 6:
				gold -= 4
				shop_level += 1
				max_deploy += 1
				_show_banner("调度升级! 上限 %d" % max_deploy)
			queue_redraw()
			return


func step_game(dt: float) -> void:
	elapsed += dt
	if banner_timer > 0.0:
		banner_timer = maxf(0.0, banner_timer - dt)
	if leak_flash > 0.0:
		leak_flash = maxf(0.0, leak_flash - dt)

	if not is_powered or is_hidden:
		queue_redraw()
		return

	# Update transient visual effects
	var next_fx: Array[Dictionary] = []
	for fx: Dictionary in effects:
		var lf: float = float(fx["life"]) - dt
		if lf > 0.0:
			fx["life"] = lf
			next_fx.append(fx)
	effects = next_fx

	if phase != "COMBAT":
		queue_redraw()
		return

	var eff_dt: float = dt * (2.0 if combat_speed_2x else 1.0)
	if ping_ms >= 180.0:
		eff_dt *= 0.85

	# Spawn enemies from Red Gates
	if not spawn_queue.is_empty():
		spawn_timer -= eff_dt
		if spawn_timer <= 0.0:
			var nxt: Dictionary = spawn_queue.pop_front()
			enemies.append(nxt)
			spawn_timer = 1.05

	# Reset block assignments
	var block_used: Dictionary = {}
	for e: Dictionary in enemies:
		e["blocked_by"] = -1

	# Move / block enemies
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if float(e["slow_timer"]) > 0.0:
			e["slow_timer"] = maxf(0.0, float(e["slow_timer"]) - eff_dt)

		# Check blocking ground operators
		var ex: float = float(e["x"])
		var ey: float = float(e["y"])
		for u: Dictionary in deployed:
			if float(u["redeploy_cd"]) > 0.0 or int(u["block"]) <= 0:
				continue
			var uc: Vector2i = Vector2i(u["cell"])
			var uid: int = int(u["uid"])
			var used: int = int(block_used.get(uid, 0))
			if used < int(u["block"]) and absf(ex - float(uc.x)) < 0.45 and absf(ey - float(uc.y)) < 0.45:
				e["blocked_by"] = uid
				block_used[uid] = used + 1
				break

		if int(e["blocked_by"]) < 0:
			var spd: float = float(e["speed"]) * (0.52 if float(e["slow_timer"]) > 0.0 else 1.0)
			e["x"] = ex + spd * eff_dt
			if float(e["x"]) >= float(GRID_COLS - 1):
				target_hp = maxi(0, target_hp - (3 if bool(e["is_boss"]) else 1))
				leak_flash = 0.45
				enemies.remove_at(i)
				if target_hp <= 0:
					target_hp = 20
					_show_banner("防线失守，已重置目标HP")
				continue
		else:
			# Blocked enemy attacks its blocker
			e["atk_cd"] = float(e["atk_cd"]) - eff_dt
			if float(e["atk_cd"]) <= 0.0:
				e["atk_cd"] = 1.15
				for u: Dictionary in deployed:
					if int(u["uid"]) == int(e["blocked_by"]):
						u["hp"] = maxf(0.0, float(u["hp"]) - float(e["atk"]))
						if float(u["hp"]) <= 0.0:
							u["redeploy_cd"] = 5.0
							u["hp"] = float(u["hp_max"])
						break

	# Operators recharge, build SP, attack / heal
	for u: Dictionary in deployed:
		if float(u["redeploy_cd"]) > 0.0:
			u["redeploy_cd"] = maxf(0.0, float(u["redeploy_cd"]) - eff_dt)
			continue
		var st: Dictionary = _unit_effective_stats(u)
		u["sp"] = minf(float(u["sp_max"]), float(u["sp"]) + eff_dt * float(st["sp_rate"]))
		u["atk_cd"] = float(u["atk_cd"]) - eff_dt
		if float(u["atk_cd"]) > 0.0:
			continue

		var ucell: Vector2i = Vector2i(u["cell"])
		var acells: Array[Vector2i] = _get_attack_cells(ucell, String(u["facing"]), int(u["range"]))

		# Medic heals lowest-HP ally
		if String(u["role"]) == "医疗":
			var best_ally: Dictionary = {}
			var best_ratio: float = 0.99
			for ally: Dictionary in deployed:
				if float(ally["redeploy_cd"]) > 0.0:
					continue
				var r: float = float(ally["hp"]) / maxf(1.0, float(ally["hp_max"]))
				if r < best_ratio:
					best_ratio = r
					best_ally = ally
			if not best_ally.is_empty():
				var heal_amt: float = float(st["atk"]) * (1.8 if float(u["sp"]) >= float(u["sp_max"]) else 1.0)
				if float(u["sp"]) >= float(u["sp_max"]):
					u["sp"] = 0.0
				best_ally["hp"] = minf(float(best_ally["hp_max"]), float(best_ally["hp"]) + heal_amt)
				effects.append({"from": _tile_center(ucell), "to": _tile_center(Vector2i(best_ally["cell"])), "color": Color("45D882"), "life": 0.22})
				u["atk_cd"] = 1.0 / maxf(0.2, float(st["aspd"]))
			continue

		# Find closest enemy in facing attack cells
		var target_idx: int = -1
		var best_x: float = -1.0
		for ei in range(enemies.size()):
			var e: Dictionary = enemies[ei]
			var ec := Vector2i(int(round(float(e["x"]))), int(round(float(e["y"]))))
			if acells.has(ec) and float(e["x"]) > best_x:
				best_x = float(e["x"])
				target_idx = ei
		if target_idx >= 0:
			var te: Dictionary = enemies[target_idx]
			var is_skill: bool = float(u["sp"]) >= float(u["sp_max"])
			var dmg: float = float(st["atk"]) * (2.0 if is_skill else 1.0)
			if is_skill:
				u["sp"] = 0.0
				if String(u["id"]) == "swift":
					gold += 1
				effects.append({"pos": Vector2(GRID_X + (float(te["x"]) + 0.5) * TILE_W, GRID_Y + (float(te["y"]) + 0.5) * TILE_H), "radius": 22.0, "color": Color(u["accent"]), "life": 0.28})
			if String(u["id"]) == "frost":
				te["slow_timer"] = 2.4
			var from_p: Vector2 = _tile_center(ucell)
			var to_p := Vector2(GRID_X + (float(te["x"]) + 0.5) * TILE_W, GRID_Y + (float(te["y"]) + 0.5) * TILE_H)
			projectiles.append({"from": from_p, "to": to_p, "color": Color(u["accent"]), "life": 0.14})
			te["hp"] = float(te["hp"]) - dmg
			if float(te["hp"]) <= 0.0:
				var boss_bonus: int = 80 if bool(te["is_boss"]) else 0
				_award_score(25 + boss_bonus, 3, 5.5)
				gold += 1
				kills_total += 1
				enemies.remove_at(target_idx)
			u["atk_cd"] = 1.0 / maxf(0.2, float(st["aspd"]))

	# Update projectiles
	var next_proj: Array[Dictionary] = []
	for pr: Dictionary in projectiles:
		var lf: float = float(pr["life"]) - eff_dt
		if lf > 0.0:
			pr["life"] = lf
			next_proj.append(pr)
	projectiles = next_proj

	# Wave cleared check
	if spawn_queue.is_empty() and enemies.is_empty():
		_finish_wave_victory()

	queue_redraw()


func _tile_center(cell: Vector2i) -> Vector2:
	return Vector2(GRID_X + (float(cell.x) + 0.5) * TILE_W, GRID_Y + (float(cell.y) + 0.5) * TILE_H)


func _show_banner(txt: String) -> void:
	banner_text = txt
	banner_timer = 1.8


func _draw() -> void:
	var rect_sz: Vector2 = size
	if rect_sz.x <= 4.0 or rect_sz.y <= 4.0:
		return
	if is_hidden:
		_draw_fake_calculus_slide(rect_sz)
		return

	var sx: float = rect_sz.x / ARENA_W
	var sy: float = rect_sz.y / ARENA_H
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, sy))

	# Dark Arknights-inspired tactical slate backdrop
	draw_rect(Rect2(Vector2.ZERO, Vector2(ARENA_W, ARENA_H)), Color("0B0F14"))

	# Top tactical status bar split cleanly around centered MacBook Camera Notch (x=252..340)
	draw_rect(Rect2(Vector2.ZERO, Vector2(ARENA_W, 24.0)), Color("06080B"))
	var ph_str: String = "作战中" if phase == "COMBAT" else "休整期"
	_draw_text_safe(Vector2(10, 16), "卫戍协议 · R%d/%d  %s  HP:%d" % [wave_round, MAX_ROUNDS, ph_str, target_hp], 10, Color("F4F6F8") if leak_flash <= 0.0 else Color("E2001A"))
	_draw_text_safe(Vector2(348, 16), "补给¥%d  Lv%d(%d/%d)" % [gold, shop_level, deployed.size(), max_deploy], 10, Color("FFB41E"))
	if ping_ms >= 180.0:
		draw_rect(Rect2(Vector2(506, 4), Vector2(78, 15)), Color("7C2D12"))
		_draw_text_safe(Vector2(512, 15), "LAG %dms" % int(round(ping_ms)), 8, Color("FEF3C7"))

	# 8x4 Battlefield Grid
	var preview_cells: Array[Vector2i] = []
	if wheel_active:
		for u: Dictionary in (bench if wheel_source_bench >= 0 else deployed):
			if (wheel_source_bench >= 0 and bench.find(u) == wheel_source_bench) or int(u["uid"]) == wheel_source_uid:
				preview_cells = _get_attack_cells(wheel_cell, String(u["facing"]), int(u["range"]))
				break

	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			var cell := Vector2i(c, r)
			var rx: float = GRID_X + float(c) * TILE_W
			var ry: float = GRID_Y + float(r) * TILE_H
			var rect := Rect2(rx + 1.5, ry + 1.5, TILE_W - 3.0, TILE_H - 3.0)
			var is_high: bool = _is_high_ground(cell)

			var fill_c: Color = Color("1E2733") if is_high else Color("111821")
			if c == 0 and (r == 1 or r == 2):
				fill_c = Color("3B1218") # Red gate
			elif c == GRID_COLS - 1 and (r == 1 or r == 2):
				fill_c = Color("0E2E42") # Blue gate
			draw_rect(rect, fill_c)

			var bd_c: Color = Color("3A4656") if is_high else Color("232D3A")
			if _is_boost_tile(cell):
				bd_c = Color("FFB41E")
			elif preview_cells.has(cell):
				draw_rect(rect, Color(0.22, 0.74, 0.97, 0.24))
				bd_c = Color("38BDF8")
			draw_rect(rect, bd_c, false, 1.0)

			# Gate labels / lane chevrons
			if c == 0 and (r == 1 or r == 2):
				_draw_text_safe(Vector2(rx + 11, ry + 27), "红门", 10, Color("E2001A"))
			elif c == GRID_COLS - 1 and (r == 1 or r == 2):
				_draw_text_safe(Vector2(rx + 11, ry + 27), "蓝门", 10, Color("38BDF8"))
			elif not is_high and c > 0 and c < GRID_COLS - 1:
				_draw_text_safe(Vector2(rx + 23, ry + 27), "›", 12, Color(0.28, 0.35, 0.44, 0.65))

	# Deployed Operators
	for u: Dictionary in deployed:
		var uc: Vector2i = Vector2i(u["cell"])
		var tc: Vector2 = _tile_center(uc)
		var card := Rect2(tc.x - 21.0, tc.y - 18.0, 42.0, 36.0)
		var is_down: bool = float(u["redeploy_cd"]) > 0.0
		draw_rect(card, Color(0.10, 0.12, 0.15, 0.72) if is_down else Color(u["color"]))
		var rim_c: Color = Color("FFB41E") if int(u["star"]) >= 2 else Color(u["accent"])
		draw_rect(card, rim_c, false, 2.0 if int(u["star"]) >= 2 else 1.2)
		_draw_text_safe(Vector2(card.position.x + 3, card.position.y + 15), String(u["name"]), 10, Color("F4F6F8"))
		_draw_text_safe(Vector2(card.position.x + 3, card.position.y + 26), "★%d" % int(u["star"]), 8, Color("FFB41E") if int(u["star"]) >= 2 else Color("D0D6DC"))
		if not String(u.get("equip", "")).is_empty():
			draw_circle(Vector2(card.position.x + 36, card.position.y + 6), 3.0, Color("FFB41E"))
		# HP & SP bars
		var hpr: float = clampf(float(u["hp"]) / maxf(1.0, float(u["hp_max"])), 0.0, 1.0)
		var spr: float = clampf(float(u["sp"]) / maxf(1.0, float(u["sp_max"])), 0.0, 1.0)
		draw_rect(Rect2(card.position.x + 2, card.position.y + 30, 38.0 * hpr, 2.5), Color("45D882"))
		draw_rect(Rect2(card.position.x + 2, card.position.y + 33, 38.0 * spr, 2.0), Color("FFB41E"))

	# Enemies
	for e: Dictionary in enemies:
		var ep := Vector2(GRID_X + (float(e["x"]) + 0.5) * TILE_W, GRID_Y + (float(e["y"]) + 0.5) * TILE_H)
		var rad: float = 11.0 if bool(e["is_boss"]) else 7.0
		var ecol: Color = Color("E2001A") if bool(e["is_boss"]) else (Color("60A5FA") if float(e["slow_timer"]) > 0.0 else Color("F87171"))
		draw_circle(ep, rad, ecol)
		draw_circle(ep, rad, Color("06080B"), false, 1.2)
		var ehpr: float = clampf(float(e["hp"]) / maxf(1.0, float(e["hp_max"])), 0.0, 1.0)
		draw_rect(Rect2(ep.x - rad, ep.y - rad - 5, rad * 2.0 * ehpr, 3.0), Color("E2001A"))

	# Projectiles & Effects
	for pr: Dictionary in projectiles:
		draw_line(Vector2(pr["from"]), Vector2(pr["to"]), Color(pr["color"]), 2.2)
	for fx: Dictionary in effects:
		if fx.has("from"):
			draw_line(Vector2(fx["from"]), Vector2(fx["to"]), Color(fx["color"]), 2.8)
		elif fx.has("pos"):
			draw_arc(Vector2(fx["pos"]), float(fx["radius"]), 0.0, TAU, 18, Color(fx["color"]), 2.0)

	# 4-Way Deployment Facing Wheel overlay
	if wheel_active:
		var wc: Vector2 = _tile_center(wheel_cell)
		draw_circle(wc, 36.0, Color(0.03, 0.05, 0.08, 0.86))
		draw_arc(wc, 36.0, 0.0, TAU, 24, Color("38BDF8"), 1.6)
		_draw_text_safe(wc + Vector2(-5, -18), "▲", 11, Color("F4F6F8"))
		_draw_text_safe(wc + Vector2(-5, 28), "▼", 11, Color("F4F6F8"))
		_draw_text_safe(wc + Vector2(-28, 4), "◀", 11, Color("F4F6F8"))
		_draw_text_safe(wc + Vector2(18, 4), "▶", 11, Color("F4F6F8"))
		_draw_text_safe(wc + Vector2(-13, 4), "朝向", 9, Color("FFB41E"))

	# Right Tactical Sidebar: Alliance Synergies & Equipment Chips (x=454..586, y=28..212)
	draw_rect(Rect2(Vector2(454, 28), Vector2(130, 184)), Color("0E141B"))
	draw_rect(Rect2(Vector2(454, 28), Vector2(130, 184)), Color("28323E"), false, 1.0)
	_draw_text_safe(Vector2(462, 43), "盟约层数", 10, Color("A2B3C0"))
	var acounts: Dictionary = _get_alliance_counts()
	var ay: float = 60.0
	for aname: String in ["铁卫", "突击", "鹰眼", "秘术"]:
		var cnt: int = int(acounts.get(aname, 0))
		var acol: Color = Color(ALLIANCE_INFO[aname]["color"]) if cnt >= 2 else Color("767D85")
		draw_rect(Rect2(Vector2(462, ay - 9), Vector2(6, 10)), acol)
		_draw_text_safe(Vector2(474, ay), "%s  %d/2" % [aname, cnt], 10, Color("F4F6F8") if cnt >= 2 else Color("8B95A1"))
		ay += 20.0

	_draw_text_safe(Vector2(462, 148), "装备区 (点装)", 9, Color("A2B3C0"))
	for ei in range(equip_bag.size()):
		var eq: Dictionary = equip_bag[ei]
		var er := Rect2(Vector2(458 + float(ei) * 41.0, 158), Vector2(37, 46))
		draw_rect(er, Color("1A2430") if selected_equip_idx != ei else Color("2C3E50"))
		draw_rect(er, Color(eq["color"]), false, 1.6 if selected_equip_idx == ei else 1.0)
		_draw_text_safe(Vector2(er.position.x + 5, er.position.y + 18), String(eq["name"]), 9, Color("F4F6F8"))
		_draw_text_safe(Vector2(er.position.x + 2, er.position.y + 34), String(eq["desc"]), 7, Color(eq["color"]))

	# Bottom Dispatch Center (y=218..326)
	# Bench (x=8..162)
	draw_rect(Rect2(Vector2(8, 218), Vector2(154, 108)), Color("0E141B"))
	draw_rect(Rect2(Vector2(8, 218), Vector2(154, 108)), Color("28323E"), false, 1.0)
	_draw_text_safe(Vector2(14, 232), "整备区 (%d/%d)" % [bench.size(), MAX_BENCH], 9, Color("A2B3C0"))
	for bi in range(bench.size()):
		var bu: Dictionary = bench[bi]
		var br := Rect2(Vector2(11 + float(bi) * 30.0, 238), Vector2(27, 80))
		draw_rect(br, Color(bu["color"]))
		draw_rect(br, Color("38BDF8") if selected_bench_idx == bi else Color(bu["accent"]), false, 2.0 if selected_bench_idx == bi else 1.0)
		_draw_text_safe(Vector2(br.position.x + 2, br.position.y + 20), String(bu["name"]).substr(0, 1), 10, Color("F4F6F8"))
		_draw_text_safe(Vector2(br.position.x + 2, br.position.y + 36), String(bu["name"]).substr(1, 1), 10, Color("F4F6F8"))
		_draw_text_safe(Vector2(br.position.x + 3, br.position.y + 62), "★%d" % int(bu["star"]), 8, Color("FFB41E"))

	# Shop cards (x=168..448)
	draw_rect(Rect2(Vector2(168, 218), Vector2(280, 108)), Color("0E141B"))
	draw_rect(Rect2(Vector2(168, 218), Vector2(280, 108)), Color("28323E"), false, 1.0)
	_draw_text_safe(Vector2(174, 232), "招募商店 (点击招募 · 3合1精锐)", 9, Color("A2B3C0"))
	for si in range(shop_offers.size()):
		var off: Dictionary = shop_offers[si]
		var sr := Rect2(Vector2(172 + float(si) * 69.0, 238), Vector2(65, 80))
		if bool(off["bought"]):
			draw_rect(sr, Color("090C10"))
			_draw_text_safe(Vector2(sr.position.x + 14, sr.position.y + 44), "已募", 9, Color("475569"))
		else:
			draw_rect(sr, Color(off["color"]))
			draw_rect(sr, Color(off["accent"]), false, 1.2)
			_draw_text_safe(Vector2(sr.position.x + 6, sr.position.y + 18), String(off["name"]), 11, Color("F4F6F8"))
			_draw_text_safe(Vector2(sr.position.x + 6, sr.position.y + 34), String(off["role"]), 9, Color("D0D6DC"))
			_draw_text_safe(Vector2(sr.position.x + 6, sr.position.y + 50), String(off["alliance"]), 8, Color(off["accent"]))
			_draw_text_safe(Vector2(sr.position.x + 6, sr.position.y + 70), "¥%d" % int(off["cost"]), 10, Color("FFB41E"))

	# Right Action Buttons (x=454..584)
	var start_lbl: String = ("2× 加速" if not combat_speed_2x else "1× 正常") if phase == "COMBAT" else "开始作战"
	draw_rect(Rect2(Vector2(454, 220), Vector2(130, 38)), Color("4C5E6C") if phase == "COMBAT" else Color("B45309"))
	draw_rect(Rect2(Vector2(454, 220), Vector2(130, 38)), Color("F4F6F8"), false, 1.0)
	_draw_text_safe(Vector2(454, 244), start_lbl, 12, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 130)

	draw_rect(Rect2(Vector2(454, 264), Vector2(62, 26)), Color("1E293B"))
	draw_rect(Rect2(Vector2(454, 264), Vector2(62, 26)), Color("4C5E6C"), false, 1.0)
	_draw_text_safe(Vector2(454, 281), "刷新¥2", 9, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 62)

	draw_rect(Rect2(Vector2(522, 264), Vector2(62, 26)), Color("1E3A5F") if shop_frozen else Color("1E293B"))
	draw_rect(Rect2(Vector2(522, 264), Vector2(62, 26)), Color("38BDF8") if shop_frozen else Color("4C5E6C"), false, 1.0)
	_draw_text_safe(Vector2(522, 281), "已冻" if shop_frozen else "冻结", 9, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 62)

	draw_rect(Rect2(Vector2(454, 296), Vector2(130, 28)), Color("1E293B"))
	draw_rect(Rect2(Vector2(454, 296), Vector2(130, 28)), Color("45D882") if max_deploy < 6 else Color("475569"), false, 1.0)
	_draw_text_safe(Vector2(454, 314), "升级调度 ¥4" if max_deploy < 6 else "调度已满级", 10, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 130)

	# Transient notification banner
	if banner_timer > 0.0 and not banner_text.is_empty():
		draw_rect(Rect2(Vector2(140, 32), Vector2(210, 22)), Color(0.05, 0.08, 0.12, 0.92))
		draw_rect(Rect2(Vector2(140, 32), Vector2(210, 22)), Color("FFB41E"), false, 1.0)
		_draw_text_safe(Vector2(140, 47), banner_text, 10, Color("FFB41E"), HORIZONTAL_ALIGNMENT_CENTER, 210)

	# Power blackout overlay
	if not is_powered:
		draw_rect(Rect2(Vector2.ZERO, Vector2(ARENA_W, ARENA_H)), Color(0.02, 0.03, 0.05, 0.84))
		_draw_text_safe(Vector2(0, ARENA_H * 0.46), "NO POWER · 断电暂停", 20, Color("E2001A"), HORIZONTAL_ALIGNMENT_CENTER, ARENA_W)
		_draw_text_safe(Vector2(0, ARENA_H * 0.56), "请插回排插 [C] 或复位断路器 [R]", 12, Color("D0D6DC"), HORIZONTAL_ALIGNMENT_CENTER, ARENA_W)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fake_calculus_slide(rect_sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, rect_sz), Color(0.95, 0.96, 0.98))
	draw_rect(Rect2(Vector2.ZERO, Vector2(rect_sz.x, 38.0)), Color(0.11, 0.25, 0.44))
	_draw_text_safe(Vector2(16.0, 25.0), "高等数学 · 微积分复习 — 定积分换元法", 15, Color(0.96, 0.98, 1.0))
	_draw_text_safe(Vector2(24.0, 88.0), "定理 4.2 (第二类换元积分法):", 14, Color(0.12, 0.20, 0.32))
	draw_rect(Rect2(Vector2(24.0, 104.0), Vector2(rect_sz.x - 48.0, 64.0)), Color(0.89, 0.92, 0.97))
	_draw_text_safe(Vector2(42.0, 142.0), "∫ f(x) dx = ∫ f(φ(t)) · φ'(t) dt   (x = φ(t))", 18, Color(0.08, 0.18, 0.38))
	_draw_text_safe(Vector2(24.0, 206.0), "例题: 令 x = a sin t,  dx = a cos t dt", 14, Color(0.22, 0.28, 0.36))
	_draw_text_safe(Vector2(24.0, 246.0), "状态: [老板键伪装中 · 老师怀疑快速下降]", 13, Color(0.08, 0.56, 0.38))
