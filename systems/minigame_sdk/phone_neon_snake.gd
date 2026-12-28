class_name PhoneNeonSnake
extends MiniGameBase

## SIGNAL SNAKE — Snappy offline neon arcade snake embedded in the Smartphone device.
## Completely IMMUNE to campus Wi-Fi lag and packet loss!

const GRID_W: int = 14
const GRID_H: int = 16
const STEP_INTERVAL_BASE: float = 0.145

var snake: Array[Vector2i] = []
var dir: Vector2i = Vector2i.RIGHT
var next_dir: Vector2i = Vector2i.RIGHT
var food: Vector2i = Vector2i(9, 7)
var bonus_chip: Vector2i = Vector2i(-1, -1)
var bonus_timer: float = 0.0
var move_accum: float = 0.0
var crashed: bool = false
var crash_timer: float = 0.0
var foods_eaten: int = 0
var elapsed: float = 0.0


func _ready() -> void:
	super._ready()
	restart_game()


func restart_game() -> void:
	game_score = 0
	foods_eaten = 0
	snake = [Vector2i(6, 8), Vector2i(5, 8), Vector2i(4, 8)]
	dir = Vector2i.RIGHT
	next_dir = Vector2i.RIGHT
	move_accum = 0.0
	crashed = false
	crash_timer = 0.0
	bonus_chip = Vector2i(-1, -1)
	bonus_timer = 0.0
	_spawn_food()
	queue_redraw()


func place_food_at(cell: Vector2i) -> void:
	food = Vector2i(clampi(cell.x, 0, GRID_W - 1), clampi(cell.y, 0, GRID_H - 1))
	queue_redraw()


func queue_direction(new_dir: Vector2i) -> void:
	if new_dir == Vector2i.ZERO:
		return
	# Prevent direct 180-degree reversal
	if new_dir + dir == Vector2i.ZERO:
		return
	next_dir = new_dir


func get_debug_state() -> Dictionary:
	return {
		"score": game_score,
		"length": snake.size(),
		"head": snake[0] if not snake.is_empty() else Vector2i.ZERO,
		"food": food,
		"crashed": crashed,
		"foods_eaten": foods_eaten,
		"is_powered": is_powered,
		"is_hidden": is_hidden,
	}


func handle_key_input(event: InputEventKey) -> bool:
	if not is_focused or is_hidden or not is_powered:
		return false
	# ONLY Arrow keys (WASD is dedicated to 3D camera look & peek!)
	if event.pressed and not event.echo:
		match event.keycode:
			KEY_UP:
				queue_direction(Vector2i.UP)
				return true
			KEY_DOWN:
				queue_direction(Vector2i.DOWN)
				return true
			KEY_LEFT:
				queue_direction(Vector2i.LEFT)
				return true
			KEY_RIGHT:
				queue_direction(Vector2i.RIGHT)
				return true
			KEY_SPACE:
				if crashed:
					restart_game()
					return true
	return false


func step_game(dt: float) -> void:
	elapsed += dt
	if not is_powered or is_hidden:
		queue_redraw()
		return

	if crashed:
		crash_timer = maxf(0.0, crash_timer - dt)
		if crash_timer <= 0.0:
			restart_game()
		queue_redraw()
		return

	if bonus_chip.x >= 0:
		bonus_timer -= dt
		if bonus_timer <= 0.0:
			bonus_chip = Vector2i(-1, -1)

	# IMMUNE to Wi-Fi lag/loss! Always runs at crisp local cadence.
	move_accum += dt
	var step_int: float = maxf(0.085, STEP_INTERVAL_BASE - float(foods_eaten) * 0.004)
	while move_accum >= step_int:
		move_accum -= step_int
		_advance_snake()
		if crashed:
			break

	queue_redraw()


func _advance_snake() -> void:
	dir = next_dir
	var head: Vector2i = snake[0]
	var new_head: Vector2i = head + dir

	# Solid glowing border
	if new_head.x < 0 or new_head.x >= GRID_W or new_head.y < 0 or new_head.y >= GRID_H:
		crashed = true
		crash_timer = 1.4
		return

	# Self collision
	for i in range(snake.size() - 1):
		if snake[i] == new_head:
			crashed = true
			crash_timer = 1.4
			return

	snake.push_front(new_head)

	if new_head == food:
		foods_eaten += 1
		_award_score(25, 4, 4.5)
		_spawn_food()
		if foods_eaten % 3 == 0:
			_spawn_bonus_chip()
	elif bonus_chip.x >= 0 and new_head == bonus_chip:
		_award_score(60, 10, 9.0)
		bonus_chip = Vector2i(-1, -1)
	else:
		snake.pop_back()


func _spawn_food() -> void:
	for attempt in range(40):
		var fx: int = int(absf(sin(elapsed * 37.3 + float(attempt) * 1.9 + float(foods_eaten) * 3.1)) * float(GRID_W)) % GRID_W
		var fy: int = int(absf(cos(elapsed * 29.7 + float(attempt) * 2.7 + float(snake.size()) * 1.3)) * float(GRID_H)) % GRID_H
		var cand := Vector2i(fx, fy)
		if not snake.has(cand) and cand != bonus_chip:
			food = cand
			return
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c := Vector2i(x, y)
			if not snake.has(c):
				food = c
				return


func _spawn_bonus_chip() -> void:
	for y in range(1, GRID_H - 1):
		var x: int = (int(elapsed * 11.0) + y * 5) % GRID_W
		var cand := Vector2i(x, y)
		if not snake.has(cand) and cand != food:
			bonus_chip = cand
			bonus_timer = 7.0
			return


func _draw() -> void:
	var rect_sz: Vector2 = size
	if rect_sz.x <= 4.0 or rect_sz.y <= 4.0:
		return

	if is_hidden:
		_draw_fake_vocab_card(rect_sz)
		return

	# Deep OLED titanium-slate phone display + authentic iOS 27 status bar flanking Dynamic Island
	draw_rect(Rect2(Vector2.ZERO, rect_sz), Color("050608"))

	if rect_sz.y > 500.0:
		# iOS 27 Status bar (left: time, right: 5G + battery pill)
		_draw_text_safe(Vector2(26.0, 28.0), "17:20", 13, Color("F4F6F8"))
		_draw_text_safe(Vector2(rect_sz.x - 84.0, 28.0), "5G", 11, Color("D0D6DC"))
		draw_rect(Rect2(Vector2(rect_sz.x - 54.0, 17.0), Vector2(26.0, 12.0)), Color("D0D6DC"), false, 1.5)
		draw_rect(Rect2(Vector2(rect_sz.x - 27.0, 20.0), Vector2(2.0, 6.0)), Color("D0D6DC"))
		draw_rect(Rect2(Vector2(rect_sz.x - 52.0, 19.0), Vector2(21.0, 8.0)), Color("45D882"))

	# Header bar sitting cleanly BELOW the iPhone 16 Pro Dynamic Island pill
	var island_clear_y: float = 52.0 if rect_sz.y > 500.0 else (34.0 if rect_sz.y > 360.0 else 28.0)
	var header_h: float = 28.0 if rect_sz.y > 500.0 else 20.0
	var hdr_font: int = 14 if rect_sz.y > 500.0 else 10
	draw_rect(Rect2(Vector2(0.0, island_clear_y), Vector2(rect_sz.x, header_h)), Color(0.06, 0.08, 0.11, 0.90))
	_draw_text_safe(Vector2(18.0, island_clear_y + header_h * 0.72), "SNAKE %04d" % game_score, hdr_font, Color("F4F6F8"))
	# Offline immune pill
	var pill_w: float = 72.0 if rect_sz.y > 500.0 else 50.0
	draw_rect(Rect2(Vector2(rect_sz.x - pill_w - 16.0, island_clear_y + 5.0), Vector2(pill_w, header_h - 10.0)), Color(0.09, 0.24, 0.17, 0.95))
	_draw_text_safe(Vector2(rect_sz.x - pill_w - 8.0, island_clear_y + header_h * 0.70), "OFFLINE", 11 if rect_sz.y > 500.0 else 8, Color("45D882"))

	# Playfield rect (spacious large-cell grid in middle, clean clearance for glass D-pad + Home Indicator below)
	var pad_x: float = 16.0 if rect_sz.y > 500.0 else 9.0
	var bottom_reserve: float = 152.0 if rect_sz.y > 500.0 else (96.0 if rect_sz.y > 360.0 else 18.0)
	var field_pos := Vector2(pad_x, island_clear_y + header_h + 8.0)
	var field_sz := Vector2(rect_sz.x - pad_x * 2.0, maxf(60.0, rect_sz.y - field_pos.y - bottom_reserve))
	var cell_w: float = field_sz.x / float(GRID_W)
	var cell_h: float = field_sz.y / float(GRID_H)

	# Grid lines
	var grid_col := Color(0.16, 0.20, 0.24, 0.45)
	for x in range(GRID_W + 1):
		var lx: float = field_pos.x + float(x) * cell_w
		draw_line(Vector2(lx, field_pos.y), Vector2(lx, field_pos.y + field_sz.y), grid_col, 1.0)
	for y in range(GRID_H + 1):
		var ly: float = field_pos.y + float(y) * cell_h
		draw_line(Vector2(field_pos.x, ly), Vector2(field_pos.x + field_sz.x, ly), grid_col, 1.0)

	# Crisp hairline border
	draw_rect(Rect2(field_pos, field_sz), Color(0.49, 0.56, 0.62, 0.60), false, 1.2)

	# Data-packet apple food (pulsing Leica-red/rose)
	var pulse: float = 0.85 + sin(elapsed * 7.0) * 0.15
	var f_center := field_pos + Vector2((float(food.x) + 0.5) * cell_w, (float(food.y) + 0.5) * cell_h)
	var f_rad: float = minf(cell_w, cell_h) * 0.36 * pulse
	draw_circle(f_center, f_rad, Color("E2001A"))
	draw_circle(f_center + Vector2(-f_rad * 0.25, -f_rad * 0.25), f_rad * 0.25, Color(1.0, 0.72, 0.76))

	# Golden 2x turbo chip
	if bonus_chip.x >= 0:
		var b_rect := Rect2(
			field_pos + Vector2(float(bonus_chip.x) * cell_w + 1.5, float(bonus_chip.y) * cell_h + 1.5),
			Vector2(cell_w - 3.0, cell_h - 3.0)
		)
		draw_rect(b_rect, Color("FFB41E"))

	# Snake body & glowing emerald-white head
	for i in range(snake.size() - 1, -1, -1):
		var seg: Vector2i = snake[i]
		var s_rect := Rect2(
			field_pos + Vector2(float(seg.x) * cell_w + 1.0, float(seg.y) * cell_h + 1.0),
			Vector2(maxf(2.0, cell_w - 2.0), maxf(2.0, cell_h - 2.0))
		)
		if i == 0:
			draw_rect(s_rect, Color("F4F6F8"))
			# Directional eyes
			var ec := s_rect.get_center()
			draw_circle(ec + Vector2(dir.x, dir.y) * 1.8 + Vector2(-dir.y, dir.x) * 1.8, 1.3, Color("050608"))
			draw_circle(ec + Vector2(dir.x, dir.y) * 1.8 - Vector2(-dir.y, dir.x) * 1.8, 1.3, Color("050608"))
		else:
			var t: float = float(i) / maxf(1.0, float(snake.size()))
			draw_rect(s_rect, Color(lerpf(0.27, 0.16, t), lerpf(0.85, 0.56, t), lerpf(0.51, 0.39, t)))

	if not is_powered:
		draw_rect(Rect2(Vector2.ZERO, rect_sz), Color(0.02, 0.03, 0.04, 0.84))
		_draw_text_safe(Vector2(0.0, rect_sz.y * 0.48), "电量耗尽", 13, Color("E2001A"), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)
	elif crashed:
		draw_rect(Rect2(Vector2.ZERO, rect_sz), Color(0.04, 0.02, 0.02, 0.78))
		_draw_text_safe(Vector2(0.0, rect_sz.y * 0.45), "CRASHED", 14, Color("FFB41E"), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)
		_draw_text_safe(Vector2(0.0, rect_sz.y * 0.54), "自动重开 / [Space]", 9, Color("D0D6DC"), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)

	if rect_sz.y > 500.0:
		# Sleek iOS 27 tactile Liquid Glass D-pad rendered directly on the 3D iPhone screen
		var dpad_y: float = rect_sz.y - 128.0
		var labels: Array[String] = ["◀", "▲", "▼", "▶"]
		var bw: float = 68.0
		var gap: float = 12.0
		var start_x: float = (rect_sz.x - (bw * 4.0 + gap * 3.0)) * 0.5
		for bi in range(4):
			var br := Rect2(Vector2(start_x + float(bi) * (bw + gap), dpad_y), Vector2(bw, 56.0))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.11, 0.14, 0.18, 0.85)
			sb.border_color = Color(0.64, 0.71, 0.78, 0.35)
			sb.border_width_left = 1
			sb.border_width_right = 1
			sb.border_width_top = 1
			sb.border_width_bottom = 1
			sb.corner_radius_top_left = 14
			sb.corner_radius_top_right = 14
			sb.corner_radius_bottom_left = 14
			sb.corner_radius_bottom_right = 14
			draw_style_box(sb, br)
			_draw_text_safe(Vector2(br.position.x, br.position.y + 36.0), labels[bi], 20, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, bw)
		_draw_text_safe(Vector2(0.0, rect_sz.y - 46.0), "方向键或点击按键控蛇 · 离线免延迟", 11, Color("767D85"), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)

	if is_focused:
		draw_rect(Rect2(Vector2(1.0, 1.0), rect_sz - Vector2(2.0, 2.0)), Color(0.635, 0.702, 0.753, 0.35), false, 1.2)


func _draw_fake_vocab_card(rect_sz: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, rect_sz), Color(0.95, 0.96, 0.97))
	draw_rect(Rect2(Vector2(0.0, 28.0), Vector2(rect_sz.x, 22.0)), Color("282B30"))
	_draw_text_safe(Vector2(8.0, 43.0), "英语核心词汇 · Unit 4", 10, Color("F4F6F8"))

	_draw_text_safe(Vector2(0.0, rect_sz.y * 0.42), "resilience", 16, Color("0C0F14"), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)
	_draw_text_safe(Vector2(0.0, rect_sz.y * 0.52), "[n.] 弹性；恢复力", 11, Color("4C5E6C"), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)
	draw_rect(Rect2(Vector2(12.0, rect_sz.y * 0.60), Vector2(rect_sz.x - 24.0, 22.0)), Color(0.87, 0.90, 0.92))
	_draw_text_safe(Vector2(0.0, rect_sz.y * 0.60 + 15.0), "老板键伪装中", 10, Color("45D882"), HORIZONTAL_ALIGNMENT_CENTER, rect_sz.x)
