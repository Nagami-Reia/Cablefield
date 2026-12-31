class_name LaptopSpaceShooter
extends MiniGameBase

## STAR BREAKER — Responsive pixel-art space shooter embedded in the Laptop device.
## Affected by power blackout, thermal throttling, and campus Wi-Fi lag/packet loss.

const ARENA_W: float = 320.0
const ARENA_H: float = 190.0
const PLAYER_Y: float = 166.0

var player_x: float = 160.0
var move_dir: float = 0.0
var auto_fire: bool = true
var fire_cooldown: float = 0.0
var lives: int = 3
var combo: int = 1
var combo_timer: float = 0.0
var wave: int = 1
var elapsed: float = 0.0

var stars: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var enemy_dir: float = 1.0
var enemy_shoot_timer: float = 1.1
var player_bullets: Array[Vector2] = []
var enemy_bullets: Array[Vector2] = []
var bunkers: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var lag_stutter_timer: float = 0.0
var lag_visual_flash: float = 0.0
var game_over_timer: float = 0.0
var enemy_kills: int = 0


func _ready() -> void:
	super._ready()
	_init_stars()
	restart_game()


func _init_stars() -> void:
	stars.clear()
	for i in range(42):
		stars.append({
			"x": fmod(float(i) * 73.1 + 17.0, ARENA_W),
			"y": fmod(float(i) * 41.7 + 9.0, ARENA_H),
			"speed": 10.0 + float(i % 4) * 9.0,
			"size": 1.0 if i % 3 != 0 else 2.0,
		})


func restart_game() -> void:
	game_score = 0
	enemy_kills = 0
	lives = 3
	combo = 1
	combo_timer = 0.0
	wave = 1
	player_x = ARENA_W * 0.5
	fire_cooldown = 0.0
	game_over_timer = 0.0
	player_bullets.clear()
	enemy_bullets.clear()
	particles.clear()
	_spawn_bunkers()
	_spawn_wave()
	queue_redraw()


func _spawn_bunkers() -> void:
	bunkers.clear()
	for cx in [78.0, 160.0, 242.0]:
		bunkers.append({
			"x": cx,
			"y": 144.0,
			"w": 28.0,
			"h": 9.0,
			"hp": 4,
		})


func _spawn_wave() -> void:
	enemies.clear()
	enemy_dir = 1.0
	var rows: int = 3
	var cols: int = 7
	var start_x: float = 54.0
	var start_y: float = 34.0
	var dx: float = 34.0
	var dy: float = 20.0
	for r in range(rows):
		for c in range(cols):
			enemies.append({
				"x": start_x + float(c) * dx,
				"y": start_y + float(r) * dy,
				"row": r,
				"hp": 1 if r > 0 else 1,
				"w": 18.0,
				"h": 11.0,
			})
	enemy_shoot_timer = maxf(0.45, 1.15 - float(wave - 1) * 0.12)


func set_auto_fire(flag: bool) -> void:
	auto_fire = flag
	status_changed.emit("自动开火: %s" % ("开" if auto_fire else "关"))
	queue_redraw()


func toggle_auto_fire() -> bool:
	set_auto_fire(not auto_fire)
	return auto_fire


func fire_player_laser() -> void:
	if not is_powered or is_hidden:
		return
	if fire_cooldown > 0.0:
		return
	player_bullets.append(Vector2(player_x, PLAYER_Y - 10.0))
	fire_cooldown = 0.22 if perf_scale >= 0.75 else 0.34
	queue_redraw()


func spawn_test_enemy(x: float, y: float) -> void:
	enemies.append({
		"x": x,
		"y": y,
		"row": 1,
		"hp": 1,
		"w": 18.0,
		"h": 11.0,
	})
	queue_redraw()


func get_debug_state() -> Dictionary:
	return {
		"score": game_score,
		"kills": enemy_kills,
		"lives": lives,
		"wave": wave,
		"enemies": enemies.size(),
		"player_bullets": player_bullets.size(),
		"is_powered": is_powered,
		"is_hidden": is_hidden,
		"player_x": player_x,
	}


func handle_key_input(event: InputEventKey) -> bool:
	if not is_focused or is_hidden or not is_powered:
		return false
	if event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			fire_player_laser()
			return true
		if event.keycode == KEY_F:
			toggle_auto_fire()
			return true
	return false


func _read_live_movement() -> float:
	if not is_focused or is_hidden or not is_powered:
		return 0.0
	var dir: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir += 1.0
	return dir


func step_game(dt: float) -> void:
	elapsed += dt

	# Starfield scrolls slowly even when paused unless unpowered
	if is_powered and not is_hidden:
		for s: Dictionary in stars:
			var ny: float = float(s["y"]) + float(s["speed"]) * dt * maxf(0.35, perf_scale)
			if ny > ARENA_H:
				ny -= ARENA_H
			s["y"] = ny

	if not is_powered or is_hidden:
		queue_redraw()
		return

	if game_over_timer > 0.0:
		game_over_timer = maxf(0.0, game_over_timer - dt)
		if game_over_timer <= 0.0:
			lives = 3
			_spawn_bunkers()
			_spawn_wave()
		queue_redraw()
		return

	# Wi-Fi congestion visual/input stutter
	var lag_scale: float = 1.0
	if ping_ms >= 150.0 or packet_loss >= 0.14:
		lag_stutter_timer += dt
		if lag_stutter_timer >= 0.9:
			lag_stutter_timer = 0.0
			lag_visual_flash = 0.24
		if lag_visual_flash > 0.0:
			lag_visual_flash = maxf(0.0, lag_visual_flash - dt)
			lag_scale = 0.55

	var eff_dt: float = dt * maxf(0.45, perf_scale) * lag_scale

	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - eff_dt)

	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - dt)
		if combo_timer <= 0.0:
			combo = 1

	# Player steering
	var input_dir: float = _read_live_movement()
	if absf(input_dir) < 0.01:
		input_dir = move_dir
	player_x = clampf(player_x + input_dir * 145.0 * eff_dt, 18.0, ARENA_W - 18.0)

	# Auto-fire or Space held
	if is_focused and (auto_fire or Input.is_key_pressed(KEY_SPACE)):
		fire_player_laser()

	# Move player lasers
	var next_p_bullets: Array[Vector2] = []
	for b: Vector2 in player_bullets:
		var nb: Vector2 = b + Vector2(0.0, -210.0 * eff_dt)
		if nb.y < -8.0:
			continue
		var hit: bool = false
		for i in range(enemies.size() - 1, -1, -1):
			var e: Dictionary = enemies[i]
			var ex: float = float(e["x"])
			var ey: float = float(e["y"])
			var hw: float = float(e["w"]) * 0.62
			var hh: float = float(e["h"]) * 0.72
			if absf(nb.x - ex) <= hw and absf(nb.y - ey) <= hh:
				_spawn_explosion(Vector2(ex, ey), _enemy_color(int(e["row"])))
				var base_pts: int = 30 - int(e["row"]) * 6
				_award_score(base_pts * combo, 3 + combo, 5.5)
				enemy_kills += 1
				combo = mini(6, combo + 1)
				combo_timer = 2.6
				enemies.remove_at(i)
				hit = true
				break
		if not hit:
			next_p_bullets.append(nb)
	player_bullets = next_p_bullets

	# Move enemies horizontally and bounce down
	if enemies.is_empty():
		wave += 1
		_award_score(120, 18, 12.0)
		_spawn_wave()
	else:
		var speed: float = (20.0 + float(wave - 1) * 5.0) * eff_dt
		var min_x: float = 999.0
		var max_x: float = -999.0
		for e: Dictionary in enemies:
			var nx: float = float(e["x"]) + enemy_dir * speed
			e["x"] = nx
			min_x = minf(min_x, nx)
			max_x = maxf(max_x, nx)
		if min_x < 22.0 or max_x > ARENA_W - 22.0:
			enemy_dir = -enemy_dir
			for e: Dictionary in enemies:
				e["y"] = minf(130.0, float(e["y"]) + 6.0)

		# Enemy shoots
		enemy_shoot_timer -= eff_dt
		if enemy_shoot_timer <= 0.0:
			var shooter_idx: int = int(elapsed * 13.0) % enemies.size()
			var se: Dictionary = enemies[shooter_idx]
			enemy_bullets.append(Vector2(float(se["x"]), float(se["y"]) + 8.0))
			enemy_shoot_timer = maxf(0.42, 1.15 - float(wave - 1) * 0.1)

	# Move enemy lasers & collide with bunkers / player
	var next_e_bullets: Array[Vector2] = []
	for eb: Vector2 in enemy_bullets:
		var neb: Vector2 = eb + Vector2(0.0, 98.0 * eff_dt)
		if neb.y > ARENA_H + 8.0:
			continue
		var consumed: bool = false
		for b: Dictionary in bunkers:
			if int(b["hp"]) <= 0:
				continue
			if absf(neb.x - float(b["x"])) <= float(b["w"]) * 0.55 and absf(neb.y - float(b["y"])) <= float(b["h"]) * 0.65:
				b["hp"] = int(b["hp"]) - 1
				_spawn_explosion(neb, Color(0.28, 0.94, 0.65))
				consumed = true
				break
		if not consumed and absf(neb.x - player_x) <= 11.0 and absf(neb.y - PLAYER_Y) <= 9.0:
			_spawn_explosion(Vector2(player_x, PLAYER_Y), Color(0.98, 0.35, 0.35))
			lives -= 1
			combo = 1
			consumed = true
			if lives <= 0:
				game_over_timer = 1.6
		if not consumed:
			next_e_bullets.append(neb)
	enemy_bullets = next_e_bullets

	# Update particles
	var next_parts: Array[Dictionary] = []
	for p: Dictionary in particles:
		var life: float = float(p["life"]) - dt
		if life <= 0.0:
			continue
		p["life"] = life
		p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * dt
		next_parts.append(p)
	particles = next_parts

	queue_redraw()


func _spawn_explosion(pos: Vector2, color: Color) -> void:
	for i in range(6):
		var ang: float = float(i) * (TAU / 6.0) + elapsed
		particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * (26.0 + float(i % 2) * 18.0),
			"life": 0.28,
			"color": color,
		})


func _enemy_color(row: int) -> Color:
	match row:
		0:
			return Color(0.96, 0.34, 0.58)
		1:
			return Color(0.24, 0.88, 0.56)
		_:
			return Color(0.98, 0.64, 0.18)


func _draw() -> void:
	var rect_sz: Vector2 = size
	if rect_sz.x <= 4.0 or rect_sz.y <= 4.0:
		return

	if is_hidden:
		_draw_fake_calculus_slide(rect_sz)
		return

	var sx: float = rect_sz.x / ARENA_W
	var sy: float = rect_sz.y / ARENA_H

	# Deep OLED space background
	draw_rect(Rect2(Vector2.ZERO, rect_sz), Color("050608"))

	# Scrolling starfield
	for s: Dictionary in stars:
		var sp := Vector2(float(s["x"]) * sx, float(s["y"]) * sy)
		var sz: float = float(s["size"])
		draw_rect(Rect2(sp, Vector2(sz, sz)), Color(0.75, 0.88, 1.0, 0.62))

	# Bunkers
	for b: Dictionary in bunkers:
		var hp: int = int(b["hp"])
		if hp <= 0:
			continue
		var col := Color(0.22, 0.88, 0.62, 0.45 + float(hp) * 0.13)
		var bx: float = (float(b["x"]) - float(b["w"]) * 0.5) * sx
		var by: float = (float(b["y"]) - float(b["h"]) * 0.5) * sy
		draw_rect(Rect2(Vector2(bx, by), Vector2(float(b["w"]) * sx, float(b["h"]) * sy)), col)
		draw_rect(Rect2(Vector2(bx + 6.0 * sx, by + 5.0 * sy), Vector2(16.0 * sx, 5.0 * sy)), Color(0.035, 0.055, 0.115))

	# Enemies (crisp pixel-art aliens)
	for e: Dictionary in enemies:
		var ex: float = float(e["x"]) * sx
		var ey: float = float(e["y"]) * sy
		var ec: Color = _enemy_color(int(e["row"]))
		var wobble: float = sin(elapsed * 5.0 + float(e["x"]) * 0.08) * 1.4
		draw_rect(Rect2(Vector2(ex - 7.5 * sx, ey - 4.0 * sy + wobble), Vector2(15.0 * sx, 7.5 * sy)), ec)
		draw_rect(Rect2(Vector2(ex - 4.5 * sx, ey - 6.0 * sy + wobble), Vector2(9.0 * sx, 2.5 * sy)), ec)
		# Eyes
		draw_rect(Rect2(Vector2(ex - 4.0 * sx, ey - 1.5 * sy + wobble), Vector2(2.4 * sx, 2.4 * sy)), Color(0.04, 0.06, 0.12))
		draw_rect(Rect2(Vector2(ex + 1.6 * sx, ey - 1.5 * sy + wobble), Vector2(2.4 * sx, 2.4 * sy)), Color(0.04, 0.06, 0.12))

	# Player ship
	var px: float = player_x * sx
	var py: float = PLAYER_Y * sy
	var ship_col := Color(0.0, 0.88, 1.0) if is_powered else Color(0.45, 0.5, 0.58)
	draw_rect(Rect2(Vector2(px - 10.0 * sx, py - 2.0 * sy), Vector2(20.0 * sx, 6.0 * sy)), ship_col)
	draw_rect(Rect2(Vector2(px - 4.5 * sx, py - 6.5 * sy), Vector2(9.0 * sx, 5.0 * sy)), Color(0.76, 0.96, 1.0))
	draw_rect(Rect2(Vector2(px - 1.8 * sx, py - 10.5 * sy), Vector2(3.6 * sx, 4.5 * sy)), Color(0.98, 0.92, 0.45))

	# Lasers
	for pb: Vector2 in player_bullets:
		draw_rect(Rect2(Vector2(pb.x * sx - 1.5, pb.y * sy - 6.0), Vector2(3.0, 10.0)), Color(0.25, 0.96, 1.0))
	for eb: Vector2 in enemy_bullets:
		draw_rect(Rect2(Vector2(eb.x * sx - 1.8, eb.y * sy - 5.0), Vector2(3.6, 8.0)), Color(1.0, 0.36, 0.36))

	# Particles
	for p: Dictionary in particles:
		var pp := Vector2(p["pos"])
		var pc: Color = p["color"]
		pc.a = clampf(float(p["life"]) / 0.28, 0.0, 1.0)
		draw_rect(Rect2(Vector2(pp.x * sx - 2.0, pp.y * sy - 2.0), Vector2(4.0, 4.0)), pc)

	# Top HUD bar split cleanly LEFT and RIGHT of the centered MacBook Camera Notch
	draw_rect(Rect2(Vector2.ZERO, Vector2(rect_sz.x, 22.0)), Color(0.02, 0.03, 0.04, 0.90))
	_draw_text_safe(Vector2(10.0, 15.0), "STAR BREAKER  %05d  W%d  x%d" % [game_score, wave, combo], 11, Color("F4F6F8"))

	# Hearts (right of notch)
	for i in range(3):
		var hx: float = rect_sz.x - 16.0 - float(i) * 14.0
		var hc := Color(0.96, 0.28, 0.42) if i < lives else Color(0.25, 0.28, 0.35)
		draw_circle(Vector2(hx, 11.0), 4.2, hc)

	# Environmental overlays
	if not is_powered:
		draw_rect(Rect2(Vector2.ZERO, rect_sz), Color(0.02, 0.03, 0.06, 0.78))
		_draw_text_safe(Vector2(0.0, rect_sz.y * 0.48), "NO POWER · 断电暂停", 16, Color(0.98, 0.35, 0.35), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)
		_draw_text_safe(Vector2(0.0, rect_sz.y * 0.62), "请插回排插 [C] 或复位电闸 [R]", 11, Color(0.85, 0.88, 0.92), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)
	elif game_over_timer > 0.0:
		draw_rect(Rect2(Vector2.ZERO, rect_sz), Color(0.05, 0.01, 0.02, 0.68))
		_draw_text_safe(Vector2(0.0, rect_sz.y * 0.52), "WAVE LOST · 正在复活...", 15, Color(1.0, 0.52, 0.32), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)
	elif perf_scale < 0.78:
		draw_rect(Rect2(Vector2(6.0, 26.0), Vector2(106.0, 18.0)), Color(0.55, 0.14, 0.10, 0.88))
		_draw_text_safe(Vector2(10.0, 39.0), "OVERHEAT 降频!", 10, Color(1.0, 0.88, 0.72))

	if is_powered and (ping_ms >= 150.0 or packet_loss >= 0.14):
		var badge_col := Color(0.88, 0.28, 0.16, 0.92) if lag_visual_flash > 0.0 else Color(0.75, 0.45, 0.08, 0.82)
		draw_rect(Rect2(Vector2(rect_sz.x - 102.0, 26.0), Vector2(96.0, 18.0)), badge_col)
		_draw_text_safe(Vector2(rect_sz.x - 97.0, 39.0), "LAG %dms" % int(round(ping_ms)), 10, Color(1.0, 0.95, 0.82))

	# Subtle focus ring
	if is_focused:
		draw_rect(Rect2(Vector2(1.0, 1.0), rect_sz - Vector2(2.0, 2.0)), Color(0.635, 0.702, 0.753, 0.48), false, 1.2)


func _draw_fake_calculus_slide(rect_sz: Vector2) -> void:
	# Hilarious convincing academic slide for Boss Key!
	draw_rect(Rect2(Vector2.ZERO, rect_sz), Color(0.95, 0.96, 0.98))
	draw_rect(Rect2(Vector2.ZERO, Vector2(rect_sz.x, 32.0)), Color(0.11, 0.25, 0.44))
	_draw_text_safe(Vector2(12.0, 21.0), "高等数学 · 微积分复习 — 定积分换元法", 13, Color(0.96, 0.98, 1.0))

	_draw_text_safe(Vector2(16.0, 62.0), "定理 4.2 (第二类换元积分法):", 12, Color(0.12, 0.20, 0.32))
	draw_rect(Rect2(Vector2(16.0, 74.0), Vector2(rect_sz.x - 32.0, 44.0)), Color(0.89, 0.92, 0.97))
	_draw_text_safe(Vector2(26.0, 100.0), "∫ f(x) dx = ∫ f(φ(t)) · φ'(t) dt   (x = φ(t))", 13, Color(0.08, 0.18, 0.38))

	_draw_text_safe(Vector2(16.0, 142.0), "例题: 令 x = a sin t,  dx = a cos t dt", 11, Color(0.22, 0.28, 0.36))
	_draw_text_safe(Vector2(16.0, 162.0), "状态: [老板键伪装中 · 老师怀疑快速下降]", 11, Color(0.08, 0.56, 0.38))
	draw_rect(Rect2(Vector2(1.0, 1.0), rect_sz - Vector2(2.0, 2.0)), Color(0.10, 0.72, 0.48, 0.9), false, 2.0)
