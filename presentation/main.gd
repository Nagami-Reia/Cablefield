extends Node

## Cablefield Main Scene Controller — Cold Precision German Instrument UI + iOS 27 Liquid Glass.

const TEACHER_PORTRAITS: Array[String] = [
	"teacher_chen.png",
	"teacher_lin.png",
	"teacher_wu.png",
	"teacher_zhang.png",
]

const EQUIP_ICONS: Dictionary = {
	"power_bank": "equip_power_bank.png",
	"surge_strip": "equip_surge_strip.png",
	"wifi_booster": "equip_wifi_booster.png",
	"cooling_pad": "equip_cooling_pad.png",
	"privacy_screen": "equip_privacy_screen.png",
	"overclock_mod": "equip_overclock_mod.png",
}

const EQUIP_EN_NAMES: Dictionary = {
	"power_bank": "HIGH-CAPACITY CELL BANK",
	"surge_strip": "SURGE-GUARD POWER STRIP",
	"wifi_booster": "DUAL-BAND REPEATER",
	"cooling_pad": "SILENT TURBINE DOCK",
	"privacy_screen": "MICRO-LOUVER PRIVACY GLASS",
	"overclock_mod": "QUARTZ OVERCLOCK MODULE",
}

var controller: RoundController = RoundController.new()
var classroom_3d: Classroom3D = null
var ui_root: Control = null
var cjk_font: Font = null
var ui_theme: Theme = null

# Single active device containers & switcher
var laptop_unit: Control = null
var phone_unit: Control = null
var laptop_game: LaptopStrongholdProtocol = null
var phone_game: PhoneNeonSnake = null
var laptop_frame_rect: TextureRect = null
var phone_frame_rect: TextureRect = null
var phone_dpad_row: Control = null
var tactical_pill: Control = null
var btn_switch_laptop: Button = null
var btn_switch_phone: Button = null
var active_tween: Tween = null
const LAPTOP_UNIT_HOME_Y: float = 306.0
const PHONE_UNIT_HOME_Y: float = 240.0

# Top Liquid Glass strip refs
var img_top_teacher: TextureRect = null
var lbl_top_round: Label = null
var lbl_top_hp: Label = null
var bar_top_hp: ProgressBar = null
var lbl_top_susp: Label = null
var bar_top_susp: ProgressBar = null
var lbl_top_power: Label = null
var bar_top_power: ProgressBar = null
var lbl_top_wifi: Label = null
var lbl_top_econ: Label = null
var lbl_top_bell: Label = null
var lbl_top_view: Label = null

# Device pill refs
var lbl_lap_pill: Label = null
var btn_autofire: Button = null
var lbl_ph_pill: Label = null

# Dock buttons
var btn_hide: Button = null
var btn_strip: Button = null
var btn_reset: Button = null
var btn_wifi_boost: Button = null
var btn_attack: Button = null
var btn_cam: Button = null

# Footer capsule
var lbl_footer_status: Label = null
var lbl_footer_cal: Label = null

# Modals
var hud_layer: Control = null
var title_modal: Control = null
var shop_modal: Control = null
var shop_rows_box: VBoxContainer = null
var lbl_shop_cash: Label = null
var lbl_shop_progress: Label = null
var selected_shop_id: String = "power_bank"
var img_shop_hero: TextureRect = null
var lbl_shop_hero_title: Label = null
var lbl_shop_hero_en: Label = null
var lbl_shop_hero_status: Label = null
var lbl_shop_hero_specs: Label = null
var btn_shop_buy: Button = null
var btn_shop_next: Button = null

var result_modal: Control = null
var img_result_portrait: TextureRect = null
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
		classroom_3d.set_look_enabled(controller.state == RoundController.State.PLAYING and capture_dir.is_empty())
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

	if controller.device_sim.active_device == "laptop" and laptop_game != null:
		if laptop_game.handle_key_input(ke):
			get_viewport().set_input_as_handled()
			return
	elif controller.device_sim.active_device == "phone" and phone_game != null:
		if phone_game.handle_key_input(ke):
			get_viewport().set_input_as_handled()
			return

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
		KEY_Q:
			if classroom_3d != null:
				classroom_3d.reset_look()
		KEY_TAB:
			if classroom_3d != null:
				if classroom_3d.tactical_view:
					_focus_device(controller.device_sim.active_device, true)
				else:
					_enter_tactical_view()
		KEY_P:
			controller.open_shop()
			_rebuild_shop_ui()


func _enter_tactical_view() -> void:
	if classroom_3d != null:
		classroom_3d.set_view_mode("tactical")
	if laptop_unit != null:
		laptop_unit.visible = false
	if phone_unit != null:
		phone_unit.visible = false
	if tactical_pill != null:
		tactical_pill.visible = true
	_update_switcher_styles(false, false)


func _focus_device(dev: String, animate: bool = true) -> void:
	var was_tactical: bool = (classroom_3d != null and classroom_3d.tactical_view)
	var changed: bool = (controller.device_sim.active_device != dev) or was_tactical
	controller.set_active_device(dev)
	var lap_focus: bool = (dev == "laptop")
	var ph_focus: bool = (dev == "phone")

	if classroom_3d != null:
		classroom_3d.set_view_mode("desk_laptop" if lap_focus else "drawer_phone")
	if tactical_pill != null:
		tactical_pill.visible = false

	if laptop_game != null:
		laptop_game.set_focused(lap_focus)
		laptop_game.material = null
	if phone_game != null:
		phone_game.set_focused(ph_focus)
		phone_game.material = null

	if laptop_unit != null:
		laptop_unit.visible = lap_focus
	if phone_unit != null:
		phone_unit.visible = ph_focus

	if active_tween != null and active_tween.is_valid():
		active_tween.kill()

	var target_unit: Control = laptop_unit if lap_focus else phone_unit
	var home_y: float = LAPTOP_UNIT_HOME_Y if lap_focus else PHONE_UNIT_HOME_Y
	if target_unit != null:
		if animate and changed and capture_dir.is_empty():
			target_unit.position.y = home_y + 24.0
			target_unit.modulate.a = 0.0
			active_tween = create_tween()
			active_tween.set_parallel(true)
			active_tween.set_trans(Tween.TRANS_CUBIC)
			active_tween.set_ease(Tween.EASE_OUT)
			active_tween.tween_property(target_unit, "position:y", home_y, 0.18)
			active_tween.tween_property(target_unit, "modulate:a", 1.0, 0.18)
		else:
			target_unit.position.y = home_y
			target_unit.modulate.a = 1.0

	_update_switcher_styles(lap_focus, ph_focus)


func _update_switcher_styles(lap_focus: bool, ph_focus: bool) -> void:
	if btn_switch_laptop == null or btn_switch_phone == null:
		return
	var active_sb := HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 10, 1)
	var inactive_sb := HudTheme.make_button_style(Color(0.05, 0.06, 0.08, 0.65), HudTheme.C_HAIRLINE, 10, 1)
	btn_switch_laptop.add_theme_stylebox_override("normal", active_sb if lap_focus else inactive_sb)
	btn_switch_phone.add_theme_stylebox_override("normal", active_sb if ph_focus else inactive_sb)
	btn_switch_laptop.add_theme_color_override("font_color", HudTheme.C_WHITE if lap_focus else HudTheme.C_DIM)
	btn_switch_phone.add_theme_color_override("font_color", HudTheme.C_WHITE if ph_focus else HudTheme.C_DIM)


func _sync_minigames(dt: float) -> void:
	var dev: DeviceSim = controller.device_sim
	var wifi: WifiSim = controller.wifi_sim
	var lap_focus: bool = (dev.active_device == "laptop")
	var ph_focus: bool = (dev.active_device == "phone")

	if laptop_game != null:
		laptop_game.set_focused(lap_focus)
		laptop_game.set_hidden(dev.is_hidden)
		laptop_game.sync_environment(dev.laptop_powered, dev.laptop_perf, wifi.ping_ms, wifi.packet_loss)
		if lap_focus:
			laptop_game.step_game(dt)

	if phone_game != null:
		phone_game.set_focused(ph_focus)
		phone_game.set_hidden(dev.is_hidden)
		phone_game.sync_environment(dev.phone_powered, 1.0, wifi.ping_ms, wifi.packet_loss)
		if ph_focus:
			phone_game.step_game(dt)


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "UILayer"
	add_child(canvas)

	# Single BackBufferCopy so all Liquid Glass panels blur the live 3D classroom
	var bbc := BackBufferCopy.new()
	bbc.name = "GlassBackBuffer"
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	canvas.add_child(bbc)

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

	_build_top_strip(hud_layer)
	_build_laptop_unit(hud_layer)
	_build_phone_unit(hud_layer)
	_build_device_switcher(hud_layer)
	_build_instrument_dock(hud_layer)
	_build_footer_capsule(hud_layer)

	_focus_device("laptop", false)

	_build_title_modal(ui_root)
	_build_shop_modal(ui_root)
	_build_result_modal(ui_root)


func _build_top_strip(parent: Control) -> void:
	var glass := HudTheme.make_glass_panel(Vector2(16, 12), Vector2(1248, 46), 16.0, 5.5, Color(0.035, 0.045, 0.062, 0.78), 0.008)
	parent.add_child(glass)

	var hbox := HBoxContainer.new()
	hbox.position = Vector2(28, 12)
	hbox.size = Vector2(1224, 46)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 12)
	parent.add_child(hbox)

	# Teacher portrait + Round
	img_top_teacher = TextureRect.new()
	img_top_teacher.custom_minimum_size = Vector2(32, 32)
	img_top_teacher.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img_top_teacher.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img_top_teacher.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	img_top_teacher.texture = HudTheme.load_icon_tex("teacher_chen.png")
	hbox.add_child(img_top_teacher)

	lbl_top_round = Label.new()
	lbl_top_round.custom_minimum_size = Vector2(168, 0)
	lbl_top_round.add_theme_font_size_override("font_size", 12)
	lbl_top_round.add_theme_color_override("font_color", HudTheme.C_WHITE)
	hbox.add_child(lbl_top_round)

	hbox.add_child(_make_vdiv(26))

	# Teacher HP micro-bar
	var hp_vb := VBoxContainer.new()
	hp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_vb.add_theme_constant_override("separation", 3)
	lbl_top_hp = _make_mono_label("HP 100/100", 10, HudTheme.C_GRAY)
	bar_top_hp = ProgressBar.new()
	bar_top_hp.custom_minimum_size = Vector2(102, 5)
	bar_top_hp.show_percentage = false
	bar_top_hp.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.C_RED, 2))
	hp_vb.add_child(lbl_top_hp)
	hp_vb.add_child(bar_top_hp)
	hbox.add_child(hp_vb)

	# Suspicion micro-bar
	var susp_vb := VBoxContainer.new()
	susp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	susp_vb.add_theme_constant_override("separation", 3)
	lbl_top_susp = _make_mono_label("SUSP 0%", 10, HudTheme.C_GRAY)
	bar_top_susp = ProgressBar.new()
	bar_top_susp.custom_minimum_size = Vector2(102, 5)
	bar_top_susp.show_percentage = false
	bar_top_susp.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.C_AMBER, 2))
	susp_vb.add_child(lbl_top_susp)
	susp_vb.add_child(bar_top_susp)
	hbox.add_child(susp_vb)

	hbox.add_child(_make_vdiv(26))

	# Grid Load
	hbox.add_child(_make_icon_rect("icon_cable.png", 18))
	var pwr_vb := VBoxContainer.new()
	pwr_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	pwr_vb.add_theme_constant_override("separation", 3)
	lbl_top_power = _make_mono_label("12.9/15.0A", 11, HudTheme.C_WHITE)
	bar_top_power = ProgressBar.new()
	bar_top_power.custom_minimum_size = Vector2(90, 4)
	bar_top_power.show_percentage = false
	pwr_vb.add_child(lbl_top_power)
	pwr_vb.add_child(bar_top_power)
	hbox.add_child(pwr_vb)

	hbox.add_child(_make_vdiv(26))

	# Wi-Fi
	hbox.add_child(_make_icon_rect("icon_wifi.png", 18))
	lbl_top_wifi = _make_mono_label("98ms · 5%", 11, HudTheme.C_GRAY)
	lbl_top_wifi.custom_minimum_size = Vector2(104, 0)
	hbox.add_child(lbl_top_wifi)

	hbox.add_child(_make_vdiv(26))

	# Energy & Cash
	lbl_top_econ = _make_mono_label("⚡50%  ¥60", 11, HudTheme.C_WHITE)
	lbl_top_econ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_top_econ.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hbox.add_child(lbl_top_econ)

	hbox.add_child(_make_vdiv(26))

	# Quartz Bell Countdown
	lbl_top_bell = Label.new()
	lbl_top_bell.add_theme_font_size_override("font_size", 18)
	lbl_top_bell.add_theme_color_override("font_color", HudTheme.C_AMBER)
	hbox.add_child(lbl_top_bell)

	lbl_top_view = _make_mono_label("第一人称", 10, HudTheme.C_GRAY)
	hbox.add_child(lbl_top_view)


func _build_laptop_unit(parent: Control) -> void:
	# Balanced MacBook Pro 14" Space Black (620x402 frame at x=240..860, y=338..740)
	# Leaves 278px of open classroom above lid + 240px left + 208px right before rail!
	laptop_unit = Control.new()
	laptop_unit.name = "LaptopUnit"
	laptop_unit.position = Vector2(240, LAPTOP_UNIT_HOME_Y)
	laptop_unit.size = Vector2(620, 434)
	laptop_unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(laptop_unit)

	# Slim 26px Liquid Glass header pill above bezel
	var pill_glass := HudTheme.make_glass_panel(Vector2(0, 0), Vector2(620, 26), 13.0, 4.5, Color(0.035, 0.045, 0.062, 0.80), 0.006)
	laptop_unit.add_child(pill_glass)

	var pill_hb := HBoxContainer.new()
	pill_hb.position = Vector2(12, 0)
	pill_hb.size = Vector2(596, 26)
	pill_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	laptop_unit.add_child(pill_hb)

	lbl_lap_pill = Label.new()
	lbl_lap_pill.text = "[1] MacBook Pro 14\" · 卫戍协议：盟约  |  电 88% · 48°C"
	lbl_lap_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_lap_pill.add_theme_font_size_override("font_size", 11)
	lbl_lap_pill.add_theme_color_override("font_color", HudTheme.C_WHITE)
	pill_hb.add_child(lbl_lap_pill)

	btn_autofire = Button.new()
	btn_autofire.text = "开始作战"
	btn_autofire.custom_minimum_size = Vector2(82, 20)
	btn_autofire.add_theme_font_size_override("font_size", 10)
	btn_autofire.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.28, 0.19, 0.08, 0.92), HudTheme.C_AMBER, 6, 1))
	btn_autofire.pressed.connect(func():
		if laptop_game != null:
			laptop_game.start_wave_combat()
	)
	pill_hb.add_child(btn_autofire)

	# Physical MacBook Pro 14" host (x=0, y=32, 620x402)
	var host := Control.new()
	host.position = Vector2(0, 32)
	host.size = Vector2(620, 402)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	laptop_unit.add_child(host)

	# Embedded playable 《卫戍协议：盟约》 at EXACT inner cutout (14, 14, 592x332)
	laptop_game = LaptopStrongholdProtocol.new()
	laptop_game.position = Vector2(14, 14)
	laptop_game.size = Vector2(592, 332)
	laptop_game.set_font(cjk_font)
	laptop_game.setup("laptop")
	laptop_game.score_earned.connect(func(pts: int, csh: int, eng: float):
		controller.add_minigame_score(pts, csh, eng)
	)
	laptop_game.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_focus_device("laptop")
	)
	host.add_child(laptop_game)

	# 1:1 MacBook Pro Space Black bezel overlay on top
	laptop_frame_rect = TextureRect.new()
	laptop_frame_rect.position = Vector2.ZERO
	laptop_frame_rect.size = Vector2(620, 402)
	laptop_frame_rect.texture = HudTheme.load_icon_tex("device_laptop_frame.png")
	laptop_frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	laptop_frame_rect.stretch_mode = TextureRect.STRETCH_SCALE
	laptop_frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(laptop_frame_rect)


func _build_phone_unit(parent: Control) -> void:
	# Balanced iPhone 16 Pro Black Titanium in drawer view (236x464 frame at x=432..668, y=272..736)
	# Leaves 212px above for desk lip/drawer books + generous thighs, oak floor & cables around sides!
	phone_unit = Control.new()
	phone_unit.name = "PhoneUnit"
	phone_unit.position = Vector2(432, PHONE_UNIT_HOME_Y)
	phone_unit.size = Vector2(236, 496)
	phone_unit.visible = false
	phone_unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(phone_unit)

	# Slim 26px Liquid Glass header pill above bezel
	var pill_glass := HudTheme.make_glass_panel(Vector2(0, 0), Vector2(236, 26), 13.0, 4.5, Color(0.035, 0.045, 0.062, 0.80), 0.006)
	phone_unit.add_child(pill_glass)

	lbl_ph_pill = Label.new()
	lbl_ph_pill.position = Vector2(8, 0)
	lbl_ph_pill.size = Vector2(220, 26)
	lbl_ph_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_ph_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_ph_pill.text = "[2] 抽屉手机 · iPhone 16 Pro · 离线"
	lbl_ph_pill.add_theme_font_size_override("font_size", 10)
	lbl_ph_pill.add_theme_color_override("font_color", HudTheme.C_WHITE)
	phone_unit.add_child(lbl_ph_pill)

	# Physical iPhone 16 Pro host (x=0, y=32, 236x464)
	var host := Control.new()
	host.position = Vector2(0, 32)
	host.size = Vector2(236, 464)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone_unit.add_child(host)

	# Embedded playable SIGNAL SNAKE at EXACT inner cutout (12, 12, 212x440)
	phone_game = PhoneNeonSnake.new()
	phone_game.position = Vector2(12, 12)
	phone_game.size = Vector2(212, 440)
	phone_game.set_font(cjk_font)
	phone_game.setup("phone")
	phone_game.score_earned.connect(func(pts: int, csh: int, eng: float):
		controller.add_minigame_score(pts, csh, eng)
	)
	phone_game.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_focus_device("phone")
	)
	host.add_child(phone_game)

	# Compact tactile glass D-pad cleanly seated inside screen (y=364..432, above Home Indicator)
	phone_dpad_row = Control.new()
	phone_dpad_row.position = Vector2(12, 368)
	phone_dpad_row.size = Vector2(212, 68)
	phone_dpad_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(phone_dpad_row)

	var dpad_hb := HBoxContainer.new()
	dpad_hb.position = Vector2(10, 12)
	dpad_hb.size = Vector2(192, 44)
	dpad_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dpad_hb.add_theme_constant_override("separation", 6)
	dpad_hb.add_child(_make_mini_dpad_btn("◀", Vector2i.LEFT, 42))
	dpad_hb.add_child(_make_mini_dpad_btn("▲", Vector2i.UP, 42))
	dpad_hb.add_child(_make_mini_dpad_btn("▼", Vector2i.DOWN, 42))
	dpad_hb.add_child(_make_mini_dpad_btn("▶", Vector2i.RIGHT, 42))
	phone_dpad_row.add_child(dpad_hb)

	# 1:1 iPhone 16 Pro Black Titanium bezel + Dynamic Island overlay on top
	phone_frame_rect = TextureRect.new()
	phone_frame_rect.position = Vector2.ZERO
	phone_frame_rect.size = Vector2(236, 464)
	phone_frame_rect.texture = HudTheme.load_icon_tex("device_phone_frame.png")
	phone_frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	phone_frame_rect.stretch_mode = TextureRect.STRETCH_SCALE
	phone_frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(phone_frame_rect)


func _build_device_switcher(parent: Control) -> void:
	# Right-Side Vertical Liquid Glass Device Switcher (x=1068..1266, y=186..278)
	var glass := HudTheme.make_glass_panel(Vector2(1068, 186), Vector2(198, 92), 14.0, 5.5, Color(0.035, 0.045, 0.062, 0.80), 0.007)
	parent.add_child(glass)

	var vb := VBoxContainer.new()
	vb.position = Vector2(1078, 195)
	vb.size = Vector2(178, 74)
	vb.add_theme_constant_override("separation", 6)
	parent.add_child(vb)

	btn_switch_laptop = Button.new()
	btn_switch_laptop.text = "[1] 桌面电脑 · 88%"
	btn_switch_laptop.custom_minimum_size = Vector2(178, 34)
	btn_switch_laptop.add_theme_font_size_override("font_size", 12)
	btn_switch_laptop.pressed.connect(func(): _focus_device("laptop", true))
	vb.add_child(btn_switch_laptop)

	btn_switch_phone = Button.new()
	btn_switch_phone.text = "[2] 抽屉手机 · 92%"
	btn_switch_phone.custom_minimum_size = Vector2(178, 34)
	btn_switch_phone.add_theme_font_size_override("font_size", 12)
	btn_switch_phone.pressed.connect(func(): _focus_device("phone", true))
	vb.add_child(btn_switch_phone)

	# Tactical mode floating hint pill (only visible in tactical view)
	tactical_pill = Control.new()
	tactical_pill.visible = false
	tactical_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tactical_pill)
	var tp_glass := HudTheme.make_glass_panel(Vector2(450, 702), Vector2(380, 34), 17.0, 5.0, Color(0.035, 0.045, 0.062, 0.82), 0.006)
	tactical_pill.add_child(tp_glass)
	var tp_lbl := Label.new()
	tp_lbl.position = Vector2(460, 702)
	tp_lbl.size = Vector2(360, 34)
	tp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tp_lbl.text = "战术俯视  ·  按 [TAB] 或 [1]/[2] 回到课桌"
	tp_lbl.add_theme_font_size_override("font_size", 12)
	tp_lbl.add_theme_color_override("font_color", HudTheme.C_WHITE)
	tactical_pill.add_child(tp_lbl)


func _build_instrument_dock(parent: Control) -> void:
	# Right-Side Vertical 1x6 Liquid Glass Action Rail (x=1068..1266, y=290..740)
	var glass := HudTheme.make_glass_panel(Vector2(1068, 290), Vector2(198, 450), 16.0, 5.5, Color(0.035, 0.045, 0.062, 0.80), 0.008)
	parent.add_child(glass)

	var vb := VBoxContainer.new()
	vb.position = Vector2(1078, 304)
	vb.size = Vector2(178, 422)
	vb.add_theme_constant_override("separation", 8)
	parent.add_child(vb)

	btn_hide = _make_dock_btn("icon_hide.png", "[H] 老板键伪装", func(): controller.toggle_hide())
	btn_strip = _make_dock_btn("icon_cable.png", "[C] 插拔排插", func(): controller.toggle_strip())
	btn_reset = _make_dock_btn("icon_breaker.png", "[R] 复位断路器", func(): controller.reset_breaker())
	btn_wifi_boost = _make_dock_btn("icon_wifi.png", "[3] Wi-Fi稳频", func(): controller.activate_wifi_boost())
	btn_attack = _make_dock_btn("icon_pulse.png", "[4] 过载冲击", func(): controller.activate_teacher_attack())
	btn_cam = _make_dock_btn("icon_camera.png", "[TAB] 战术俯视", func():
		if classroom_3d != null:
			if classroom_3d.tactical_view:
				_focus_device(controller.device_sim.active_device, true)
			else:
				_enter_tactical_view()
	)
	for btn: Button in [btn_hide, btn_strip, btn_reset, btn_wifi_boost, btn_attack, btn_cam]:
		btn.custom_minimum_size = Vector2(178, 63)
		vb.add_child(btn)


func _build_footer_capsule(parent: Control) -> void:
	var glass := HudTheme.make_glass_panel(Vector2(16, 750), Vector2(1248, 36), 14.0, 4.5, Color(0.03, 0.04, 0.055, 0.86), 0.005)
	parent.add_child(glass)

	var hb := HBoxContainer.new()
	hb.position = Vector2(30, 750)
	hb.size = Vector2(1220, 36)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(hb)

	var legend := _make_mono_label("WASD 移动视角 · 鼠标操作卫戍协议 · 方向键控手机蛇 · [1/2] 切换设备 · [Q] 回正 · [TAB] 俯视", 10, HudTheme.C_GRAY)
	hb.add_child(legend)

	lbl_footer_status = Label.new()
	lbl_footer_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_footer_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_footer_status.add_theme_font_size_override("font_size", 11)
	lbl_footer_status.add_theme_color_override("font_color", HudTheme.C_GRAY)
	hb.add_child(lbl_footer_status)

	lbl_footer_cal = _make_mono_label("CAL: READY", 10, HudTheme.C_CAL_GREEN)
	hb.add_child(lbl_footer_cal)


func _build_title_modal(parent: Control) -> void:
	title_modal = Control.new()
	title_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(title_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.045, 0.45)
	title_modal.add_child(dim)

	var glass := HudTheme.make_glass_panel(Vector2(200, 128), Vector2(880, 520), 22.0, 7.0, Color(0.047, 0.059, 0.078, 0.74), 0.010)
	title_modal.add_child(glass)

	var vb := VBoxContainer.new()
	vb.position = Vector2(236, 152)
	vb.size = Vector2(808, 472)
	vb.add_theme_constant_override("separation", 16)
	title_modal.add_child(vb)

	# Title Header
	var title := Label.new()
	title.text = "CABLEFIELD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HudTheme.C_WHITE)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "教室电网潜行  ·  德系精密仪器界面  ·  双设备实玩 (PC: STAR BREAKER  /  PHONE: SIGNAL SNAKE)"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", HudTheme.C_SLATE_EDGE)
	vb.add_child(sub)

	# 4 Teacher Boss Portraits row
	var t_row := HBoxContainer.new()
	t_row.alignment = BoxContainer.ALIGNMENT_CENTER
	t_row.add_theme_constant_override("separation", 28)
	var rounds: Array[Dictionary] = RoundDefs.get_rounds()
	for i in range(4):
		var card := VBoxContainer.new()
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_theme_constant_override("separation", 6)
		var pt := _make_icon_rect(TEACHER_PORTRAITS[i], 96)
		pt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.add_child(pt)
		var nm := Label.new()
		nm.text = String(rounds[i].get("short_title", ""))
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 12)
		nm.add_theme_color_override("font_color", HudTheme.C_WHITE)
		card.add_child(nm)
		var tag := Label.new()
		tag.text = "第 %d 节 · %ds" % [i + 1, int(rounds[i].get("duration", 60))]
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 10)
		tag.add_theme_color_override("font_color", HudTheme.C_DIM)
		card.add_child(tag)
		t_row.add_child(card)
	vb.add_child(t_row)

	# Divider
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = HudTheme.C_HAIRLINE
	vb.add_child(div)

	# 6 Equipment thumbnails strip
	var eq_row := HBoxContainer.new()
	eq_row.alignment = BoxContainer.ALIGNMENT_CENTER
	eq_row.add_theme_constant_override("separation", 22)
	for item: Dictionary in EquipmentDefs.get_items():
		var item_id: String = String(item["id"])
		var e_vb := VBoxContainer.new()
		e_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		e_vb.add_theme_constant_override("separation", 4)
		var ico := _make_icon_rect(String(EQUIP_ICONS.get(item_id, "equip_power_bank.png")), 56)
		ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		e_vb.add_child(ico)
		var el := Label.new()
		el.text = String(item["name"])
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		el.add_theme_font_size_override("font_size", 10)
		el.add_theme_color_override("font_color", HudTheme.C_GRAY)
		e_vb.add_child(el)
		eq_row.add_child(e_vb)
	vb.add_child(eq_row)

	# Single Cold Slate Liquid Glass CTA
	var start_btn := Button.new()
	start_btn.text = "开始第 1 节"
	start_btn.custom_minimum_size = Vector2(240, 44)
	start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_btn.add_theme_font_size_override("font_size", 15)
	start_btn.add_theme_stylebox_override("normal", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 12, 1))
	start_btn.add_theme_stylebox_override("hover", HudTheme.make_button_style(Color(0.36, 0.45, 0.52), HudTheme.C_WHITE, 12, 1))
	start_btn.pressed.connect(_on_start_campaign)
	vb.add_child(start_btn)


func _build_shop_modal(parent: Control) -> void:
	shop_modal = Control.new()
	shop_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_modal.visible = false
	parent.add_child(shop_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.48)
	shop_modal.add_child(dim)

	# Centered frosted Liquid Glass sheet (1020x600)
	var sheet_pos := Vector2(130, 100)
	var sheet_sz := Vector2(1020, 600)
	var glass := HudTheme.make_glass_panel(sheet_pos, sheet_sz, 22.0, 7.0, Color(0.047, 0.059, 0.078, 0.78), 0.010)
	shop_modal.add_child(glass)

	var main_vb := VBoxContainer.new()
	main_vb.position = sheet_pos + Vector2(24, 18)
	main_vb.size = sheet_sz - Vector2(48, 36)
	main_vb.add_theme_constant_override("separation", 12)
	shop_modal.add_child(main_vb)

	# Header (56px)
	var hdr := HBoxContainer.new()
	hdr.custom_minimum_size = Vector2(0, 40)
	var h_title := Label.new()
	h_title.text = "课间整备  ·  EQUIPMENT LAB"
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_title.add_theme_font_size_override("font_size", 20)
	h_title.add_theme_color_override("font_color", HudTheme.C_WHITE)
	hdr.add_child(h_title)

	lbl_shop_cash = _make_mono_label("资金 ¥0", 16, HudTheme.C_AMBER)
	hdr.add_child(lbl_shop_cash)
	hdr.add_child(_make_vdiv(20))
	lbl_shop_progress = _make_mono_label("已完成 第1节", 13, HudTheme.C_DIM)
	hdr.add_child(lbl_shop_progress)
	main_vb.add_child(hdr)

	var hline := ColorRect.new()
	hline.custom_minimum_size = Vector2(0, 1)
	hline.color = HudTheme.C_HAIRLINE
	main_vb.add_child(hline)

	# Dual-column Museum body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	main_vb.add_child(body)

	# Left Column: 6 clean rows (430px wide)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shop_rows_box = VBoxContainer.new()
	shop_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_rows_box.add_theme_constant_override("separation", 4)
	scroll.add_child(shop_rows_box)
	body.add_child(scroll)

	# Right Column: Static Museum Preview Card (#0C0F14)
	var preview := PanelContainer.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.add_theme_stylebox_override("panel", HudTheme.make_panel_style(HudTheme.C_CARD_BG, HudTheme.C_HAIRLINE, 16, 1))
	body.add_child(preview)

	var p_vb := VBoxContainer.new()
	p_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	p_vb.add_theme_constant_override("separation", 10)
	preview.add_child(p_vb)

	# Circular museum backdrop + 192x192 hero hardware illustration
	var hero_stage := Control.new()
	hero_stage.custom_minimum_size = Vector2(216, 204)
	hero_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var backdrop := Panel.new()
	backdrop.position = Vector2(12, 6)
	backdrop.size = Vector2(192, 192)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.08, 0.10, 0.13, 0.95)
	bs.border_color = HudTheme.C_HAIRLINE
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(96)
	backdrop.add_theme_stylebox_override("panel", bs)
	hero_stage.add_child(backdrop)

	img_shop_hero = TextureRect.new()
	img_shop_hero.position = Vector2(12, 6)
	img_shop_hero.size = Vector2(192, 192)
	img_shop_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img_shop_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_stage.add_child(img_shop_hero)
	p_vb.add_child(hero_stage)

	lbl_shop_hero_title = Label.new()
	lbl_shop_hero_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_shop_hero_title.add_theme_font_size_override("font_size", 22)
	lbl_shop_hero_title.add_theme_color_override("font_color", HudTheme.C_WHITE)
	p_vb.add_child(lbl_shop_hero_title)

	lbl_shop_hero_en = _make_mono_label("", 11, HudTheme.C_DIM)
	lbl_shop_hero_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_vb.add_child(lbl_shop_hero_en)

	lbl_shop_hero_status = _make_mono_label("READY TO INSTALL", 11, HudTheme.C_CAL_GREEN)
	lbl_shop_hero_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_vb.add_child(lbl_shop_hero_status)

	lbl_shop_hero_specs = Label.new()
	lbl_shop_hero_specs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_shop_hero_specs.add_theme_font_size_override("font_size", 13)
	lbl_shop_hero_specs.add_theme_color_override("font_color", HudTheme.C_GRAY)
	p_vb.add_child(lbl_shop_hero_specs)

	btn_shop_buy = Button.new()
	btn_shop_buy.custom_minimum_size = Vector2(240, 42)
	btn_shop_buy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_shop_buy.add_theme_font_size_override("font_size", 14)
	btn_shop_buy.add_theme_stylebox_override("normal", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 10, 1))
	btn_shop_buy.add_theme_stylebox_override("hover", HudTheme.make_button_style(Color(0.36, 0.45, 0.52), HudTheme.C_WHITE, 10, 1))
	btn_shop_buy.pressed.connect(func():
		if controller.buy_upgrade(selected_shop_id):
			_rebuild_shop_ui()
	)
	p_vb.add_child(btn_shop_buy)

	# Footer (48px)
	var fline := ColorRect.new()
	fline.custom_minimum_size = Vector2(0, 1)
	fline.color = HudTheme.C_HAIRLINE
	main_vb.add_child(fline)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	var fnote := _make_mono_label("下课自动补电 + 重置断路器  ·  EQUIPMENT CALIBRATED", 11, HudTheme.C_DIM)
	fnote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(fnote)

	btn_shop_next = Button.new()
	btn_shop_next.text = "进入下一节 →"
	btn_shop_next.custom_minimum_size = Vector2(200, 40)
	btn_shop_next.add_theme_font_size_override("font_size", 14)
	btn_shop_next.add_theme_stylebox_override("normal", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 10, 1))
	btn_shop_next.pressed.connect(func(): controller.next_round())
	footer.add_child(btn_shop_next)
	main_vb.add_child(footer)


func _rebuild_shop_ui() -> void:
	if shop_rows_box == null:
		return
	for ch: Node in shop_rows_box.get_children():
		ch.queue_free()

	lbl_shop_cash.text = "资金 ¥%d" % controller.cash
	lbl_shop_progress.text = "当前进度 第 %d / 4 节" % (controller.current_round_index + 1)
	var next_num: int = mini(4, controller.current_round_index + 2)
	btn_shop_next.text = "进入第 %d 节 →" % next_num

	for item: Dictionary in EquipmentDefs.get_items():
		var item_id: String = String(item["id"])
		var cur_lv: int = int(controller.upgrades.get(item_id, 0))
		var max_lv: int = int(item["max_level"])
		var cost: int = int(item["cost"])
		var is_sel: bool = (item_id == selected_shop_id)

		var row_panel := PanelContainer.new()
		row_panel.custom_minimum_size = Vector2(0, 64)
		var bg_c: Color = Color(0.11, 0.14, 0.18, 0.94) if is_sel else Color(0.04, 0.05, 0.07, 0.52)
		var bd_c: Color = HudTheme.C_SLATE_EDGE if is_sel else HudTheme.C_HAIRLINE
		var sb := HudTheme.make_panel_style(bg_c, bd_c, 8, 1)
		sb.content_margin_left = 0
		row_panel.add_theme_stylebox_override("panel", sb)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row_panel.add_child(hb)

		# 3px pure white active bar on selected row
		var active_bar := ColorRect.new()
		active_bar.custom_minimum_size = Vector2(3, 46)
		active_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		active_bar.color = HudTheme.C_WHITE if is_sel else Color(0, 0, 0, 0)
		hb.add_child(active_bar)

		var ico := _make_icon_rect(String(EQUIP_ICONS.get(item_id, "equip_power_bank.png")), 40)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not is_sel:
			ico.material = HudTheme.make_desat_material(0.55, 0.80)
		hb.add_child(ico)

		var txt_vb := VBoxContainer.new()
		txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		var nm := Label.new()
		nm.text = String(item["name"])
		nm.add_theme_font_size_override("font_size", 14)
		nm.add_theme_color_override("font_color", HudTheme.C_WHITE if is_sel else HudTheme.C_GRAY)
		txt_vb.add_child(nm)
		var ds := Label.new()
		ds.text = String(item["short_desc"])
		ds.add_theme_font_size_override("font_size", 11)
		ds.add_theme_color_override("font_color", HudTheme.C_DIM)
		txt_vb.add_child(ds)
		hb.add_child(txt_vb)

		var right_vb := VBoxContainer.new()
		right_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		right_vb.custom_minimum_size = Vector2(76, 0)
		var lv := _make_mono_label("Lv.%d/%d" % [cur_lv, max_lv], 11, HudTheme.C_CAL_GREEN if cur_lv > 0 else HudTheme.C_DIM)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right_vb.add_child(lv)
		var pr := _make_mono_label("已满级" if cur_lv >= max_lv else "¥%d" % cost, 12, HudTheme.C_AMBER if cur_lv < max_lv else HudTheme.C_DIM)
		pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right_vb.add_child(pr)
		hb.add_child(right_vb)

		row_panel.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				selected_shop_id = item_id
				_rebuild_shop_ui()
		)
		shop_rows_box.add_child(row_panel)

	# Update right Museum Preview card
	var sel_item: Dictionary = EquipmentDefs.get_item(selected_shop_id)
	if sel_item.is_empty():
		return
	var s_lv: int = int(controller.upgrades.get(selected_shop_id, 0))
	var s_max: int = int(sel_item["max_level"])
	var s_cost: int = int(sel_item["cost"])

	img_shop_hero.texture = HudTheme.load_icon_tex(String(EQUIP_ICONS.get(selected_shop_id, "equip_power_bank.png")))
	lbl_shop_hero_title.text = String(sel_item["name"])
	lbl_shop_hero_en.text = String(EQUIP_EN_NAMES.get(selected_shop_id, "HARDWARE MODULE"))
	if s_lv >= s_max:
		lbl_shop_hero_status.text = "CALIBRATION: MAXED  (Lv.%d/%d)" % [s_lv, s_max]
		lbl_shop_hero_status.add_theme_color_override("font_color", HudTheme.C_CAL_GREEN)
		btn_shop_buy.text = "已达最高等级"
		btn_shop_buy.disabled = true
	elif s_lv > 0:
		lbl_shop_hero_status.text = "CALIBRATION: ON  (Lv.%d/%d)" % [s_lv, s_max]
		lbl_shop_hero_status.add_theme_color_override("font_color", HudTheme.C_CAL_GREEN)
		btn_shop_buy.text = "购买升级 · ¥%d" % s_cost
		btn_shop_buy.disabled = controller.cash < s_cost
	else:
		lbl_shop_hero_status.text = "READY TO INSTALL  (Lv.0/%d)" % s_max
		lbl_shop_hero_status.add_theme_color_override("font_color", HudTheme.C_DIM)
		btn_shop_buy.text = "购买升级 · ¥%d" % s_cost
		btn_shop_buy.disabled = controller.cash < s_cost

	lbl_shop_hero_specs.text = "核心参数: %s\n当前资金: ¥%d  ·  单次价格: ¥%d" % [String(sel_item["short_desc"]), controller.cash, s_cost]


func _build_result_modal(parent: Control) -> void:
	result_modal = Control.new()
	result_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_modal.visible = false
	parent.add_child(result_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.52)
	result_modal.add_child(dim)

	var glass := HudTheme.make_glass_panel(Vector2(370, 190), Vector2(540, 390), 22.0, 7.0, Color(0.047, 0.059, 0.078, 0.78), 0.010)
	result_modal.add_child(glass)

	var vb := VBoxContainer.new()
	vb.position = Vector2(400, 218)
	vb.size = Vector2(480, 334)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	result_modal.add_child(vb)

	img_result_portrait = _make_icon_rect("teacher_chen.png", 96)
	img_result_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(img_result_portrait)

	lbl_result_title = Label.new()
	lbl_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_result_title.add_theme_font_size_override("font_size", 24)
	vb.add_child(lbl_result_title)

	lbl_result_body = Label.new()
	lbl_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_result_body.add_theme_font_size_override("font_size", 13)
	lbl_result_body.add_theme_color_override("font_color", HudTheme.C_GRAY)
	vb.add_child(lbl_result_body)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	vb.add_child(btns)

	btn_result_shop = Button.new()
	btn_result_shop.text = "前往整备商店"
	btn_result_shop.custom_minimum_size = Vector2(168, 40)
	btn_result_shop.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.08, 0.10, 0.13), HudTheme.C_TILE_EDGE, 10, 1))
	btn_result_shop.pressed.connect(func():
		controller.open_shop()
		_rebuild_shop_ui()
	)
	btns.add_child(btn_result_shop)

	btn_result_primary = Button.new()
	btn_result_primary.custom_minimum_size = Vector2(168, 40)
	btn_result_primary.add_theme_stylebox_override("normal", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 10, 1))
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

	var p_file: String = TEACHER_PORTRAITS[clampi(controller.current_round_index, 0, TEACHER_PORTRAITS.size() - 1)]
	var p_tex: Texture2D = HudTheme.load_icon_tex(p_file)
	if img_top_teacher != null and p_tex != null:
		img_top_teacher.texture = p_tex
	if img_result_portrait != null and p_tex != null:
		img_result_portrait.texture = p_tex

	if st == RoundController.State.ROUND_CLEAR:
		lbl_result_title.text = "下课胜利"
		lbl_result_title.add_theme_color_override("font_color", HudTheme.C_GREEN)
		var mode_cn: String = "击溃老师" if controller.last_win_mode == "ELIMINATION" else "坚持到下课"
		lbl_result_body.text = "完成方式: %s\n当前总分: %d   资金: ¥%d" % [mode_cn, controller.score, controller.cash]
		btn_result_shop.visible = true
		btn_result_primary.text = "进入下一节"
	elif st == RoundController.State.GAME_OVER:
		lbl_result_title.text = "被抓包"
		lbl_result_title.add_theme_color_override("font_color", HudTheme.C_RED)
		lbl_result_body.text = "%s\n当前总分: %d" % [controller.last_fail_reason, controller.score]
		btn_result_shop.visible = false
		btn_result_primary.text = "重玩本节"
	elif st == RoundController.State.CAMPAIGN_VICTORY:
		lbl_result_title.text = "全 4 节通关"
		lbl_result_title.add_theme_color_override("font_color", HudTheme.C_WHITE)
		lbl_result_body.text = "成功躲过全部老师的巡查并完成双设备挑战！\n最终总分: %d   剩余资金: ¥%d" % [controller.score, controller.cash]
		btn_result_shop.visible = false
		btn_result_primary.text = "重新挑战"

	# Top Liquid Glass strip
	lbl_top_round.text = "第%d节 %s" % [controller.current_round_index + 1, String(controller.current_round_cfg.get("short_title", ""))]
	var t: TeacherAISim = controller.teacher_sim
	lbl_top_hp.text = "HP %d/%d%s" % [int(round(t.hp)), int(round(t.max_hp)), " 晕眩" if t.stun_timer > 0.0 else ""]
	bar_top_hp.max_value = maxf(1.0, t.max_hp)
	bar_top_hp.value = t.hp

	lbl_top_susp.text = "怀疑 %d%%%s" % [int(round(t.suspicion)), " 伪装" if controller.device_sim.is_hidden else ""]
	bar_top_susp.max_value = 100.0
	bar_top_susp.value = t.suspicion

	var p: PowerGridSim = controller.power_sim
	var p_col: Color = HudTheme.C_GREEN
	if p.tripped:
		p_col = HudTheme.C_RED
	elif not p.strip_connected:
		p_col = HudTheme.C_DIM
	elif p.warning:
		p_col = HudTheme.C_AMBER
	lbl_top_power.text = "%.1f/%.1fA" % [p.current_amps, p.breaker_cap_amps]
	lbl_top_power.add_theme_color_override("font_color", p_col)
	bar_top_power.max_value = maxf(1.0, p.breaker_cap_amps)
	bar_top_power.value = p.current_amps
	bar_top_power.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(p_col, 2))

	var w: WifiSim = controller.wifi_sim
	var w_col: Color = HudTheme.C_GREEN if w.boost_remaining > 0.0 else (HudTheme.C_RED if w.disconnected else (HudTheme.C_AMBER if w.ping_ms >= 150.0 else HudTheme.C_GRAY))
	lbl_top_wifi.text = "%dms · %d%%" % [int(round(w.ping_ms)), int(round(w.packet_loss * 100.0))]
	lbl_top_wifi.add_theme_color_override("font_color", w_col)

	lbl_top_econ.text = "⚡%d%%  ¥%d" % [int(round(controller.skill_energy)), controller.cash]
	var secs: int = maxi(0, int(ceil(controller.bell_remaining)))
	lbl_top_bell.text = "%02d:%02d" % [secs / 60, secs % 60]
	lbl_top_view.text = "俯视网格" if (classroom_3d != null and classroom_3d.tactical_view) else "第一人称"

	# Device pills & segmented switcher
	var d: DeviceSim = controller.device_sim
	lbl_lap_pill.text = "[1] MacBook Pro 14\" · 卫戍协议：盟约  |  电 %d%% · %d°C" % [int(round(d.laptop_battery)), int(round(d.laptop_thermal))]
	if laptop_game != null:
		btn_autofire.text = ("2× 加速" if not laptop_game.combat_speed_2x else "1× 正常") if laptop_game.phase == "COMBAT" else "开始作战"
	lbl_ph_pill.text = "[2] 抽屉手机 · iPhone 16 Pro · %d%%" % int(round(d.phone_battery))
	if btn_switch_laptop != null:
		btn_switch_laptop.text = "[1] 桌面电脑 · %d%%" % int(round(d.laptop_battery))
	if btn_switch_phone != null:
		btn_switch_phone.text = "[2] 抽屉手机 · %d%%" % int(round(d.phone_battery))

	# Dock buttons
	btn_hide.text = "[H] 取消伪装" if d.is_hidden else "[H] 老板键伪装"
	btn_strip.text = "[C] 拔掉排插" if p.strip_connected else "[C] 插上排插"
	btn_reset.text = "[R] 冷却 %.1fs" % p.reset_cooldown if (p.tripped and p.reset_cooldown > 0.0) else "[R] 复位断路器"
	btn_reset.disabled = not is_play or not p.tripped or p.reset_cooldown > 0.0
	btn_wifi_boost.text = "[3] 稳频 %.0fs" % w.boost_remaining if w.boost_remaining > 0.0 else ("[3] 冷却 %.0fs" % w.boost_cooldown if w.boost_cooldown > 0.0 else "[3] Wi-Fi稳频")
	btn_wifi_boost.disabled = not is_play or w.boost_cooldown > 0.0
	btn_attack.text = "[4] 过载冲击"
	btn_attack.disabled = not is_play or controller.skill_energy < RoundController.TEACHER_ATTACK_ENERGY_COST
	btn_cam.text = "[TAB] 回到课桌" if (classroom_3d != null and classroom_3d.tactical_view) else "[TAB] 战术俯视"

	# Footer
	lbl_footer_status.text = controller.last_event_text
	if p.tripped:
		lbl_footer_cal.text = "CAL: TRIPPED"
		lbl_footer_cal.add_theme_color_override("font_color", HudTheme.C_RED)
	elif p.warning:
		lbl_footer_cal.text = "CAL: OVERLOAD"
		lbl_footer_cal.add_theme_color_override("font_color", HudTheme.C_AMBER)
	else:
		lbl_footer_cal.text = "CAL: READY"
		lbl_footer_cal.add_theme_color_override("font_color", HudTheme.C_CAL_GREEN)


func _make_mono_label(txt: String, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	return l


func _make_vdiv(h: int) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(1, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.color = HudTheme.C_HAIRLINE
	return r


func _make_icon_rect(filename: String, sz: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = HudTheme.load_icon_tex(filename)
	return tr


func _make_mini_dpad_btn(symbol: String, vec: Vector2i, sz: int = 44) -> Button:
	var b := Button.new()
	b.text = symbol
	b.custom_minimum_size = Vector2(sz, sz)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.08, 0.11, 0.14, 0.90), HudTheme.C_TILE_EDGE, 10, 1))
	b.pressed.connect(func():
		_focus_device("phone")
		if phone_game != null:
			phone_game.queue_direction(vec)
	)
	return b


func _make_dock_btn(icon_file: String, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.icon = HudTheme.load_icon_tex(icon_file)
	b.expand_icon = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(166, 38)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_constant_override("h_separation", 8)
	b.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.07, 0.09, 0.12, 0.86), HudTheme.C_HAIRLINE, 10, 1))
	b.add_theme_stylebox_override("hover", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 10, 1))
	b.pressed.connect(cb)
	return b


func _run_screenshot_capture() -> void:
	DirAccess.make_dir_recursive_absolute(capture_dir)

	# 1. Balanced 620x402 MacBook Pro in lower half with Stronghold Protocol Prep Phase + 4-Way Facing Wheel open!
	_on_start_campaign()
	_focus_device("laptop", false)
	if classroom_3d != null:
		classroom_3d.reset_look()
		classroom_3d.snap_camera_immediate()
	if laptop_game != null:
		laptop_game.open_facing_wheel_for_bench(0, Vector2i(2, 2))
	await _wait_frames(8)
	_save_shot("godot_shot_round1_stronghold_prep.png")

	# 2. WASD head peek turned right/up (+18° yaw, +8° pitch) while Stronghold Protocol COMBAT runs live!
	if laptop_game != null:
		laptop_game.confirm_facing("left")
		laptop_game.start_wave_combat()
	if classroom_3d != null:
		classroom_3d.set_look_offsets(18.0, 8.0)
		classroom_3d.snap_camera_immediate()
	for i in range(95):
		controller.step(0.03)
		if classroom_3d != null:
			classroom_3d.sync_from_controller(controller, 0.03)
		_sync_minigames(0.03)
	await _wait_frames(8)
	_save_shot("godot_shot_round1_stronghold_combat.png")

	# 3. Balanced 236x464 iPhone 16 Pro centered in look-down desk drawer (generous books/thighs/oak floor/cables!)
	controller.start_round(2)
	controller.cash = 240
	_focus_device("phone", false)
	if classroom_3d != null:
		classroom_3d.reset_look()
		classroom_3d.snap_camera_immediate()
	if phone_game != null:
		phone_game.queue_direction(Vector2i.UP)
	for i in range(30):
		controller.step(0.04)
		if classroom_3d != null:
			classroom_3d.sync_from_controller(controller, 0.04)
		_sync_minigames(0.04)
		if i == 10 and phone_game != null:
			phone_game.queue_direction(Vector2i.RIGHT)
		if i == 20 and phone_game != null:
			phone_game.queue_direction(Vector2i.DOWN)
	await _wait_frames(8)
	_save_shot("godot_shot_drawer_phone.png")

	# 4. Museum Dual-Column Prep Shop with Anker Prime 20K 3D render selected
	controller.cash = 320
	controller.buy_upgrade("surge_strip")
	selected_shop_id = "power_bank"
	controller.open_shop()
	_rebuild_shop_ui()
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
