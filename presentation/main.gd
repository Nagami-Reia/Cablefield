extends Node

## Cablefield Main Scene Controller — Connects RoundController, Classroom3D, HUD, and both MiniGames.

var controller: RoundController = RoundController.new()
var classroom_3d: Classroom3D = null
var ui_root: Control = null
var cjk_font: Font = null
var ui_theme: Theme = null

# Mini-games
var laptop_game: LaptopSpaceShooter = null
var phone_game: PhoneNeonSnake = null

# HUD Refs
var lbl_round_title: Label = null
var lbl_round_rule: Label = null
var lbl_bell: Label = null
var lbl_teacher_hp: Label = null
var bar_teacher_hp: ProgressBar = null
var lbl_suspicion: Label = null
var bar_suspicion: ProgressBar = null

var lbl_power: Label = null
var bar_power: ProgressBar = null
var lbl_wifi: Label = null
var lbl_economy: Label = null
var lbl_energy: Label = null
var bar_energy: ProgressBar = null

var lbl_event: Label = null
var event_panel: PanelContainer = null

var laptop_panel: PanelContainer = null
var lbl_laptop_status: Label = null
var bar_lap_bat: ProgressBar = null
var bar_lap_temp: ProgressBar = null
var btn_autofire: Button = null

var phone_panel: PanelContainer = null
var lbl_phone_status: Label = null
var bar_phone_bat: ProgressBar = null

var btn_hide: Button = null
var btn_strip: Button = null
var btn_reset: Button = null
var btn_wifi_boost: Button = null
var btn_attack: Button = null
var btn_cam: Button = null

# Modals
var hud_layer: Control = null
var title_modal: Control = null
var shop_modal: Control = null
var shop_grid: GridContainer = null
var lbl_shop_cash: Label = null
var lbl_shop_header: Label = null
var result_modal: Control = null
var lbl_result_title: Label = null
var lbl_result_body: Label = null
var btn_result_primary: Button = null
var btn_result_shop: Button = null

# Screenshot automation
var capture_dir: String = ""
var capture_started: bool = false


func _ready() -> void:
	var built: Dictionary = HudTheme.build_theme()
	ui_theme = built["theme"]
	cjk_font = built["font"]

	classroom_3d = Classroom3D.new()
	classroom_3d.name = "Classroom3D"
	add_child(classroom_3d)

	_build_ui()
	_sync_all_ui(0.016)

	# Check CLI args for screenshot capture mode
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-shots="):
			capture_dir = arg.trim_prefix("--capture-shots=").strip_edges().trim_prefix("\"").trim_suffix("\"")
			break

	if not capture_dir.is_empty():
		capture_started = true
		call_deferred("_run_screenshot_capture")


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.001, 0.05)

	controller.step(dt)
	if classroom_3d != null:
		classroom_3d.sync_from_controller(controller, dt)

	if controller.state == RoundController.State.PLAYING:
		_sync_minigames(dt)

	_sync_all_ui(dt)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return

	if controller.state != RoundController.State.PLAYING:
		if ke.keycode == KEY_ENTER or ke.keycode == KEY_SPACE:
			if controller.state == RoundController.State.TITLE:
				_on_start_campaign()
		return

	# Forward to focused mini-game first
	if controller.device_sim.active_device == "laptop" and laptop_game != null:
		if laptop_game.handle_key_input(ke):
			get_viewport().set_input_as_handled()
			return
	elif controller.device_sim.active_device == "phone" and phone_game != null:
		if phone_game.handle_key_input(ke):
			get_viewport().set_input_as_handled()
			return

	# Global tactical hotkeys
	match ke.keycode:
		KEY_1:
			_focus_device("laptop")
		KEY_2:
			_focus_device("phone")
		KEY_H:
			controller.toggle_hide()
		KEY_C:
			controller.toggle_strip()
		KEY_R:
			controller.reset_breaker()
		KEY_3:
			controller.activate_wifi_boost()
		KEY_4:
			controller.activate_teacher_attack()
		KEY_TAB:
			if classroom_3d != null:
				classroom_3d.toggle_camera_view()
		KEY_P:
			controller.open_shop()
			_rebuild_shop_cards()


func _focus_device(dev: String) -> void:
	controller.set_active_device(dev)
	if laptop_game != null:
		laptop_game.set_focused(dev == "laptop")
	if phone_game != null:
		phone_game.set_focused(dev == "phone")


func _sync_minigames(dt: float) -> void:
	var dev: DeviceSim = controller.device_sim
	var wifi: WifiSim = controller.wifi_sim

	if laptop_game != null:
		var lap_focus: bool = (dev.active_device == "laptop")
		laptop_game.set_focused(lap_focus)
		laptop_game.set_hidden(dev.is_hidden)
		laptop_game.sync_environment(dev.laptop_powered, dev.laptop_perf, wifi.ping_ms, wifi.packet_loss)
		if lap_focus:
			laptop_game.step_game(dt)

	if phone_game != null:
		var ph_focus: bool = (dev.active_device == "phone")
		phone_game.set_focused(ph_focus)
		phone_game.set_hidden(dev.is_hidden)
		phone_game.sync_environment(dev.phone_powered, 1.0, wifi.ping_ms, wifi.packet_loss)
		if ph_focus:
			phone_game.step_game(dt)


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "UILayer"
	add_child(canvas)

	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.theme = ui_theme
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui_root)

	hud_layer = Control.new()
	hud_layer.name = "HUDLayer"
	hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hud_layer)

	_build_top_bar(hud_layer)
	_build_telemetry_card(hud_layer)
	_build_event_toast(hud_layer)
	_build_bottom_dock(hud_layer)

	_build_title_modal(ui_root)
	_build_shop_modal(ui_root)
	_build_result_modal(ui_root)


func _build_top_bar(parent: Control) -> void:
	var bar := PanelContainer.new()
	bar.position = Vector2(12, 10)
	bar.size = Vector2(1256, 56)
	bar.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.05, 0.09, 0.13, 0.88), HudTheme.PANEL_BORDER, 8))
	parent.add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	bar.add_child(hbox)

	# Round Info
	var round_box := VBoxContainer.new()
	round_box.custom_minimum_size = Vector2(300, 0)
	lbl_round_title = Label.new()
	lbl_round_title.add_theme_font_size_override("font_size", 15)
	lbl_round_title.add_theme_color_override("font_color", HudTheme.CYAN)
	lbl_round_rule = Label.new()
	lbl_round_rule.add_theme_font_size_override("font_size", 11)
	lbl_round_rule.add_theme_color_override("font_color", HudTheme.TEXT_MUTED)
	round_box.add_child(lbl_round_title)
	round_box.add_child(lbl_round_rule)
	hbox.add_child(round_box)

	# Teacher HP
	var hp_box := VBoxContainer.new()
	hp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_teacher_hp = Label.new()
	lbl_teacher_hp.add_theme_font_size_override("font_size", 12)
	bar_teacher_hp = ProgressBar.new()
	bar_teacher_hp.custom_minimum_size = Vector2(210, 14)
	bar_teacher_hp.show_percentage = false
	bar_teacher_hp.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(Color(0.95, 0.34, 0.34)))
	hp_box.add_child(lbl_teacher_hp)
	hp_box.add_child(bar_teacher_hp)
	hbox.add_child(hp_box)

	# Suspicion
	var susp_box := VBoxContainer.new()
	susp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_suspicion = Label.new()
	lbl_suspicion.add_theme_font_size_override("font_size", 12)
	bar_suspicion = ProgressBar.new()
	bar_suspicion.custom_minimum_size = Vector2(210, 14)
	bar_suspicion.show_percentage = false
	bar_suspicion.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.AMBER))
	susp_box.add_child(lbl_suspicion)
	susp_box.add_child(bar_suspicion)
	hbox.add_child(susp_box)

	# Bell countdown
	var bell_box := VBoxContainer.new()
	bell_box.custom_minimum_size = Vector2(110, 0)
	var bell_cap := Label.new()
	bell_cap.text = "距下课铃"
	bell_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bell_cap.add_theme_font_size_override("font_size", 11)
	bell_cap.add_theme_color_override("font_color", HudTheme.TEXT_MUTED)
	lbl_bell = Label.new()
	lbl_bell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_bell.add_theme_font_size_override("font_size", 20)
	lbl_bell.add_theme_color_override("font_color", Color(0.98, 0.94, 0.72))
	bell_box.add_child(bell_cap)
	bell_box.add_child(lbl_bell)
	hbox.add_child(bell_box)


func _build_telemetry_card(parent: Control) -> void:
	var card := PanelContainer.new()
	card.position = Vector2(12, 76)
	card.size = Vector2(236, 178)
	card.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.05, 0.09, 0.13, 0.84), HudTheme.PANEL_BORDER, 8))
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	lbl_power = Label.new()
	lbl_power.add_theme_font_size_override("font_size", 12)
	bar_power = ProgressBar.new()
	bar_power.custom_minimum_size = Vector2(0, 12)
	bar_power.show_percentage = false
	vbox.add_child(lbl_power)
	vbox.add_child(bar_power)

	lbl_wifi = Label.new()
	lbl_wifi.add_theme_font_size_override("font_size", 12)
	vbox.add_child(lbl_wifi)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	lbl_economy = Label.new()
	lbl_economy.add_theme_font_size_override("font_size", 12)
	lbl_economy.add_theme_color_override("font_color", Color(0.98, 0.85, 0.36))
	vbox.add_child(lbl_economy)

	lbl_energy = Label.new()
	lbl_energy.add_theme_font_size_override("font_size", 12)
	lbl_energy.add_theme_color_override("font_color", HudTheme.CYAN)
	bar_energy = ProgressBar.new()
	bar_energy.custom_minimum_size = Vector2(0, 11)
	bar_energy.show_percentage = false
	bar_energy.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.CYAN))
	vbox.add_child(lbl_energy)
	vbox.add_child(bar_energy)


func _build_event_toast(parent: Control) -> void:
	event_panel = PanelContainer.new()
	event_panel.position = Vector2(900, 76)
	event_panel.size = Vector2(368, 42)
	event_panel.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.06, 0.12, 0.17, 0.86), Color(0.0, 0.83, 1.0, 0.45), 8))
	parent.add_child(event_panel)

	lbl_event = Label.new()
	lbl_event.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_event.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_event.add_theme_font_size_override("font_size", 12)
	event_panel.add_child(lbl_event)


func _build_bottom_dock(parent: Control) -> void:
	# 1. Laptop Panel (STAR BREAKER)
	laptop_panel = PanelContainer.new()
	laptop_panel.position = Vector2(12, 514)
	laptop_panel.size = Vector2(468, 274)
	laptop_panel.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.055, 0.09, 0.135, 0.94), HudTheme.CYAN, 10, 2))
	parent.add_child(laptop_panel)

	var lap_vbox := VBoxContainer.new()
	lap_vbox.add_theme_constant_override("separation", 5)
	laptop_panel.add_child(lap_vbox)

	var lap_hdr := HBoxContainer.new()
	lap_hdr.add_theme_constant_override("separation", 8)
	var lap_title := Label.new()
	lap_title.text = "[1] 笔记本 · STAR BREAKER"
	lap_title.add_theme_font_size_override("font_size", 12)
	lap_title.add_theme_color_override("font_color", HudTheme.CYAN)
	lap_hdr.add_child(lap_title)

	lbl_laptop_status = Label.new()
	lbl_laptop_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_laptop_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_laptop_status.add_theme_font_size_override("font_size", 11)
	lap_hdr.add_child(lbl_laptop_status)

	btn_autofire = Button.new()
	btn_autofire.text = "自动火: 开"
	btn_autofire.add_theme_font_size_override("font_size", 11)
	btn_autofire.pressed.connect(func():
		if laptop_game != null:
			laptop_game.toggle_auto_fire()
	)
	lap_hdr.add_child(btn_autofire)
	lap_vbox.add_child(lap_hdr)

	laptop_game = LaptopSpaceShooter.new()
	laptop_game.custom_minimum_size = Vector2(442, 206)
	laptop_game.set_font(cjk_font)
	laptop_game.setup("laptop")
	laptop_game.score_earned.connect(func(pts: int, csh: int, eng: float):
		controller.add_minigame_score(pts, csh, eng)
	)
	laptop_game.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_focus_device("laptop")
	)
	lap_vbox.add_child(laptop_game)

	var lap_bars := HBoxContainer.new()
	lap_bars.add_theme_constant_override("separation", 10)
	bar_lap_bat = ProgressBar.new()
	bar_lap_bat.custom_minimum_size = Vector2(180, 10)
	bar_lap_bat.show_percentage = false
	bar_lap_bat.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.EMERALD))
	bar_lap_temp = ProgressBar.new()
	bar_lap_temp.custom_minimum_size = Vector2(180, 10)
	bar_lap_temp.show_percentage = false
	bar_lap_temp.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.AMBER))
	lap_bars.add_child(_make_mini_label("电", 10))
	lap_bars.add_child(bar_lap_bat)
	lap_bars.add_child(_make_mini_label("温", 10))
	lap_bars.add_child(bar_lap_temp)
	lap_vbox.add_child(lap_bars)

	# 2. Smartphone Panel (SIGNAL SNAKE + compact clickable D-Pad)
	phone_panel = PanelContainer.new()
	phone_panel.position = Vector2(492, 514)
	phone_panel.size = Vector2(362, 274)
	phone_panel.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.05, 0.095, 0.125, 0.94), HudTheme.EMERALD, 10, 2))
	parent.add_child(phone_panel)

	var ph_vbox := VBoxContainer.new()
	ph_vbox.add_theme_constant_override("separation", 5)
	phone_panel.add_child(ph_vbox)

	var ph_hdr := HBoxContainer.new()
	var ph_title := Label.new()
	ph_title.text = "[2] 手机 · SIGNAL SNAKE"
	ph_title.add_theme_font_size_override("font_size", 12)
	ph_title.add_theme_color_override("font_color", HudTheme.EMERALD)
	ph_hdr.add_child(ph_title)
	lbl_phone_status = Label.new()
	lbl_phone_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_phone_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_phone_status.add_theme_font_size_override("font_size", 11)
	ph_hdr.add_child(lbl_phone_status)
	ph_vbox.add_child(ph_hdr)

	var ph_body := HBoxContainer.new()
	ph_body.add_theme_constant_override("separation", 8)
	ph_vbox.add_child(ph_body)

	phone_game = PhoneNeonSnake.new()
	phone_game.custom_minimum_size = Vector2(216, 206)
	phone_game.set_font(cjk_font)
	phone_game.setup("phone")
	phone_game.score_earned.connect(func(pts: int, csh: int, eng: float):
		controller.add_minigame_score(pts, csh, eng)
	)
	phone_game.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_focus_device("phone")
	)
	ph_body.add_child(phone_game)

	# Compact D-pad column
	var dpad_col := VBoxContainer.new()
	dpad_col.alignment = BoxContainer.ALIGNMENT_CENTER
	dpad_col.add_theme_constant_override("separation", 5)
	var badge_stealth := Label.new()
	badge_stealth.text = "离线免延迟\n隐蔽 -60%"
	badge_stealth.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_stealth.add_theme_font_size_override("font_size", 11)
	badge_stealth.add_theme_color_override("font_color", Color(0.50, 0.96, 0.78))
	dpad_col.add_child(badge_stealth)

	var dpad_grid := GridContainer.new()
	dpad_grid.columns = 3
	dpad_grid.add_theme_constant_override("h_separation", 4)
	dpad_grid.add_theme_constant_override("v_separation", 4)
	dpad_grid.add_child(Control.new())
	dpad_grid.add_child(_make_dpad_btn("▲", Vector2i.UP))
	dpad_grid.add_child(Control.new())
	dpad_grid.add_child(_make_dpad_btn("◀", Vector2i.LEFT))
	dpad_grid.add_child(_make_dpad_btn("▼", Vector2i.DOWN))
	dpad_grid.add_child(_make_dpad_btn("▶", Vector2i.RIGHT))
	dpad_col.add_child(dpad_grid)
	ph_body.add_child(dpad_col)

	var ph_bars := HBoxContainer.new()
	ph_bars.add_theme_constant_override("separation", 8)
	ph_bars.add_child(_make_mini_label("手机电量", 10))
	bar_phone_bat = ProgressBar.new()
	bar_phone_bat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_phone_bat.custom_minimum_size = Vector2(0, 10)
	bar_phone_bat.show_percentage = false
	bar_phone_bat.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.EMERALD))
	ph_bars.add_child(bar_phone_bat)
	ph_vbox.add_child(ph_bars)

	# 3. Tactical Action Hotbar Panel
	var action_panel := PanelContainer.new()
	action_panel.position = Vector2(866, 514)
	action_panel.size = Vector2(402, 274)
	action_panel.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.055, 0.095, 0.135, 0.92), HudTheme.PANEL_BORDER, 10, 1))
	parent.add_child(action_panel)

	var act_vbox := VBoxContainer.new()
	act_vbox.add_theme_constant_override("separation", 8)
	action_panel.add_child(act_vbox)

	var act_title := Label.new()
	act_title.text = "战术控制 · 线路与技能"
	act_title.add_theme_font_size_override("font_size", 13)
	act_title.add_theme_color_override("font_color", HudTheme.CYAN)
	act_vbox.add_child(act_title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	act_vbox.add_child(grid)

	btn_hide = _make_action_btn("[H] 老板键伪装", func(): controller.toggle_hide())
	btn_strip = _make_action_btn("[C] 断开/插上排插", func(): controller.toggle_strip())
	btn_reset = _make_action_btn("[R] 复位断路器", func(): controller.reset_breaker())
	btn_wifi_boost = _make_action_btn("[3] Wi-Fi 稳频", func(): controller.activate_wifi_boost())
	btn_attack = _make_action_btn("[4] 过载冲击 (-40)", func(): controller.activate_teacher_attack())
	btn_cam = _make_action_btn("[TAB] 切换俯视", func():
		if classroom_3d != null:
			classroom_3d.toggle_camera_view()
	)
	grid.add_child(btn_hide)
	grid.add_child(btn_strip)
	grid.add_child(btn_reset)
	grid.add_child(btn_wifi_boost)
	grid.add_child(btn_attack)
	grid.add_child(btn_cam)

	var tip := Label.new()
	tip.text = "提示: A/D移动 · Space射击 · 方向键控蛇 · 得分积攒能量冲击老师！"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", HudTheme.TEXT_MUTED)
	act_vbox.add_child(tip)


func _build_title_modal(parent: Control) -> void:
	title_modal = Control.new()
	title_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(title_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.06, 0.09, 0.62)
	title_modal.add_child(dim)

	var card := PanelContainer.new()
	card.position = Vector2(310, 145)
	card.size = Vector2(660, 490)
	card.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.055, 0.095, 0.14, 0.96), HudTheme.CYAN, 14, 2))
	title_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := Label.new()
	title.text = "CABLEFIELD · 教室电网潜行"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", HudTheme.CYAN)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "管好电闸、扛住拥堵校园网、切换双设备实玩小游戏，闯过 4 节严师突击课！"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", HudTheme.TEXT_MUTED)
	vb.add_child(sub)

	var rounds_box := VBoxContainer.new()
	rounds_box.add_theme_constant_override("separation", 5)
	for r: Dictionary in RoundDefs.get_rounds():
		var rl := Label.new()
		rl.text = "• %s  —  %s" % [String(r["title"]), String(r["rule_tag"])]
		rl.add_theme_font_size_override("font_size", 12)
		rounds_box.add_child(rl)
	vb.add_child(rounds_box)

	var ctrl_box := PanelContainer.new()
	ctrl_box.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.04, 0.075, 0.11, 0.92), Color(0.06, 0.73, 0.51, 0.55), 8))
	var cl := Label.new()
	cl.text = "双设备实玩操作:\n• [1] 笔记本 · STAR BREAKER: A/D 或 ←/→ 移动，Space/自动开火 (受断电、过热、Wi-Fi延迟影响)\n• [2] 手机 · SIGNAL SNAKE: WASD/方向键或点击按键控蛇 (离线免延迟，被发现概率 -60%)\n• [H] 老板键伪装  [C] 排插开关  [R] 复位电闸  [3] Wi-Fi稳频  [4] 过载冲击  [TAB] 战术视角"
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl.add_theme_font_size_override("font_size", 12)
	ctrl_box.add_child(cl)
	vb.add_child(ctrl_box)

	var start_btn := Button.new()
	start_btn.text = "开始第 1 节"
	start_btn.custom_minimum_size = Vector2(240, 46)
	start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_btn.add_theme_font_size_override("font_size", 16)
	start_btn.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.04, 0.44, 0.56), HudTheme.CYAN, 8))
	start_btn.pressed.connect(_on_start_campaign)
	vb.add_child(start_btn)


func _build_shop_modal(parent: Control) -> void:
	shop_modal = Control.new()
	shop_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_modal.visible = false
	parent.add_child(shop_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.06, 0.09, 0.72)
	shop_modal.add_child(dim)

	var card := PanelContainer.new()
	card.position = Vector2(200, 108)
	card.size = Vector2(880, 560)
	card.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.055, 0.095, 0.14, 0.97), HudTheme.AMBER, 14, 2))
	shop_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var hdr := HBoxContainer.new()
	lbl_shop_header = Label.new()
	lbl_shop_header.text = "课间整备商店 · 升级你的课桌装备"
	lbl_shop_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_shop_header.add_theme_font_size_override("font_size", 22)
	lbl_shop_header.add_theme_color_override("font_color", HudTheme.AMBER)
	hdr.add_child(lbl_shop_header)

	lbl_shop_cash = Label.new()
	lbl_shop_cash.add_theme_font_size_override("font_size", 20)
	lbl_shop_cash.add_theme_color_override("font_color", Color(0.98, 0.88, 0.36))
	hdr.add_child(lbl_shop_cash)
	vb.add_child(hdr)

	shop_grid = GridContainer.new()
	shop_grid.columns = 3
	shop_grid.add_theme_constant_override("h_separation", 12)
	shop_grid.add_theme_constant_override("v_separation", 12)
	shop_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(shop_grid)

	var next_btn := Button.new()
	next_btn.text = "进入下一节"
	next_btn.custom_minimum_size = Vector2(240, 46)
	next_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	next_btn.add_theme_font_size_override("font_size", 16)
	next_btn.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.06, 0.44, 0.34), HudTheme.EMERALD, 8))
	next_btn.pressed.connect(func():
		controller.next_round()
	)
	vb.add_child(next_btn)


func _rebuild_shop_cards() -> void:
	if shop_grid == null:
		return
	for ch: Node in shop_grid.get_children():
		ch.queue_free()

	lbl_shop_cash.text = "当前资金: ¥%d" % controller.cash
	for item: Dictionary in EquipmentDefs.get_items():
		var item_id: String = String(item["id"])
		var cur_lv: int = int(controller.upgrades.get(item_id, 0))
		var max_lv: int = int(item["max_level"])
		var cost: int = int(item["cost"])
		var accent: Color = item["accent"]

		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(260, 165)
		p.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.07, 0.12, 0.17, 0.96), accent, 10, 1))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 7)
		p.add_child(vb)

		var nm := Label.new()
		nm.text = String(item["name"])
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", accent)
		vb.add_child(nm)

		var lv_lbl := Label.new()
		lv_lbl.text = "等级: Lv.%d / %d" % [cur_lv, max_lv]
		lv_lbl.add_theme_font_size_override("font_size", 12)
		lv_lbl.add_theme_color_override("font_color", HudTheme.TEXT_MUTED)
		vb.add_child(lv_lbl)

		var desc := Label.new()
		desc.text = String(item["short_desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc.add_theme_font_size_override("font_size", 13)
		vb.add_child(desc)

		var buy_btn := Button.new()
		if cur_lv >= max_lv:
			buy_btn.text = "已满级"
			buy_btn.disabled = true
		else:
			buy_btn.text = "购买 (¥%d)" % cost
			buy_btn.disabled = controller.cash < cost
			buy_btn.pressed.connect(func():
				if controller.buy_upgrade(item_id):
					_rebuild_shop_cards()
			)
		vb.add_child(buy_btn)
		shop_grid.add_child(p)


func _build_result_modal(parent: Control) -> void:
	result_modal = Control.new()
	result_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_modal.visible = false
	parent.add_child(result_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.06, 0.09, 0.72)
	result_modal.add_child(dim)

	var card := PanelContainer.new()
	card.position = Vector2(360, 210)
	card.size = Vector2(560, 340)
	card.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color(0.055, 0.095, 0.14, 0.97), HudTheme.CYAN, 14, 2))
	result_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	card.add_child(vb)

	lbl_result_title = Label.new()
	lbl_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_result_title.add_theme_font_size_override("font_size", 26)
	vb.add_child(lbl_result_title)

	lbl_result_body = Label.new()
	lbl_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_result_body.add_theme_font_size_override("font_size", 14)
	vb.add_child(lbl_result_body)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	vb.add_child(btns)

	btn_result_shop = Button.new()
	btn_result_shop.text = "前往课间商店"
	btn_result_shop.custom_minimum_size = Vector2(180, 42)
	btn_result_shop.pressed.connect(func():
		controller.open_shop()
		_rebuild_shop_cards()
	)
	btns.add_child(btn_result_shop)

	btn_result_primary = Button.new()
	btn_result_primary.custom_minimum_size = Vector2(180, 42)
	btn_result_primary.pressed.connect(_on_result_primary_pressed)
	btns.add_child(btn_result_primary)


func _on_start_campaign() -> void:
	controller.start_campaign()
	if laptop_game != null:
		laptop_game.restart_game()
	if phone_game != null:
		phone_game.restart_game()
	_focus_device("laptop")


func _on_result_primary_pressed() -> void:
	match controller.state:
		RoundController.State.ROUND_CLEAR:
			controller.next_round()
		RoundController.State.GAME_OVER:
			controller.restart_current_round()
		RoundController.State.CAMPAIGN_VICTORY:
			_on_start_campaign()


func _sync_all_ui(_dt: float) -> void:
	if title_modal == null or hud_layer == null:
		return
	var st: RoundController.State = controller.state
	var is_play: bool = (st == RoundController.State.PLAYING)

	title_modal.visible = (st == RoundController.State.TITLE)
	shop_modal.visible = (st == RoundController.State.PREP_SHOP)
	result_modal.visible = (
		st == RoundController.State.ROUND_CLEAR
		or st == RoundController.State.GAME_OVER
		or st == RoundController.State.CAMPAIGN_VICTORY
	)
	hud_layer.visible = (st != RoundController.State.TITLE)

	if st == RoundController.State.ROUND_CLEAR:
		lbl_result_title.text = "下课胜利！"
		lbl_result_title.add_theme_color_override("font_color", HudTheme.EMERALD)
		var mode_cn: String = "击溃老师" if controller.last_win_mode == "ELIMINATION" else "坚持到下课"
		lbl_result_body.text = "完成方式: %s\n当前总分: %d   资金: ¥%d" % [mode_cn, controller.score, controller.cash]
		btn_result_shop.visible = true
		btn_result_primary.text = "跳过商店，下一节"
	elif st == RoundController.State.GAME_OVER:
		lbl_result_title.text = "被抓包了！"
		lbl_result_title.add_theme_color_override("font_color", HudTheme.CRIMSON)
		lbl_result_body.text = "%s\n当前总分: %d" % [controller.last_fail_reason, controller.score]
		btn_result_shop.visible = false
		btn_result_primary.text = "重玩本节"
	elif st == RoundController.State.CAMPAIGN_VICTORY:
		lbl_result_title.text = "全 4 节通关！"
		lbl_result_title.add_theme_color_override("font_color", HudTheme.CYAN)
		lbl_result_body.text = "你成功躲过全部老师的巡查并完成了双设备挑战！\n最终总分: %d   剩余资金: ¥%d" % [controller.score, controller.cash]
		btn_result_shop.visible = false
		btn_result_primary.text = "重新挑战"

	# Top bar
	lbl_round_title.text = String(controller.current_round_cfg.get("title", ""))
	lbl_round_rule.text = String(controller.current_round_cfg.get("rule_tag", ""))
	var secs: int = maxi(0, int(ceil(controller.bell_remaining)))
	lbl_bell.text = "%02d:%02d" % [secs / 60, secs % 60]

	var t: TeacherAISim = controller.teacher_sim
	lbl_teacher_hp.text = "老师 %s HP: %d / %d%s" % [t.teacher_name, int(round(t.hp)), int(round(t.max_hp)), " [晕眩]" if t.stun_timer > 0.0 else ""]
	bar_teacher_hp.max_value = maxf(1.0, t.max_hp)
	bar_teacher_hp.value = t.hp

	lbl_suspicion.text = "怀疑度: %d%% %s" % [int(round(t.suspicion)), "(伪装冷却中)" if controller.device_sim.is_hidden else ("(被看到!)" if t.seeing_player else "")]
	bar_suspicion.max_value = 100.0
	bar_suspicion.value = t.suspicion

	# Telemetry
	var p: PowerGridSim = controller.power_sim
	var p_tag: String = "正常"
	var p_col: Color = HudTheme.EMERALD
	if p.tripped:
		p_tag = "已跳闸! (%.1fs)" % p.reset_cooldown
		p_col = HudTheme.CRIMSON
	elif not p.strip_connected:
		p_tag = "排插断开"
		p_col = HudTheme.TEXT_MUTED
	elif p.warning:
		p_tag = "过载警告!"
		p_col = HudTheme.AMBER
	lbl_power.text = "电网负载: %.1f / %.1fA · %s" % [p.current_amps, p.breaker_cap_amps, p_tag]
	lbl_power.add_theme_color_override("font_color", p_col)
	bar_power.max_value = maxf(1.0, p.breaker_cap_amps)
	bar_power.value = p.current_amps
	bar_power.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(p_col))

	var w: WifiSim = controller.wifi_sim
	var w_state: String = "稳频中 %.0fs" % w.boost_remaining if w.boost_remaining > 0.0 else ("断线!" if w.disconnected else ("拥堵" if w.ping_ms >= 150.0 else "良好"))
	var w_col: Color = HudTheme.CYAN if w.boost_remaining > 0.0 else (HudTheme.CRIMSON if w.disconnected else (HudTheme.AMBER if w.ping_ms >= 150.0 else HudTheme.EMERALD))
	lbl_wifi.text = "校园 Wi-Fi: %dms  丢包 %d%%  [%s]" % [int(round(w.ping_ms)), int(round(w.packet_loss * 100.0)), w_state]
	lbl_wifi.add_theme_color_override("font_color", w_col)

	lbl_economy.text = "资金: ¥%d   总分: %d" % [controller.cash, controller.score]
	lbl_energy.text = "过载冲击能量: %d / 100" % int(round(controller.skill_energy))
	bar_energy.max_value = 100.0
	bar_energy.value = controller.skill_energy

	# Event toast
	var view_str: String = "战术俯视" if (classroom_3d != null and classroom_3d.tactical_view) else "第一人称"
	lbl_event.text = "%s  |  视角: %s" % [controller.last_event_text, view_str]

	# Devices
	var d: DeviceSim = controller.device_sim
	bar_lap_bat.max_value = 100.0
	bar_lap_bat.value = d.laptop_battery
	bar_lap_temp.max_value = 100.0
	bar_lap_temp.value = d.laptop_thermal
	lbl_laptop_status.text = "电 %d%% · %d°C" % [int(round(d.laptop_battery)), int(round(d.laptop_thermal))]
	if laptop_game != null:
		btn_autofire.text = "自动火: %s" % ("开" if laptop_game.auto_fire else "关")

	bar_phone_bat.max_value = 100.0
	bar_phone_bat.value = d.phone_battery
	lbl_phone_status.text = "电 %d%% · OFFLINE" % int(round(d.phone_battery))

	# Action buttons
	btn_hide.text = "[H] 取消伪装" if d.is_hidden else "[H] 老板键伪装"
	btn_strip.text = "[C] 拔掉排插" if p.strip_connected else "[C] 插上排插"
	btn_reset.text = "[R] 冷却 %.1fs" % p.reset_cooldown if (p.tripped and p.reset_cooldown > 0.0) else "[R] 复位断路器"
	btn_reset.disabled = not is_play or not p.tripped or p.reset_cooldown > 0.0
	btn_wifi_boost.text = "[3] 稳频 %.0fs" % w.boost_remaining if w.boost_remaining > 0.0 else ("[3] 冷却 %.0fs" % w.boost_cooldown if w.boost_cooldown > 0.0 else "[3] Wi-Fi 稳频")
	btn_wifi_boost.disabled = not is_play or w.boost_cooldown > 0.0
	btn_attack.text = "[4] 过载冲击 (-40)"
	btn_attack.disabled = not is_play or controller.skill_energy < RoundController.TEACHER_ATTACK_ENERGY_COST
	btn_cam.text = "[TAB] 回第一人称" if (classroom_3d != null and classroom_3d.tactical_view) else "[TAB] 战术俯视"


func _make_mini_label(txt: String, size_px: int) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", HudTheme.TEXT_MUTED)
	return l


func _make_dpad_btn(symbol: String, vec: Vector2i) -> Button:
	var b := Button.new()
	b.text = symbol
	b.custom_minimum_size = Vector2(36, 36)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(func():
		_focus_device("phone")
		if phone_game != null:
			phone_game.queue_direction(vec)
	)
	return b


func _make_action_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(178, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	return b


func _run_screenshot_capture() -> void:
	DirAccess.make_dir_recursive_absolute(capture_dir)

	# 1. Live Round 1 playing, Laptop Star Breaker mid-battle
	_on_start_campaign()
	if classroom_3d != null:
		classroom_3d.set_tactical_view(false)
		classroom_3d.snap_camera_immediate()
	_focus_device("laptop")
	if laptop_game != null:
		laptop_game.player_x = 148.0
		laptop_game.fire_player_laser()
	for i in range(45):
		controller.step(0.03)
		if classroom_3d != null:
			classroom_3d.sync_from_controller(controller, 0.03)
		_sync_minigames(0.03)
		if i % 10 == 0 and laptop_game != null:
			laptop_game.fire_player_laser()
	await _wait_frames(8)
	_save_shot("godot_shot_round1_laptop.png")

	# 2. Tactical Camera View, Smartphone Signal Snake active, Round 3 Wi-Fi congestion badge
	controller.start_round(2)
	controller.cash = 240
	if classroom_3d != null:
		classroom_3d.set_tactical_view(true)
		classroom_3d.snap_camera_immediate()
	_focus_device("phone")
	if phone_game != null:
		phone_game.queue_direction(Vector2i.UP)
	for i in range(36):
		controller.step(0.04)
		if classroom_3d != null:
			classroom_3d.sync_from_controller(controller, 0.04)
		_sync_minigames(0.04)
		if i == 10 and phone_game != null:
			phone_game.queue_direction(Vector2i.RIGHT)
		if i == 20 and phone_game != null:
			phone_game.queue_direction(Vector2i.DOWN)
	await _wait_frames(8)
	_save_shot("godot_shot_tactical_phone.png")

	# 3. Prep Shop Modal cleanly showing all 6 upgrades
	controller.cash = 320
	controller.buy_upgrade("surge_strip")
	controller.open_shop()
	_rebuild_shop_cards()
	await _wait_frames(8)
	_save_shot("godot_shot_prep_shop.png")

	print("CAPTURE_DONE dir=%s" % capture_dir)
	get_tree().quit(0)


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _save_shot(filename: String) -> void:
	var full_path: String = capture_dir.path_join(filename)
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		var err: Error = img.save_png(full_path)
		print("SAVED_SHOT %s err=%d size=%dx%d" % [full_path, err, img.get_width(), img.get_height()])
	else:
		push_error("Failed to capture viewport image for %s" % filename)
