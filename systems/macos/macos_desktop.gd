class_name MacOSDesktop
extends Control

## Neon-Rebuilt macOS Sequoia/Sonoma Desktop OS (1280x800 HiDPI) rendered into a SubViewport
## and mapped directly onto the sculpted 3D MacBook Pro 14" screen sitting on the classroom desk.

signal safari_reload_requested
signal focus_zoom_requested
signal multiplayer_panel_requested
signal app_changed(app_id: String)

const OS_W: float = 1280.0
const OS_H: float = 800.0
const MENU_H: float = 32.0
const NOTCH_X0: float = 562.0
const NOTCH_X1: float = 718.0

# Centered rounded macOS window frame
const WIN_X: float = 36.0
const WIN_Y: float = 44.0
const WIN_W: float = 1208.0
const WIN_H: float = 656.0
const TITLEBAR_H: float = 34.0
const SAFARI_TOOLBAR_H: float = 42.0

const DOCK_ITEMS: Array[Dictionary] = [
	{"id": "finder", "label": "访达", "icon": "dock_finder.png"},
	{"id": "safari", "label": "Safari", "icon": "dock_safari.png"},
	{"id": "stronghold", "label": "卫戍协议", "icon": "dock_stronghold.png"},
	{"id": "keynote", "label": "Keynote", "icon": "dock_keynote.png"},
	{"id": "monitor", "label": "活动监视器", "icon": "dock_monitor.png"},
	{"id": "terminal", "label": "终端", "icon": "dock_terminal.png"},
	{"id": "settings", "label": "系统设置", "icon": "dock_settings.png"},
]

var font: Font = null
var active_app: String = "safari" # "finder", "safari", "keynote", "monitor", "terminal", "settings", "desktop"
var prev_app_before_boss: String = "safari"
var boss_key_active: bool = false
var apple_menu_open: bool = false
var safari_url_online: bool = true
var safari_display_url: String = "localhost:3000"
var coop_status_text: String = "内置联机服就绪"
var coop_in_room: bool = false
var keynote_slide_idx: int = 1
var window_maximized: bool = false
var hover_dock_idx: int = -1

# Loaded macOS textures (wallpaper, genuine squircle app icons, apple silhouette)
var tex_cache: Dictionary = {}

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
	_preload_macos_textures()
	terminal_logs = [
		"xue@MacBook-Pro Stronghold-Protocol % node server/index.js",
		"[content] vanilla 8e92628c657547e8 (437 code files, 16 data files)",
		"[versions] act3autochess@V3_1_1 (第三期下半 default)",
		"  卫戍协议：盟约 · Stronghold Protocol: Alliance v0.4.2",
		"  Local:   http://localhost:3000",
		"[CampusNet] Proxy tunnel attached to Room 3-B",
	]
	for _i in range(32):
		ping_history.append(62.0)
		load_history.append(0.45)


func _preload_macos_textures() -> void:
	var files: Array[String] = [
		"wallpaper_sequoia_dark.png",
		"apple_logo.png",
		"dock_finder.png",
		"dock_safari.png",
		"dock_stronghold.png",
		"dock_keynote.png",
		"dock_monitor.png",
		"dock_terminal.png",
		"dock_settings.png",
		"dock_trash.png",
	]
	for fn: String in files:
		var abs_p: String = ProjectSettings.globalize_path("res://assets/macos/" + fn)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex_cache[fn] = ImageTexture.create_from_image(img)


func _get_tex(fn: String) -> Texture2D:
	return tex_cache.get(fn, null) as Texture2D


func set_font(custom_font: Font) -> void:
	if custom_font != null:
		font = custom_font
	queue_redraw()


func set_active_app(app_id: String) -> void:
	if app_id == "stronghold":
		active_app = "safari"
	else:
		active_app = app_id
	apple_menu_open = false
	app_changed.emit(active_app)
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


func set_multiplayer_info(url_label: String, status_text: String, in_room: bool) -> void:
	if not url_label.is_empty():
		safari_display_url = url_label
	coop_status_text = status_text
	coop_in_room = in_room
	queue_redraw()


func push_terminal_log(line: String) -> void:
	if line.is_empty():
		return
	if not terminal_logs.is_empty() and terminal_logs[terminal_logs.size() - 1] == line:
		return
	terminal_logs.append(line)
	if terminal_logs.size() > 16:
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
		if ping_history.size() > 40:
			ping_history.pop_front()
		load_history.append(clampf(amps / maxf(0.1, cap), 0.0, 1.0))
		if load_history.size() > 40:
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
	_process_click(Vector2(uv.x * OS_W, uv.y * OS_H))


func handle_virtual_hover(uv: Vector2) -> void:
	if uv.x < 0.0 or uv.y < 0.0 or uv.x > 1.0 or uv.y > 1.0:
		if hover_dock_idx != -1:
			hover_dock_idx = -1
			queue_redraw()
		return
	var p := Vector2(uv.x * OS_W, uv.y * OS_H)
	var new_hover: int = -1
	if p.y >= 714.0 and p.y <= 792.0:
		var dock_x0: float = 362.0
		var slot_w: float = 64.0
		for i in range(DOCK_ITEMS.size()):
			var sx: float = dock_x0 + float(i) * slot_w
			if p.x >= sx and p.x < sx + slot_w:
				new_hover = i
				break
	if new_hover != hover_dock_idx:
		hover_dock_idx = new_hover
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_process_click(mb.position)


func _process_click(p: Vector2) -> void:
	if not is_powered:
		return

	# 1. Menu bar Apple mark
	if p.y <= MENU_H:
		if p.x <= 46.0:
			apple_menu_open = not apple_menu_open
			queue_redraw()
			return
		apple_menu_open = false
		queue_redraw()
		return

	if apple_menu_open and p.x >= 10.0 and p.x <= 196.0 and p.y >= MENU_H and p.y <= MENU_H + 108.0:
		if p.y < MENU_H + 36.0:
			set_active_app("settings")
		elif p.y < MENU_H + 72.0:
			set_boss_key(true)
		else:
			set_active_app("desktop")
		return
	apple_menu_open = false

	# 2. Floating macOS Liquid Glass Dock (y=714..792)
	if p.y >= 714.0 and p.y <= 792.0:
		var dock_x0: float = 362.0
		var slot_w: float = 64.0
		for i in range(DOCK_ITEMS.size()):
			var sx: float = dock_x0 + float(i) * slot_w
			if p.x >= sx and p.x < sx + slot_w:
				boss_key_active = false
				set_active_app(String(DOCK_ITEMS[i]["id"]))
				return
		return

	# 3. Active window controls
	if active_app != "desktop" and p.x >= WIN_X and p.x <= WIN_X + WIN_W and p.y >= WIN_Y and p.y <= WIN_Y + WIN_H:
		if p.y <= WIN_Y + TITLEBAR_H:
			if p.distance_to(Vector2(WIN_X + 22, WIN_Y + 17)) <= 10.0:
				set_active_app("desktop")
				return
			if p.distance_to(Vector2(WIN_X + 44, WIN_Y + 17)) <= 10.0:
				set_active_app("desktop")
				return
			if p.distance_to(Vector2(WIN_X + 66, WIN_Y + 17)) <= 10.0:
				window_maximized = not window_maximized
				focus_zoom_requested.emit()
				queue_redraw()
				return

		if active_app == "safari" and p.y >= WIN_Y + TITLEBAR_H and p.y <= WIN_Y + TITLEBAR_H + SAFARI_TOOLBAR_H:
			if p.x >= WIN_X + WIN_W - 294.0 and p.x <= WIN_X + WIN_W - 204.0:
				multiplayer_panel_requested.emit()
				return
			if p.x >= WIN_X + WIN_W - 196.0 and p.x <= WIN_X + WIN_W - 106.0:
				safari_reload_requested.emit()
				return
			if p.x >= WIN_X + WIN_W - 98.0 and p.x <= WIN_X + WIN_W - 14.0:
				focus_zoom_requested.emit()
				return

		if active_app == "finder" and p.x >= WIN_X + 230.0 and p.y >= WIN_Y + TITLEBAR_H + 56.0:
			var col: int = int((p.x - (WIN_X + 245.0)) / 180.0)
			if col == 0:
				boss_key_active = false
				set_active_app("safari")
			elif col == 1:
				set_active_app("keynote")
			elif col == 2:
				set_active_app("monitor")
			elif col == 3:
				set_active_app("terminal")
			elif col == 4:
				set_active_app("settings")
			return

		if active_app == "keynote" and p.x <= WIN_X + 228.0 and p.y >= WIN_Y + TITLEBAR_H + 18.0:
			var si: int = clampi(int((p.y - (WIN_Y + TITLEBAR_H + 22.0)) / 132.0), 0, 3)
			keynote_slide_idx = si
			queue_redraw()
			return


func _draw_round_box(r: Rect2, fill: Color, rad: float, border: Color = Color(0, 0, 0, 0), bw: float = 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	var cr: int = int(rad)
	sb.corner_radius_top_left = cr
	sb.corner_radius_top_right = cr
	sb.corner_radius_bottom_left = cr
	sb.corner_radius_bottom_right = cr
	if bw > 0.0 and border.a > 0.0:
		sb.border_color = border
		var b: int = maxi(1, int(round(bw)))
		sb.border_width_left = b
		sb.border_width_right = b
		sb.border_width_top = b
		sb.border_width_bottom = b
	draw_style_box(sb, r)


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
	_draw_round_box(Rect2(Vector2(560, 336), Vector2(148, 72)), Color(0, 0, 0, 0), 10.0, Color("E2001A"), 4.0)
	draw_rect(Rect2(Vector2(712, 354), Vector2(12, 36)), Color("E2001A"))
	_draw_round_box(Rect2(Vector2(570, 346), Vector2(22, 52)), Color("E2001A"), 4.0)
	_draw_txt(Vector2(0, 456), "电量耗尽 · 请接入排插 [C] 或复位断路器 [R]", 22, Color("D0D6DC"), HORIZONTAL_ALIGNMENT_CENTER, OS_W)


func _draw_wallpaper() -> void:
	var wp: Texture2D = _get_tex("wallpaper_sequoia_dark.png")
	if wp != null:
		draw_texture_rect(wp, Rect2(Vector2.ZERO, Vector2(OS_W, OS_H)), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, Vector2(OS_W, OS_H)), Color("090E16"))


func _draw_menu_bar() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(OS_W, MENU_H)), Color(0.04, 0.06, 0.09, 0.72))
	draw_line(Vector2(0, MENU_H), Vector2(OS_W, MENU_H), Color(1.0, 1.0, 1.0, 0.12), 1.0)

	# Authentic Apple mark silhouette (PNG — zero tofu!)
	var apple_tex: Texture2D = _get_tex("apple_logo.png")
	if apple_tex != null:
		draw_texture_rect(apple_tex, Rect2(Vector2(18, 6), Vector2(18, 18)), false)

	var app_name: String = "访达"
	for a: Dictionary in DOCK_ITEMS:
		if String(a["id"]) == active_app:
			app_name = String(a["label"])
			break
	if active_app == "desktop":
		app_name = "访达"

	_draw_txt(Vector2(52, 22), app_name, 15, Color("F4F6F8"))
	_draw_txt(Vector2(154, 22), "文件    编辑    显示    前往    窗口    帮助", 14, Color("CBD5E1"))

	# MacBook Camera Notch cutout
	_draw_round_box(Rect2(Vector2(NOTCH_X0, -6), Vector2(NOTCH_X1 - NOTCH_X0, MENU_H + 6)), Color("040507"), 10.0)

	# Right status icons (Wi-Fi ping, Battery capsule, Control Center sliders, Live Clock)
	var wifi_c: Color = Color("FFB41E") if wifi_ping_ms >= 160.0 else Color("45D882")
	_draw_txt(Vector2(870, 22), "Wi-Fi %dms" % int(round(wifi_ping_ms)), 14, wifi_c)

	# Realistic macOS battery pill
	var bx: float = 986.0
	_draw_round_box(Rect2(Vector2(bx, 9), Vector2(28, 14)), Color(0, 0, 0, 0), 3.0, Color("CBD5E1"), 1.5)
	draw_rect(Rect2(Vector2(bx + 29, 13), Vector2(2, 6)), Color("CBD5E1"))
	var bf_w: float = clampf(battery_pct / 100.0, 0.0, 1.0) * 24.0
	var bf_c: Color = Color("45D882") if battery_pct > 25.0 else Color("E2001A")
	_draw_round_box(Rect2(Vector2(bx + 2, 11), Vector2(bf_w, 10)), bf_c, 2.0)
	_draw_txt(Vector2(bx + 36, 22), "%d%%" % int(round(battery_pct)), 14, Color("F4F6F8"))

	# Control Center mini toggles
	_draw_round_box(Rect2(Vector2(1078, 9), Vector2(18, 6)), Color(0.75, 0.80, 0.86, 0.85), 3.0)
	_draw_round_box(Rect2(Vector2(1078, 17), Vector2(18, 6)), Color(0.55, 0.62, 0.70, 0.65), 3.0)
	_draw_txt(Vector2(1118, 22), clock_text, 14, Color("F4F6F8"))


func _draw_apple_dropdown() -> void:
	var r := Rect2(Vector2(12, MENU_H + 4), Vector2(194, 112))
	_draw_round_box(r, Color(0.08, 0.11, 0.16, 0.94), 10.0, Color(1.0, 1.0, 1.0, 0.18), 1.0)
	_draw_txt(Vector2(26, MENU_H + 28), "关于本机 (MacBook Pro)", 13, Color("F4F6F8"))
	draw_line(Vector2(20, MENU_H + 38), Vector2(196, MENU_H + 38), Color(1, 1, 1, 0.10), 1.0)
	_draw_txt(Vector2(26, MENU_H + 64), "老板键 · 切换 Keynote [H]", 13, Color("F4F6F8"))
	draw_line(Vector2(20, MENU_H + 74), Vector2(196, MENU_H + 74), Color(1, 1, 1, 0.10), 1.0)
	_draw_txt(Vector2(26, MENU_H + 100), "显示桌面", 13, Color("F4F6F8"))


func _draw_active_window() -> void:
	var win_rect := Rect2(Vector2(WIN_X, WIN_Y), Vector2(WIN_W, WIN_H))
	# Layered soft macOS window drop shadow
	_draw_round_box(Rect2(win_rect.position + Vector2(-4, 14), win_rect.size + Vector2(8, 8)), Color(0, 0, 0, 0.34), 16.0)
	_draw_round_box(Rect2(win_rect.position + Vector2(0, 6), win_rect.size), Color(0, 0, 0, 0.42), 14.0)

	# Rounded macOS dark translucent window body
	_draw_round_box(win_rect, Color(0.075, 0.095, 0.125, 0.95), 14.0, Color(0.64, 0.72, 0.80, 0.28), 1.2)
	# Title bar strip
	_draw_round_box(Rect2(win_rect.position, Vector2(WIN_W, TITLEBAR_H)), Color(0.12, 0.15, 0.19, 0.96), 12.0)
	draw_rect(Rect2(Vector2(WIN_X + 1, WIN_Y + TITLEBAR_H - 10), Vector2(WIN_W - 2, 10)), Color(0.12, 0.15, 0.19, 0.96))
	draw_line(Vector2(WIN_X + 1, WIN_Y + TITLEBAR_H), Vector2(WIN_X + WIN_W - 1, WIN_Y + TITLEBAR_H), Color(1, 1, 1, 0.08), 1.0)

	# Authentic macOS Traffic Lights
	draw_circle(Vector2(WIN_X + 22, WIN_Y + 17), 6.5, Color("FF5F57"))
	draw_circle(Vector2(WIN_X + 44, WIN_Y + 17), 6.5, Color("FEBC2E"))
	draw_circle(Vector2(WIN_X + 66, WIN_Y + 17), 6.5, Color("28C840"))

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


func _draw_safari_window() -> void:
	_draw_txt(Vector2(WIN_X + 94, WIN_Y + 23), "Safari — 卫戍协议：盟约", 14, Color("E2E8F0"))
	# Right-aligned live multiplayer badge inside macOS Safari titlebar
	var badge_col: Color = Color("45D882") if coop_in_room else Color("A2B3C0")
	_draw_txt(Vector2(WIN_X + WIN_W - 390, WIN_Y + 23), "● " + coop_status_text, 12, badge_col, HORIZONTAL_ALIGNMENT_RIGHT, 372)

	# Authentic macOS Safari unified glass toolbar
	var tb_y: float = WIN_Y + TITLEBAR_H
	draw_rect(Rect2(Vector2(WIN_X + 1, tb_y), Vector2(WIN_W - 2, SAFARI_TOOLBAR_H)), Color(0.095, 0.125, 0.165, 0.96))
	draw_line(Vector2(WIN_X + 1, tb_y + SAFARI_TOOLBAR_H), Vector2(WIN_X + WIN_W - 1, tb_y + SAFARI_TOOLBAR_H), Color(1, 1, 1, 0.09), 1.0)

	_draw_txt(Vector2(WIN_X + 22, tb_y + 27), "‹    ›     ◧", 17, Color("94A3B8"))

	# Centered macOS Safari capsule URL bar (clean room for 联机 / 刷新 / 放大 pills on right)
	var url_r := Rect2(Vector2(WIN_X + 178, tb_y + 7), Vector2(WIN_W - 486, 28))
	_draw_round_box(url_r, Color(0.045, 0.062, 0.088, 0.95), 9.0, Color(0.64, 0.72, 0.80, 0.24), 1.0)
	var lock_c: Color = Color("45D882") if safari_url_online else Color("FFB41E")
	draw_circle(Vector2(url_r.position.x + 18, tb_y + 21), 4.5, lock_c)
	_draw_txt(Vector2(url_r.position.x + 30, tb_y + 26), safari_display_url + "  —  卫戍协议：盟约 v0.4.2", 13, Color("E2E8F0"), HORIZONTAL_ALIGNMENT_CENTER, url_r.size.x - 44)

	# Multiplayer LAN/Room, Reload & Focus Zoom glass pills
	var mp_bg: Color = Color("2A4D3E") if coop_in_room else Color(0.16, 0.21, 0.27, 0.92)
	var mp_edge: Color = Color("45D882") if coop_in_room else Color("A2B3C0")
	_draw_round_box(Rect2(Vector2(WIN_X + WIN_W - 294, tb_y + 7), Vector2(90, 28)), mp_bg, 8.0, mp_edge, 1.0)
	_draw_txt(Vector2(WIN_X + WIN_W - 294, tb_y + 26), "⇄ 联机", 13, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 90)

	_draw_round_box(Rect2(Vector2(WIN_X + WIN_W - 196, tb_y + 7), Vector2(84, 28)), Color(0.16, 0.21, 0.27, 0.92), 8.0, Color(0.64, 0.72, 0.80, 0.26), 1.0)
	_draw_txt(Vector2(WIN_X + WIN_W - 196, tb_y + 26), "↻ 刷新", 13, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 84)

	_draw_round_box(Rect2(Vector2(WIN_X + WIN_W - 102, tb_y + 7), Vector2(86, 28)), Color("4C5E6C"), 8.0, Color("A2B3C0"), 1.0)
	_draw_txt(Vector2(WIN_X + WIN_W - 102, tb_y + 26), "⤢ 放大", 13, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 86)

	# Fallback viewport backdrop (seen cleanly when turning head >22° away in 3D!)
	var vy: float = tb_y + SAFARI_TOOLBAR_H
	var vh: float = WIN_H - TITLEBAR_H - SAFARI_TOOLBAR_H
	draw_rect(Rect2(Vector2(WIN_X + 2, vy), Vector2(WIN_W - 4, vh - 4)), Color("0A0E14"))

	# Subtle Stronghold Protocol tactical board atmosphere
	for r in range(6):
		for c in range(11):
			var tx: float = WIN_X + 38 + float(c) * 103.0
			var ty: float = vy + 24 + float(r) * 86.0
			_draw_round_box(Rect2(Vector2(tx, ty), Vector2(94, 76)), Color(0.08, 0.12, 0.17, 0.55), 6.0, Color(0.28, 0.36, 0.45, 0.22), 1.0)

	var card := Rect2(Vector2(WIN_X + 294, vy + 166), Vector2(620, 232))
	_draw_round_box(card, Color(0.05, 0.08, 0.12, 0.94), 16.0, Color("A2B3C0") if safari_url_online else Color("FFB41E"), 1.4)
	var sp_icon: Texture2D = _get_tex("dock_stronghold.png")
	if sp_icon != null:
		draw_texture_rect(sp_icon, Rect2(Vector2(card.position.x + 28, card.position.y + 34), Vector2(68, 68)), false)
	_draw_txt(Vector2(card.position.x + 114, card.position.y + 62), "卫戍协议：盟约 · Stronghold Protocol", 22, Color("F4F6F8"))
	var st_col: Color = Color("45D882") if safari_url_online else Color("FFB41E")
	var st_txt: String = "● http://localhost:3000 在线 · WebView2 1:1 原版实机运行" if safari_url_online else "● 正在等待 http://localhost:3000 本地服务..."
	_draw_txt(Vector2(card.position.x + 114, card.position.y + 94), st_txt, 15, st_col)
	draw_line(Vector2(card.position.x + 28, card.position.y + 124), Vector2(card.position.x + card.size.x - 28, card.position.y + 124), Color(1, 1, 1, 0.10), 1.0)
	_draw_txt(Vector2(card.position.x + 28, card.position.y + 162), "正视电脑或按 [F] 凑近屏幕即可用鼠标 1:1 操作原版网页游戏", 15, Color("D0D6DC"))
	_draw_txt(Vector2(card.position.x + 28, card.position.y + 196), "WASD 转头看教室自动收起网页 · 按 [H] 老板键秒切 Keynote 高数课件", 13, Color("767D85"))


func _draw_keynote_window() -> void:
	_draw_txt(Vector2(WIN_X + 94, WIN_Y + 23), "Keynote — 高等数学_微积分复习.key", 14, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H
	var bh: float = WIN_H - TITLEBAR_H

	draw_rect(Rect2(Vector2(WIN_X + 1, by), Vector2(226, bh - 2)), Color(0.065, 0.085, 0.115, 0.96))
	draw_line(Vector2(WIN_X + 227, by), Vector2(WIN_X + 227, by + bh - 2), Color(1, 1, 1, 0.08), 1.0)

	var slide_titles: Array[String] = ["1. 极限与连续性", "2. 定积分换元法", "3. 分部积分公式", "4. 课后重点习题"]
	for i in range(4):
		var sr := Rect2(Vector2(WIN_X + 20, by + 24 + float(i) * 134), Vector2(186, 108))
		var sel: bool = (i == keynote_slide_idx)
		_draw_round_box(sr, Color("1A2432") if sel else Color("111720"), 8.0, Color("A2B3C0") if sel else Color("28323E"), 2.0 if sel else 1.0)
		_draw_txt(Vector2(sr.position.x + 12, sr.position.y + 30), slide_titles[i], 13, Color("F4F6F8"))
		_draw_txt(Vector2(sr.position.x + 12, sr.position.y + 56), "Slide 0%d · Ch.4" % (i + 1), 11, Color("767D85"))
		draw_rect(Rect2(Vector2(sr.position.x + 12, sr.position.y + 72), Vector2(118, 4)), Color("4C5E6C"))
		draw_rect(Rect2(Vector2(sr.position.x + 12, sr.position.y + 84), Vector2(82, 4)), Color("334155"))

	var canvas := Rect2(Vector2(WIN_X + 266, by + 34), Vector2(902, bh - 68))
	_draw_round_box(canvas, Color("0A0E14"), 10.0, Color("28323E"), 1.2)
	_draw_txt(Vector2(canvas.position.x + 42, canvas.position.y + 62), "高等数学（上）· 第四章  " + slide_titles[keynote_slide_idx], 26, Color("F4F6F8"))
	draw_line(Vector2(canvas.position.x + 42, canvas.position.y + 82), Vector2(canvas.position.x + canvas.size.x - 42, canvas.position.y + 82), Color("4C5E6C"), 2.0)

	var body_lines: Array[Array] = [
		["定义：lim(x→x0) f(x) = A  ⇔  ∀ε>0, ∃δ>0", "重要极限：lim(x→0) sin(x)/x = 1", "应用：等价无穷小替换在电路瞬态分析中的近似"],
		["第一类换元法（凑微分）：∫ f[φ(x)]φ'(x)dx = ∫ f(u)du", "例题：∫ 2x · cos(x²) dx = sin(x²) + C", "牛顿-莱布尼茨公式：∫[a,b] f(x)dx = F(b) - F(a)"],
		["分部积分公式：∫ u dv = uv - ∫ v du", "口诀：反对幂指三（优先选作 u 的函数顺序）", "例题：∫ x · e^x dx = (x - 1)e^x + C"],
		["习题 4.1：求 ∫[0, π/2] sin³(x) cos(x) dx", "习题 4.2：验证串联电阻回路负载上限 I = P / U ≤ 15A", "注：周五随堂测验重点考察定积分与物理应用"],
	]
	var lines: Array = body_lines[keynote_slide_idx]
	for li in range(lines.size()):
		_draw_txt(Vector2(canvas.position.x + 48, canvas.position.y + 150 + float(li) * 74), String(lines[li]), 20, Color("D0D6DC"))

	_draw_txt(Vector2(canvas.position.x + 48, canvas.position.y + canvas.size.y - 34), "CLASS 3-B  ·  数学复习课件（老板键已生效，老师怀疑度快速下降）", 14, Color("7CB898"))


func _draw_finder_window() -> void:
	_draw_txt(Vector2(WIN_X + 94, WIN_Y + 23), "访达 — 桌面", 14, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H
	var bh: float = WIN_H - TITLEBAR_H

	draw_rect(Rect2(Vector2(WIN_X + 1, by), Vector2(226, bh - 2)), Color(0.07, 0.09, 0.125, 0.94))
	draw_line(Vector2(WIN_X + 227, by), Vector2(WIN_X + 227, by + bh - 2), Color(1, 1, 1, 0.08), 1.0)
	_draw_txt(Vector2(WIN_X + 20, by + 28), "个人收藏", 12, Color("767D85"))
	var places: Array[String] = ["最近使用", "桌面", "文稿", "下载", "隔空投送", "应用程序"]
	for i in range(places.size()):
		if i == 1:
			_draw_round_box(Rect2(Vector2(WIN_X + 12, by + 40 + float(i) * 38), Vector2(202, 32)), Color("4C5E6C"), 7.0)
		_draw_txt(Vector2(WIN_X + 26, by + 62 + float(i) * 38), places[i], 14, Color("F4F6F8") if i == 1 else Color("CBD5E1"))

	# Top path header
	_draw_txt(Vector2(WIN_X + 252, by + 32), "Macintosh HD  ›  用户  ›  xue  ›  桌面", 13, Color("94A3B8"))
	draw_line(Vector2(WIN_X + 228, by + 48), Vector2(WIN_X + WIN_W - 1, by + 48), Color(1, 1, 1, 0.06), 1.0)

	var files: Array[Dictionary] = [
		{"name": "卫戍协议.webloc", "icon": "dock_stronghold.png"},
		{"name": "高数复习.key", "icon": "dock_keynote.png"},
		{"name": "活动监视器.app", "icon": "dock_monitor.png"},
		{"name": "server_log.zsh", "icon": "dock_terminal.png"},
		{"name": "系统设置.app", "icon": "dock_settings.png"},
	]
	for i in range(files.size()):
		var fx: float = WIN_X + 256 + float(i) * 180.0
		var fy: float = by + 84.0
		_draw_round_box(Rect2(Vector2(fx, fy), Vector2(148, 152)), Color(0.10, 0.13, 0.18, 0.72), 12.0, Color(1, 1, 1, 0.10), 1.0)
		var ic: Texture2D = _get_tex(String(files[i]["icon"]))
		if ic != null:
			draw_texture_rect(ic, Rect2(Vector2(fx + 32, fy + 18), Vector2(84, 84)), false)
		_draw_txt(Vector2(fx + 6, fy + 132), String(files[i]["name"]), 13, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 136)


func _draw_monitor_window() -> void:
	_draw_txt(Vector2(WIN_X + 94, WIN_Y + 23), "活动监视器 — 教室实时硬件遥测", 14, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H + 18.0

	var kpis: Array[Dictionary] = [
		{"t": "CPU 温度", "v": "%d°C" % int(round(thermal_c)), "c": Color("FFB41E") if thermal_c > 75.0 else Color("45D882")},
		{"t": "电池电量", "v": "%d%%" % int(round(battery_pct)), "c": Color("45D882") if battery_pct > 25.0 else Color("E2001A")},
		{"t": "校园 Wi-Fi", "v": "%dms / %d%%" % [int(round(wifi_ping_ms)), int(round(wifi_loss_pct))], "c": Color("FFB41E") if wifi_ping_ms > 160.0 else Color("38BDF8")},
		{"t": "断路器负载", "v": "%.1f / %.1fA" % [grid_amps, grid_cap], "c": Color("E2001A") if grid_amps / grid_cap >= 0.85 else Color("45D882")},
	]
	for i in range(kpis.size()):
		var kx: float = WIN_X + 26 + float(i) * 292.0
		_draw_round_box(Rect2(Vector2(kx, by), Vector2(276, 92)), Color("0C1118"), 10.0, Color("28323E"), 1.0)
		_draw_txt(Vector2(kx + 18, by + 28), String(kpis[i]["t"]), 13, Color("94A3B8"))
		_draw_txt(Vector2(kx + 18, by + 68), String(kpis[i]["v"]), 26, kpis[i]["c"] as Color)

	# Scrolling charts
	var g1 := Rect2(Vector2(WIN_X + 26, by + 114), Vector2(WIN_W - 52, 224))
	_draw_round_box(g1, Color("090D13"), 10.0, Color("28323E"), 1.0)
	_draw_txt(Vector2(g1.position.x + 18, g1.position.y + 28), "校园网实时延迟 (ms)  ·  node (Stronghold-Protocol) + Safari Web Content", 14, Color("38BDF8"))
	if ping_history.size() > 1:
		var bw: float = (g1.size.x - 40.0) / float(ping_history.size())
		for i in range(ping_history.size()):
			var bh: float = clampf(ping_history[i] / 400.0, 0.04, 1.0) * 162.0
			var bc: Color = Color("FFB41E") if ping_history[i] > 160.0 else Color("38BDF8")
			_draw_round_box(Rect2(Vector2(g1.position.x + 20 + float(i) * bw, g1.position.y + g1.size.y - 16 - bh), Vector2(maxf(5.0, bw - 5.0), bh)), bc, 2.0)

	var g2 := Rect2(Vector2(WIN_X + 26, by + 356), Vector2(WIN_W - 52, 224))
	_draw_round_box(g2, Color("090D13"), 10.0, Color("28323E"), 1.0)
	_draw_txt(Vector2(g2.position.x + 18, g2.position.y + 28), "教室电网负载占比 (%)  ·  Breaker #2 安全阈值监控", 14, Color("45D882"))
	if load_history.size() > 1:
		var bw2: float = (g2.size.x - 40.0) / float(load_history.size())
		for i in range(load_history.size()):
			var r_val: float = load_history[i]
			var bh2: float = clampf(r_val, 0.04, 1.0) * 162.0
			var bc2: Color = Color("E2001A") if r_val >= 0.85 else (Color("FFB41E") if r_val >= 0.65 else Color("45D882"))
			_draw_round_box(Rect2(Vector2(g2.position.x + 20 + float(i) * bw2, g2.position.y + g2.size.y - 16 - bh2), Vector2(maxf(5.0, bw2 - 5.0), bh2)), bc2, 2.0)


func _draw_terminal_window() -> void:
	_draw_txt(Vector2(WIN_X + 94, WIN_Y + 23), "终端 — zsh — Stronghold-Protocol (localhost:3000)", 14, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H
	draw_rect(Rect2(Vector2(WIN_X + 1, by), Vector2(WIN_W - 2, WIN_H - TITLEBAR_H - 2)), Color("070A0E"))
	for i in range(terminal_logs.size()):
		var line: String = terminal_logs[i]
		var col: Color = Color("45D882") if line.contains("localhost:3000") or line.contains("ready") else (Color("FFB41E") if line.contains("跳闸") or line.contains("拔掉") else Color("CBD5E1"))
		_draw_txt(Vector2(WIN_X + 26, by + 34 + float(i) * 32), line, 15, col)
	var cursor_y: float = by + 34 + float(terminal_logs.size()) * 32
	_draw_txt(Vector2(WIN_X + 26, cursor_y), "xue@MacBook-Pro ~ % _", 15, Color("F4F6F8"))


func _draw_settings_window() -> void:
	_draw_txt(Vector2(WIN_X + 94, WIN_Y + 23), "系统设置 — 教室硬件配置", 14, Color("E2E8F0"))
	var by: float = WIN_Y + TITLEBAR_H
	var bh: float = WIN_H - TITLEBAR_H
	draw_rect(Rect2(Vector2(WIN_X + 1, by), Vector2(260, bh - 2)), Color(0.065, 0.085, 0.115, 0.96))
	draw_line(Vector2(WIN_X + 261, by), Vector2(WIN_X + 261, by + bh - 2), Color(1, 1, 1, 0.08), 1.0)
	_draw_txt(Vector2(WIN_X + 24, by + 38), "MacBook Pro 14\" Space Black", 14, Color("F4F6F8"))
	_draw_txt(Vector2(WIN_X + 24, by + 58), "macOS Sequoia · 教室潜行模式", 12, Color("767D85"))
	var cats: Array[String] = ["Wi-Fi 网络", "电池与排插", "显示与防窥", "已装外设装备"]
	for i in range(cats.size()):
		if i == 3:
			_draw_round_box(Rect2(Vector2(WIN_X + 14, by + 84 + float(i) * 42), Vector2(232, 34)), Color("4C5E6C"), 8.0)
		_draw_txt(Vector2(WIN_X + 28, by + 106 + float(i) * 42), cats[i], 14, Color("F4F6F8") if i == 3 else Color("CBD5E1"))

	_draw_txt(Vector2(WIN_X + 296, by + 44), "已安装的真实硬件外设（课间商店升级实时同步）", 17, Color("F4F6F8"))
	var items: Array[Dictionary] = EquipmentDefs.get_items()
	for i in range(items.size()):
		var item: Dictionary = items[i]
		var id: String = String(item["id"])
		var lv: int = int(upgrades.get(id, 0))
		var ry: float = by + 76 + float(i) * 80.0
		_draw_round_box(Rect2(Vector2(WIN_X + 296, ry), Vector2(WIN_W - 330, 68)), Color("0C1118"), 10.0, Color("4C5E6C") if lv > 0 else Color("28323E"), 1.0)
		var eq_tex: Texture2D = HudTheme.load_icon_tex("equip_" + id + ".png")
		if eq_tex != null:
			draw_texture_rect(eq_tex, Rect2(Vector2(WIN_X + 310, ry + 10), Vector2(48, 48)), false)
		_draw_txt(Vector2(WIN_X + 372, ry + 30), String(item["name"]), 15, Color("F4F6F8"))
		_draw_txt(Vector2(WIN_X + 372, ry + 52), String(item["short_desc"]), 12, Color("94A3B8"))
		_draw_txt(Vector2(WIN_X + WIN_W - 190, ry + 40), "Lv.%d / %d" % [lv, int(item["max_level"])], 15, Color("45D882") if lv > 0 else Color("767D85"), HORIZONTAL_ALIGNMENT_RIGHT, 130)


func _draw_dock() -> void:
	var dock_w: float = 556.0
	var dock_x: float = (OS_W - dock_w) * 0.5
	var dock_r := Rect2(Vector2(dock_x, 718.0), Vector2(dock_w, 72.0))
	# Floating macOS Liquid Glass Dock capsule
	_draw_round_box(dock_r, Color(0.08, 0.11, 0.15, 0.72), 20.0, Color(0.85, 0.90, 0.96, 0.30), 1.2)

	var ix0: float = dock_x + 18.0
	var slot_w: float = 64.0
	for i in range(DOCK_ITEMS.size()):
		var item: Dictionary = DOCK_ITEMS[i]
		var app_id: String = String(item["id"])
		var is_act: bool = (app_id == active_app) or (app_id == "stronghold" and active_app == "safari")
		var is_hov: bool = (i == hover_dock_idx)
		var lift: float = -6.0 if is_hov else 0.0
		var icon_sz: float = 52.0 if is_hov else 48.0
		var sx: float = ix0 + float(i) * slot_w + (52.0 - icon_sz) * 0.5
		var sy: float = 727.0 + lift

		# Subtle icon shadow
		_draw_round_box(Rect2(Vector2(sx + 2, sy + 5), Vector2(icon_sz, icon_sz)), Color(0, 0, 0, 0.36), 12.0)
		var tex: Texture2D = _get_tex(String(item["icon"]))
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2(sx, sy), Vector2(icon_sz, icon_sz)), false)

		if is_act:
			draw_circle(Vector2(ix0 + float(i) * slot_w + 26.0, 783.0), 2.8, Color("F4F6F8"))

		if is_hov:
			var tip_r := Rect2(Vector2(ix0 + float(i) * slot_w - 16.0, 686.0), Vector2(84, 24))
			_draw_round_box(tip_r, Color(0.06, 0.09, 0.13, 0.92), 7.0, Color(1, 1, 1, 0.18), 1.0)
			_draw_txt(Vector2(tip_r.position.x, 703.0), String(item["label"]), 12, Color("F4F6F8"), HORIZONTAL_ALIGNMENT_CENTER, 84)

	# Dock divider & authentic mesh Trash icon
	var div_x: float = ix0 + float(DOCK_ITEMS.size()) * slot_w + 6.0
	draw_line(Vector2(div_x, 730.0), Vector2(div_x, 776.0), Color(1, 1, 1, 0.22), 1.2)
	var trash_tex: Texture2D = _get_tex("dock_trash.png")
	if trash_tex != null:
		draw_texture_rect(trash_tex, Rect2(Vector2(div_x + 14.0, 728.0), Vector2(46, 46)), false)
