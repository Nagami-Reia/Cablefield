class_name MacOSDesktop
extends Control

## Complete macOS Sequoia/Sonoma-inspired Desktop OS (1024x640) rendered into a SubViewport
## and mapped directly onto the 3D MacBook Pro 14" screen on the classroom desk.

signal safari_reload_requested
signal focus_zoom_requested
signal app_changed(app_id: String)

const OS_W: float = 1024.0
const OS_H: float = 640.0
const MENU_H: float = 28.0
const NOTCH_X0: float = 452.0
const NOTCH_X1: float = 572.0

# Window geometry in logical 1024x640 pixels
const WIN_X: float = 28.0
const WIN_Y: float = 36.0
const WIN_W: float = 968.0
const WIN_H: float = 532.0
const TITLEBAR_H: float = 28.0
const SAFARI_TOOLBAR_H: float = 38.0

const DOCK_APPS: Array[Dictionary] = [
	{"id": "finder", "label": "访达", "short": "访", "color": Color("2563EB"), "accent": Color("93C5FD")},
	{"id": "safari", "label": "Safari", "short": "S", "color": Color("0284C7"), "accent": Color("E0F2FE")},
	{"id": "keynote", "label": "Keynote", "short": "K", "color": Color("1D4ED8"), "accent": Color("BFDBFE")},
	{"id": "monitor", "label": "活动监视器", "short": "M", "color": Color("0F766E"), "accent": Color("6EE7B7")},
	{"id": "terminal", "label": "终端", "short": ">_", "color": Color("18181B"), "accent": Color("45D882")},
	{"id": "settings", "label": "系统设置", "short": "⚙", "color": Color("475569"), "accent": Color("CBD5E1")},
]

var font: Font = null
var active_app: String = "safari" # "finder", "safari", "keynote", "monitor", "terminal", "settings", "desktop"
var prev_app_before_boss: String = "safari"
var boss_key_active: bool = false
var apple_menu_open: bool = false
var safari_url_online: bool = true
var keynote_slide_idx: int = 1
var window_maximized: bool = false

# Live Cablefield telemetry mirrored inside macOS
var is_powered: bool = true
var battery_pct: float = 92.0
var thermal_c: float = 48.0
var wifi_ping_ms: float = 65.0
var wifi_loss_pct: float = 4.0
var grid_amps: float = 8.4
var grid_cap: float = 15.0
var clock_text: String = "周一 17:20"
var upgrades: Dictionary = {}
var terminal_logs: Array[String] = []
var ping_history: Array[float] = []
var load_history: Array[float] = []
var hist_accum: float = 0.0
var elapsed: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(OS_W, OS_H)
	size = Vector2(OS_W, OS_H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if font == null:
		font = HudTheme.create_cjk_font()
	terminal_logs = [
		"xue@MacBook-Pro Stronghold-Protocol % node server/index.js",
		"[SP:Alliance] Stronghold Protocol v0.4.2 ready",
		"[SP:Alliance] Listening on http://localhost:3000",
		"[CampusNet] Proxy tunnel attached to room 3-B",
	]
	for _i in range(28):
		ping_history.append(62.0)
		load_history.append(0.45)


func set_font(custom_font: Font) -> void:
	if custom_font != null:
		font = custom_font
	queue_redraw()


func set_active_app(app_id: String) -> void:
	active_app = app_id
	apple_menu_open = false
	app_changed.emit(app_id)
	queue_redraw()


func is_safari_front() -> bool:
	return (not boss_key_active) and active_app == "safari" and is_powered


func set_boss_key(flag: bool) -> void:
	if flag == boss_key_active:
		return
	boss_key_active = flag
	if flag:
		if active_app != "keynote":
			prev_app_before_boss = active_app
		active_app = "keynote"
		keynote_slide_idx = 1
	else:
		active_app = prev_app_before_boss if not prev_app_before_boss.is_empty() else "safari"
	app_changed.emit(active_app)
	queue_redraw()


func set_server_online(online: bool) -> void:
	safari_url_online = online
	queue_redraw()


func push_terminal_log(line: String) -> void:
	if line.is_empty():
		return
	if not terminal_logs.is_empty() and terminal_logs[terminal_logs.size() - 1] == line:
		return
	terminal_logs.append(line)
	if terminal_logs.size() > 14:
		terminal_logs.pop_front()
	queue_redraw()


func sync_telemetry(
	powered: bool,
	bat: float,
	temp: float,
	ping: float,
	loss: float,
	amps: float,
	cap: float,
	upg: Dictionary,
	dt: float
) -> void:
	elapsed += dt
	is_powered = powered
	battery_pct = bat
	thermal_c = temp
	wifi_ping_ms = ping
	wifi_loss_pct = loss * 100.0
	grid_amps = amps
	grid_cap = maxf(0.1, cap)
	upgrades = upg

	hist_accum += dt
	if hist_accum >= 0.35:
		hist_accum = 0.0
		ping_history.append(clampf(ping, 15.0, 450.0))
		if ping_history.size() > 36:
			ping_history.pop_front()
		load_history.append(clampf(amps / maxf(0.1, cap), 0.0, 1.0))
		if load_history.size() > 36:
			load_history.pop_front()

	var secs: int = int(elapsed)
	clock_text = "周一 %02d:%02d" % [17, 20 + ((secs / 60) % 40)]
	queue_redraw()


func get_safari_viewport_norm_rect() -> Rect2:
	var wy: float = WIN_Y + TITLEBAR_H + SAFARI_TOOLBAR_H
	var wh: float = WIN_H - TITLEBAR_H - SAFARI_TOOLBAR_H
	return Rect2(
		(WIN_X + 2.0) / OS_W,
		wy / OS_H,
		(WIN_W - 4.0) / OS_W,
		(wh - 2.0) / OS_H
	)


func handle_virtual_click(uv: Vector2) -> void:
	if uv.x < 0.0 or uv.y < 0.0 or uv.x > 1.0 or uv.y > 1.0:
		return
	var p := Vector2(uv.x * OS_W, uv.y * OS_H)
	_process_click(p)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_process_click(mb.position)


func _process_click(p: Vector2) -> void:
	if not is_powered:
		return

	# 1. Top Menu Bar Apple button
	if p.y <= MENU_H:
		if p.x <= 42.0:
			apple_menu_open = not apple_menu_open
			queue_redraw()
			return
		apple_menu_open = false
		queue_redraw()
		return

	# Apple dropdown options
	if apple_menu_open and p.x >= 8.0 and p.x <= 168.0 and p.y >= MENU_H and p.y <= MENU_H + 92.0:
		if p.y < MENU_H + 30.0:
			set_active_app("settings")
		elif p.y < MENU_H + 60.0:
			set_boss_key(true)
		else:
			set_active_app("desktop")
		return
	apple_menu_open = false

	# 2. Floating Bottom Dock (y=576..634)
	if p.y >= 574.0 and p.y <= 636.0:
		var dock_x0: float = 286.0
		var slot_w: float = 64.0
		for i in range(DOCK_APPS.size()):
			var sx: float = dock_x0 + float(i) * slot_w
			if p.x >= sx and p.x < sx + slot_w:
				boss_key_active = false
				set_active_app(String(DOCK_APPS[i]["id"]))
				return
		return

	# 3. Window Traffic Lights & Controls
	if active_app != "desktop" and p.x >= WIN_X and p.x <= WIN_X + WIN_W and p.y >= WIN_Y and p.y <= WIN_Y + WIN_H:
		if p.y <= WIN_Y + TITLEBAR_H:
			# Red close / Yellow minimize / Green zoom
			if p.distance_to(Vector2(WIN_X + 18, WIN_Y + 14)) <= 9.0:
				set_active_app("desktop")
				return
			if p.distance_to(Vector2(WIN_X + 38, WIN_Y + 14)) <= 9.0:
				set_active_app("desktop")
				return
			if p.distance_to(Vector2(WIN_X + 58, WIN_Y + 14)) <= 9.0:
				window_maximized = not window_maximized
				queue_redraw()
				return

		# Safari toolbar buttons
		if active_app == "safari" and p.y >= WIN_Y + TITLEBAR_H and p.y <= WIN_Y + TITLEBAR_H + SAFARI_TOOLBAR_H:
			if p.x >= WIN_X + WIN_W - 156.0 and p.x <= WIN_X + WIN_W - 84.0:
				safari_reload_requested.emit()
				return
			if p.x >= WIN_X + WIN_W - 78.0 and p.x <= WIN_X + WIN_W - 10.0:
				focus_zoom_requested.emit()
				return

		# Finder file icons
		if active_app == "finder" and p.x >= WIN_X + 210.0 and p.y >= WIN_Y + TITLEBAR_H + 24.0:
			var col: int = int((p.x - (WIN_X + 220.0)) / 140.0)
			if col == 0:
				boss_key_active = false
				set_active_app("safari")
			elif col == 1:
				set_active_app("keynote")
			elif col == 2:
				set_active_app("monitor")
			elif col == 3:
				set_active_app("terminal")
			return

		# Keynote slide thumbnails
		if active_app == "keynote" and p.x <= WIN_X + 190.0 and p.y >= WIN_Y + TITLEBAR_H + 16.0:
			var si: int = clampi(int((p.y - (WIN_Y + TITLEBAR_H + 20.0)) / 106.0), 0, 3)
			keynote_slide_idx = si
			queue_redraw()
			return


func _draw_txt(pos: Vector2, txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	var use_f: Font = font if font != null else ThemeDB.fallback_font
	draw_string(use_f, pos, txt, align, w, sz, col)


func _draw() -> void:
	if not is_powered:
		_draw_blackout()
		return

	_draw_wallpaper()
	_draw_menu_bar()

	if active_app != "desktop":
		_draw_active_window()

	_draw_dock()

	if apple_menu_open:
		_draw_apple_dropdown()


func _draw_blackout() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(OS_W, OS_H)), Color("030405"))
	# Low battery icon
	draw_rect(Rect2(Vector2(452, 272), Vector2(116, 56)), Color("E2001A"), false, 4.0)
	draw_rect(Rect2(Vector2(570, 286), Vector2(10, 28)), Color("E2001A"))
	draw_rect(Rect2(Vector2(460, 280), Vector2(16, 40)), Color("E2001A"))
	_draw_txt(Vector2(0, 368), "电量耗尽 · 请接入排插 [C] 或复位断路器 [R]", 18, Color("D0D6DC"), HORIZONTAL_ALIGNMENT_CENTER, OS_W)


func _draw_wallpaper() -> void:
	# Rich dark macOS Sequoia/Sonoma silk-slate atmospheric wave wallpaper (zero self-intersecting polygons)
	draw_rect(Rect2(Vector2.ZERO, Vector2(OS_W, OS_H)), Color("070B11"))
	for i in range(14):
		var t: float = float(i) / 13.0
		var col := Color(lerpf(0.05, 0.11, t), lerpf(0.09, 0.18, t), lerpf(0.15, 0.28, t), 0.22)
		var y0: float = 80.0 + float(i) * 34.0
		var p0 := Vector2(0, clampf(y0 + sin(t * 4.0) * 18.0, 0.0, OS_H - 8.0))
		var p1 := Vector2(340, clampf(y0 - 22.0 + cos(t * 3.1) * 16.0, 0.0, OS_H - 8.0))
		var p2 := Vector2(700, clampf(y0 + 18.0 + sin(t * 2.5) * 18.0, 0.0, OS_H - 8.0))
		var p3 := Vector2(OS_W, clampf(y0 - 10.0, 0.0, OS_H - 8.0))
		var wave_pts := PackedVector2Array([p0, p1, p2, p3, Vector2(OS_W, OS_H), Vector2(0, OS_H)])
		draw_colored_polygon(wave_pts, col)

	draw_circle(Vector2(512, 310), 210.0, Color(0.14, 0.34, 0.56, 0.08))
	draw_circle(Vector2(740, 240), 150.0, Color(0.10, 0.52, 0.58, 0.06))


func _draw_menu_bar() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(OS_W, MENU_H)), Color(0.05, 0.07, 0.10, 0.82))
	draw_line(Vector2(0, MENU_H), Vector2(OS_W, MENU_H), Color(0.28, 0.34, 0.42, 0.45), 1.0)

	# Left of notch
	var app_name: String = "访达"
	for a: Dictionary in DOCK_APPS:
		if String(a["id"]) == active_app:
			app_name = String(a["label"])
			break
	if active_app == "desktop":
		app_name = "访达"

	_draw_txt(Vector2(18, 19), "", 15, Color("F4F6F8"))
	_draw_txt(Vector2(44, 19), app_name, 13, Color("F4F6F8"))
	_draw_txt(Vector2(126, 19), "文件   编辑   显示   窗口   帮助", 12, Color("CBD5E1"))

	# Notch mask placeholder
	draw_rect(Rect2(Vector2(NOTCH_X0, 0), Vector2(NOTCH_X1 - NOTCH_X0, MENU_H)), Color("040507"))

	# Right of notch: Wi-Fi, Battery, Control Center, Clock
	var wifi_c: Color = Color("FFB41E") if wifi_ping_ms >= 160.0 else Color("45D882")
	_draw_txt(Vector2(692, 19), "Wi-Fi %dms" % int(round(wifi_ping_ms)), 12, wifi_c)
	_draw_txt(Vector2(790, 19), "%d%% ⚡" % int(round(battery_pct)), 12, Color("F4F6F8"))
	_draw_txt(Vector2(868, 19), "⌘", 13, Color("A2B3C0"))
	_draw_txt(Vector2(902, 19), clock_text, 12, Color("F4F6F8"))


func _draw_apple_dropdown() -> void:
	var r := Rect2(Vector2(10, MENU_H + 2), Vector2(158, 92))
	draw_rect(r, Color(0.08, 0.11, 0.16, 0.96))
	draw_rect(r, Color("475569"), false, 1.0)
	_draw_txt(Vector2(22, MENU_H + 23), "关于本机", 12, Color("F4F6F8"))
	draw_line(Vector2(16, MENU_H + 32), Vector2(162, MENU_H + 32), Color("28323E"), 1.0)
	_draw_txt(Vector2(22, MENU_H + 53), "锁定 / 老板键 [H]", 12, Color("F4F6F8"))
	draw_line(Vector2(16, MENU_H + 62), Vector2(162, MENU_H + 62), Color("28323E"), 1.0)
	_draw_txt(Vector2(22, MENU_H + 83), "回到桌面", 12, Color("F4F6F8"))


func _draw_active_window() -> void:
	var win_rect := Rect2(Vector2(WIN_X, WIN_Y), Vector2(WIN_W, WIN_H))
	# Drop shadow
	draw_rect(Rect2(win_rect.position + Vector2(6, 10), win_rect.size), Color(0, 0, 0, 0.42))
	# Window body
	draw_rect(win_rect, Color("0D1117"))
	# Frosted dark titlebar
	draw_rect(Rect2(win_rect.position, Vector2(WIN_W, TITLEBAR_H)), Color("1A222C"))
	draw_line(Vector2(WIN_X, WIN_Y + TITLEBAR_H), Vector2(WIN_X + WIN_W, WIN_Y + TITLEBAR_H), Color("2D3748"), 1.0)

	# Authentic macOS Traffic Lights
	draw_circle(Vector2(WIN_X + 18, WIN_Y + 14), 5.8, Color("FF5F57"))
	draw_circle(Vector2(WIN_X + 38, WIN_Y + 14), 5.8, Color("FEBC2E"))
	draw_circle(Vector2(WIN_X + 58, WIN_Y + 14), 5.8, Color("28C840"))

	match active_app:
		"safari":
			_draw_safari_window()
		"keynote":
			_draw_keynote_window()
		"finder":
			_draw_finder_window()
		"monitor":
			_draw_monitor_window()
		"terminal":
			_draw_terminal_window()
		"settings":
			_draw_settings_window()

	draw_rect(win_rect, Color("384452"), false, 1.2)


func _draw_safari_window() -> void:
	_draw_txt(Vector2(WIN_X + 82, WIN_Y + 19), "Safari — 卫戍协议：盟约", 12, Color("E2E8F0"))

	# Toolbar (38px)
	var tb_y: float = WIN_Y + TITLEBAR_H
	draw_rect(Rect2(Vector2(WIN_X, tb_y), Vector2(WIN_W, SAFARI_TOOLBAR_H)), Color("141B24"))
	draw_line(Vector2(WIN_X, tb_y + SAFARI_TOOLBAR_H), Vector2(WIN_X + WIN_W, tb_y + SAFARI_TOOLBAR_H), Color("28323E"), 1.0)

	_draw_txt(Vector2(WIN_X + 18, tb_y + 24), "◀   ▶   ◧", 13, Color("94A3B8"))
	# Rounded URL bar
	var url_r := Rect2(Vector2(WIN_X + 152, tb_y + 7), Vector2(WIN_W - 324, 24))
	draw_rect(url_r, Color("0A0E14"))
	draw_rect(url_r, Color("334155"), false, 1.0)
	_draw_txt(Vector2(url_r.position.x + 14, tb_y + 23), "🔒  localhost:3000 — 卫戍协议：盟约 v0.4.2", 12, Color("E2E8F0"), HORIZONTAL_ALIGNMENT_CENTER, url_r.size.x - 28)

	# Reload & Focus Zoom buttons
	draw_rect(Rect2(Vector2(WIN_X + WIN_W - 156, tb_y + 7), Vector2(70, 24)), Color("1E293B"))
	draw_rect(Rect2(Vector2(WIN_X + WIN_W - 156, tb_y + 7), Vector2(70, 24)), Color("475569"), false, 1.0)
	_draw_txt(Vector2(WIN_X + WIN_W - 156, tb_y + 23), "↻ 刷新", 11, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 70)

	draw_rect(Rect2(Vector2(WIN_X + WIN_W - 78, tb_y + 7), Vector2(68, 24)), Color("334155"))
	draw_rect(Rect2(Vector2(WIN_X + WIN_W - 78, tb_y + 7), Vector2(68, 24)), Color("94A3B8"), false, 1.0)
	_draw_txt(Vector2(WIN_X + WIN_W - 78, tb_y + 23), "⤢ 放大", 11, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 68)

	# Fallback Safari viewport preview (visible whenever WebView2 HWND is hidden while turning head away!)
	var vy: float = tb_y + SAFARI_TOOLBAR_H
	var vh: float = WIN_H - TITLEBAR_H - SAFARI_TOOLBAR_H
	draw_rect(Rect2(Vector2(WIN_X + 2, vy), Vector2(WIN_W - 4, vh - 2)), Color("0B0F14"))
	# Decorative authentic Stronghold Protocol grid silhouette behind status card
	for r in range(6):
		for c in range(10):
			var tx: float = WIN_X + 44 + float(c) * 88.0
			var ty: float = vy + 24 + float(r) * 70.0
			draw_rect(Rect2(Vector2(tx, ty), Vector2(82, 62)), Color(0.08, 0.12, 0.17, 0.65))
			draw_rect(Rect2(Vector2(tx, ty), Vector2(82, 62)), Color(0.20, 0.28, 0.36, 0.35), false, 1.0)

	# Center status card
	var card := Rect2(Vector2(WIN_X + 224, vy + 132), Vector2(520, 198))
	draw_rect(card, Color(0.05, 0.08, 0.12, 0.94))
	draw_rect(card, Color("38BDF8") if safari_url_online else Color("FFB41E"), false, 1.6)
	_draw_txt(Vector2(card.position.x, card.position.y + 46), "卫戍协议：盟约 · Stronghold Protocol v0.4.2", 20, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, card.size.x)
	var st_col: Color = Color("45D882") if safari_url_online else Color("FFB41E")
	var st_txt: String = "● http://localhost:3000 已连接 (实时 1:1 网页引擎)" if safari_url_online else "● 正在连接 http://localhost:3000 ..."
	_draw_txt(Vector2(card.position.x, card.position.y + 92), st_txt, 14, st_col, HORIZONTAL_ALIGNMENT_CENTER, card.size.x)
	_draw_txt(Vector2(card.position.x, card.position.y + 136), "正视电脑屏幕或按 [F] 凑近即可 1:1 实时操作网页版", 13, Color("CBD5E1"), HORIZONTAL_ALIGNMENT_CENTER, card.size.x)
	_draw_txt(Vector2(card.position.x, card.position.y + 168), "按 [H] 老板键瞬间切换至 Keynote 高数复习课件", 11, Color("767D85"), HORIZONTAL_ALIGNMENT_CENTER, card.size.x)


func _draw_keynote_window() -> void:
	_draw_txt(Vector2(WIN_X + 82, WIN_Y + 19), "Keynote — 高等数学_微积分复习.key", 12, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H
	var bh: float = WIN_H - TITLEBAR_H

	# Left sidebar with 4 slide thumbnails
	draw_rect(Rect2(Vector2(WIN_X, by), Vector2(190, bh)), Color("11161E"))
	draw_line(Vector2(WIN_X + 190, by), Vector2(WIN_X + 190, by + bh), Color("28323E"), 1.0)

	var slide_titles: Array[String] = ["1. 极限与连续", "2. 定积分换元法", "3. 分部积分公式", "4. 课后重点习题"]
	for i in range(4):
		var sr := Rect2(Vector2(WIN_X + 18, by + 20 + float(i) * 106), Vector2(154, 88))
		draw_rect(sr, Color("1E293B") if i == keynote_slide_idx else Color("161E28"))
		draw_rect(sr, Color("38BDF8") if i == keynote_slide_idx else Color("334155"), false, 2.0 if i == keynote_slide_idx else 1.0)
		_draw_txt(Vector2(sr.position.x + 10, sr.position.y + 30), slide_titles[i], 11, Color("F4F6F8"))
		draw_rect(Rect2(sr.position + Vector2(10, 44), Vector2(96, 6)), Color("475569"))
		draw_rect(Rect2(sr.position + Vector2(10, 58), Vector2(124, 6)), Color("334155"))

	# Main dark lecture slide
	var main_r := Rect2(Vector2(WIN_X + 218, by + 32), Vector2(WIN_W - 246, bh - 64))
	draw_rect(main_r, Color("0F172A"))
	draw_rect(main_r, Color("334155"), false, 1.0)
	_draw_txt(Vector2(main_r.position.x + 36, main_r.position.y + 58), "高等数学 · 微积分复习 — " + slide_titles[keynote_slide_idx], 24, Color("F4F6F8"))
	draw_line(Vector2(main_r.position.x + 36, main_r.position.y + 78), Vector2(main_r.position.x + main_r.size.x - 36, main_r.position.y + 78), Color("38BDF8"), 2.0)

	var eq_box := Rect2(main_r.position + Vector2(36, 114), Vector2(main_r.size.x - 72, 110))
	draw_rect(eq_box, Color("1E293B"))
	_draw_txt(Vector2(eq_box.position.x + 28, eq_box.position.y + 64), "∫ₐᵇ f(x) dx  =  ∫ₐᵝ f(φ(t)) · φ'(t) dt", 28, Color("93C5FD"))

	_draw_txt(Vector2(main_r.position.x + 36, main_r.position.y + 274), "要点 1:  换元同时务必同步变换积分上下限 (x = φ(t))", 15, Color("E2E8F0"))
	_draw_txt(Vector2(main_r.position.x + 36, main_r.position.y + 312), "要点 2:  三角代换 x = a sin t,  dx = a cos t dt", 15, Color("E2E8F0"))
	_draw_txt(Vector2(main_r.position.x + 36, main_r.position.y + 366), "状态:  [老板键伪装已启用 · 老师怀疑度快速下降]", 13, Color("45D882"))


func _draw_finder_window() -> void:
	_draw_txt(Vector2(WIN_X + 82, WIN_Y + 19), "访达 — 桌面", 12, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H
	var bh: float = WIN_H - TITLEBAR_H

	draw_rect(Rect2(Vector2(WIN_X, by), Vector2(190, bh)), Color("11161E"))
	draw_line(Vector2(WIN_X + 190, by), Vector2(WIN_X + 190, by + bh), Color("28323E"), 1.0)
	var navs: Array[String] = ["最近使用", "桌面", "文稿", "下载", "隔空投送"]
	for i in range(navs.size()):
		if i == 1:
			draw_rect(Rect2(Vector2(WIN_X + 10, by + 18 + float(i) * 32), Vector2(170, 26)), Color("1E3A5F"))
		_draw_txt(Vector2(WIN_X + 26, by + 36 + float(i) * 32), navs[i], 13, Color("F4F6F8") if i == 1 else Color("94A3B8"))

	var files: Array[Dictionary] = [
		{"name": "卫戍协议.webloc", "col": Color("0284C7"), "tag": "HTML"},
		{"name": "高数复习.key", "col": Color("2563EB"), "tag": "KEY"},
		{"name": "电网监控.app", "col": Color("0F766E"), "tag": "MON"},
		{"name": "服务器终端.sh", "col": Color("334155"), "tag": "ZSH"},
	]
	for i in range(files.size()):
		var fx: float = WIN_X + 228 + float(i) * 164.0
		var fy: float = by + 48
		draw_rect(Rect2(Vector2(fx, fy), Vector2(96, 110)), Color(files[i]["col"]))
		draw_rect(Rect2(Vector2(fx, fy), Vector2(96, 110)), Color("94A3B8"), false, 1.0)
		_draw_txt(Vector2(fx, fy + 62), String(files[i]["tag"]), 18, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 96)
		_draw_txt(Vector2(fx - 12, fy + 132), String(files[i]["name"]), 12, Color("E2E8F0"), HORIZONTAL_ALIGNMENT_CENTER, 120)


func _draw_monitor_window() -> void:
	_draw_txt(Vector2(WIN_X + 82, WIN_Y + 19), "活动监视器 — 教室实时硬件遥测", 12, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H + 20.0

	# Top KPI cards
	var cards: Array[Dictionary] = [
		{"t": "CPU 温度", "v": "%.0f°C" % thermal_c, "c": Color("FFB41E") if thermal_c >= 78.0 else Color("45D882")},
		{"t": "电池电量", "v": "%.0f%%" % battery_pct, "c": Color("45D882")},
		{"t": "校园 Wi-Fi", "v": "%dms / %.0f%%" % [int(round(wifi_ping_ms)), wifi_loss_pct], "c": Color("FFB41E") if wifi_ping_ms >= 150.0 else Color("38BDF8")},
		{"t": "断路器负载", "v": "%.1f / %.1fA" % [grid_amps, grid_cap], "c": Color("E2001A") if grid_amps / grid_cap >= 0.85 else Color("45D882")},
	]
	for i in range(cards.size()):
		var cx: float = WIN_X + 24 + float(i) * 234.0
		draw_rect(Rect2(Vector2(cx, by), Vector2(218, 86)), Color("141B24"))
		draw_rect(Rect2(Vector2(cx, by), Vector2(218, 86)), Color("28323E"), false, 1.0)
		_draw_txt(Vector2(cx + 16, by + 28), String(cards[i]["t"]), 12, Color("94A3B8"))
		_draw_txt(Vector2(cx + 16, by + 64), String(cards[i]["v"]), 24, Color(cards[i]["c"]))

	# Live Wi-Fi Ping history bar graph
	var gx: float = WIN_X + 24
	var gy: float = by + 114
	var gw: float = WIN_W - 48
	var gh: float = 160.0
	draw_rect(Rect2(Vector2(gx, gy), Vector2(gw, gh)), Color("090D12"))
	draw_rect(Rect2(Vector2(gx, gy), Vector2(gw, gh)), Color("28323E"), false, 1.0)
	_draw_txt(Vector2(gx + 14, gy + 22), "校园网延迟曲线 (ms)", 12, Color("38BDF8"))
	var bw: float = (gw - 28.0) / maxf(1.0, float(ping_history.size()))
	for i in range(ping_history.size()):
		var ratio: float = clampf(ping_history[i] / 400.0, 0.05, 1.0)
		var bh2: float = (gh - 42.0) * ratio
		var col := Color("FFB41E") if ping_history[i] >= 160.0 else Color("38BDF8")
		draw_rect(Rect2(Vector2(gx + 14 + float(i) * bw, gy + gh - 10 - bh2), Vector2(bw - 3.0, bh2)), col)

	# Breaker Load history graph
	var ly: float = gy + gh + 18.0
	var lh: float = 160.0
	draw_rect(Rect2(Vector2(gx, ly), Vector2(gw, lh)), Color("090D12"))
	draw_rect(Rect2(Vector2(gx, ly), Vector2(gw, lh)), Color("28323E"), false, 1.0)
	_draw_txt(Vector2(gx + 14, ly + 22), "教室总电流占比 (%)", 12, Color("45D882"))
	for i in range(load_history.size()):
		var r2: float = clampf(load_history[i], 0.05, 1.0)
		var bh3: float = (lh - 42.0) * r2
		var col2 := Color("E2001A") if r2 >= 0.85 else Color("45D882")
		draw_rect(Rect2(Vector2(gx + 14 + float(i) * bw, ly + lh - 10 - bh3), Vector2(bw - 3.0, bh3)), col2)


func _draw_terminal_window() -> void:
	_draw_txt(Vector2(WIN_X + 82, WIN_Y + 19), "终端 — xue@MacBook-Pro — zsh — 100×28", 12, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H
	draw_rect(Rect2(Vector2(WIN_X, by), Vector2(WIN_W, WIN_H - TITLEBAR_H)), Color("070A0F"))
	var y: float = by + 32.0
	for line: String in terminal_logs:
		var col := Color("45D882") if line.begins_with("xue@") or line.contains("ready") else Color("CBD5E1")
		_draw_txt(Vector2(WIN_X + 20, y), line, 14, col)
		y += 28.0
	var cur_a: float = 1.0 if int(elapsed * 2.0) % 2 == 0 else 0.2
	draw_rect(Rect2(Vector2(WIN_X + 20, y - 12), Vector2(10, 18)), Color(0.27, 0.85, 0.51, cur_a))


func _draw_settings_window() -> void:
	_draw_txt(Vector2(WIN_X + 82, WIN_Y + 19), "系统设置 — 课桌硬件与整备", 12, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H
	var bh: float = WIN_H - TITLEBAR_H
	draw_rect(Rect2(Vector2(WIN_X, by), Vector2(220, bh)), Color("11161E"))
	draw_line(Vector2(WIN_X + 220, by), Vector2(WIN_X + 220, by + bh), Color("28323E"), 1.0)
	for i in range(4):
		var names: Array[String] = ["Wi-Fi 网络", "电池与电源", "显示器与防窥", "已装硬件升级"]
		if i == 3:
			draw_rect(Rect2(Vector2(WIN_X + 12, by + 20 + float(i) * 38), Vector2(196, 30)), Color("1E3A5F"))
		_draw_txt(Vector2(WIN_X + 28, by + 40 + float(i) * 38), names[i], 13, Color("F4F6F8"))

	var items: Array[Dictionary] = EquipmentDefs.get_items()
	var iy: float = by + 28.0
	for it: Dictionary in items:
		var id: String = String(it["id"])
		var lv: int = int(upgrades.get(id, 0))
		var row := Rect2(Vector2(WIN_X + 244, iy), Vector2(WIN_W - 268, 66))
		draw_rect(row, Color("141B24"))
		draw_rect(row, Color("28323E"), false, 1.0)
		_draw_txt(Vector2(row.position.x + 18, row.position.y + 28), String(it["name"]), 15, Color("F4F6F8"))
		_draw_txt(Vector2(row.position.x + 18, row.position.y + 50), String(it["short_desc"]), 12, Color("94A3B8"))
		_draw_txt(Vector2(row.position.x + row.size.x - 110, row.position.y + 40), "Lv.%d / %d" % [lv, int(it["max_level"])], 14, Color("45D882") if lv > 0 else Color("767D85"))
		iy += 76.0


func _draw_dock() -> void:
	var dock_w: float = float(DOCK_APPS.size()) * 64.0 + 74.0
	var dock_x: float = (OS_W - dock_w) * 0.5
	var dock_rect := Rect2(Vector2(dock_x, 576), Vector2(dock_w, 56))
	draw_rect(dock_rect, Color(0.08, 0.11, 0.15, 0.78))
	draw_rect(dock_rect, Color(0.45, 0.53, 0.62, 0.45), false, 1.2)

	for i in range(DOCK_APPS.size()):
		var a: Dictionary = DOCK_APPS[i]
		var ix: float = dock_x + 12.0 + float(i) * 64.0
		var ir := Rect2(Vector2(ix + 6, 583), Vector2(40, 40))
		draw_rect(ir, Color(a["color"]))
		draw_rect(ir, Color(a["accent"]), false, 1.2)
		_draw_txt(Vector2(ir.position.x, ir.position.y + 27), String(a["short"]), 17, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 40)
		if String(a["id"]) == active_app:
			draw_circle(Vector2(ir.get_center().x, 628), 2.5, Color("F4F6F8"))

	# Divider + Trash
	var tx: float = dock_x + 14.0 + float(DOCK_APPS.size()) * 64.0
	draw_line(Vector2(tx - 6, 586), Vector2(tx - 6, 622), Color("475569"), 1.0)
	var tr := Rect2(Vector2(tx + 4, 583), Vector2(40, 40))
	draw_rect(tr, Color("334155"))
	draw_rect(tr, Color("94A3B8"), false, 1.0)
	_draw_txt(Vector2(tr.position.x, tr.position.y + 27), "删", 16, Color("CBD5E1"), HORIZONTAL_ALIGNMENT_CENTER, 40)
