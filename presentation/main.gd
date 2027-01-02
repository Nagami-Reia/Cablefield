extends Node

## Cablefield v6 Main Scene Controller — TRUE 3D Spatial MacBook Pro (macOS + real godot_wry Safari localhost:3000)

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

const STRONGHOLD_URL: String = "http://localhost:3000"
const PHASE2_BRIDGE_URL: String = "http://127.0.0.1:4177/sync"

var devices
var rail: Control
var rail_time := 0.0
var was_playing := false
var controller: RoundController = RoundController.new()
var classroom_3d: Classroom3D = null
var ui_root: Control = null
var cjk_font: Font = null
var ui_theme: Theme = null
var ui_canvas: CanvasLayer = null

# Embedded 3D Screen SubViewports
var macos_viewport: SubViewport = null
var macos_desktop: MacOSDesktop = null
var phone_viewport: SubViewport = null
var phone_game: PhoneNeonSnake = null

# Real godot_wry WebView2 overlay for integrated Stronghold-Protocol v0.4.2
var webview: Control = null
var last_web_rect: Rect2 = Rect2()
var last_web_visible: bool = false
var server_check_accum: float = 0.0
var wifi_banner_accum: float = 0.0
var right_dragging: bool = false
var server_autostart_attempted: bool = false
var server_pid_file: String = ""
var phase2_autostart_attempted: bool = false
var phase2_pid_file: String = ""
var phase2_http: HTTPRequest = null
var phase2_sent_ms := 0
var phase2_sync_in_flight: bool = false
var phase2_need_reset: bool = true
var phase2_epoch := -1
var frame_grabber_pid: int = -1
var live_frame_path: String = ""
var live_frame_mtime: int = 0
var live_frame_poll_accum: float = 0.0
var port_probe: StreamPeerTCP = null
var server_online_confirmed: bool = false
var webview_reloaded_after_boot: bool = false
var lan_ip: String = "127.0.0.1"
var active_stronghold_url: String = STRONGHOLD_URL

# Live Stronghold Protocol <-> Cablefield multiplayer telemetry
var sp_route: String = "title"
var sp_room_code: String = ""
var sp_in_match: bool = false
var sp_round_tag: String = ""
var sp_players_count: int = 1

# Classroom LAN Co-op Modal (opened via Safari '⇄ 联机' or [M])
var coop_modal: Control = null
var coop_modal_open: bool = false
var lbl_coop_lan_url: Label = null
var lbl_coop_status: Label = null
var edit_coop_target: LineEdit = null
var lbl_coop_feedback: Label = null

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

# Right vertical rail refs
var btn_mode_desk: Button = null
var btn_mode_focus: Button = null
var btn_mode_drawer: Button = null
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
var panel_view
var home_store
var preferred_laptop := "air"
var shop_modal: Control = null
var shop_rows_box: VBoxContainer = null
var lbl_shop_cash: Label = null
var lbl_shop_hint: Label = null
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

var capture_dir: String = ""


func _ready() -> void:
	var built: Dictionary = HudTheme.build_theme()
	ui_theme = built["theme"]
	cjk_font = built["font"]

	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--laptop="):preferred_laptop=arg.trim_prefix("--laptop=")
		if arg.begins_with("--capture-shots="):
			capture_dir = arg.trim_prefix("--capture-shots=").strip_edges().trim_prefix("\"").trim_suffix("\"")
			break

	classroom_3d = Classroom3D.new()
	classroom_3d.name = "Classroom3D"
	add_child(classroom_3d)

	_build_3d_device_viewports()
	_build_ui()
	panel_view=preload("res://presentation/panel.gd").new()
	ui_root.add_child(panel_view)
	panel_view.setup(self)
	if OS.get_cmdline_user_args().has("--ue"):
		add_child(load("res://presentation/ue_bridge.gd").new())
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--devices="):
				devices = load("res://presentation/round_devices.gd").new()
				add_child(devices)
				devices.setup(self, int(arg.trim_prefix("--devices=")))
	else:
		_setup_phase2_bridge()
		_setup_godot_wry_webview()
	_sync_all_ui(0.016)

	if not capture_dir.is_empty():
		call_deferred("_run_screenshot_capture")


func _build_3d_device_viewports() -> void:
	# 1. HiDPI macOS Sequoia Desktop OS SubViewport (1280x800 -> mapped to 3D MacBook Pro on desk)
	macos_viewport = SubViewport.new()
	macos_viewport.name = "MacOSViewport"
	macos_viewport.size = Vector2i(1280, 832)
	macos_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	macos_viewport.transparent_bg = false
	macos_viewport.handle_input_locally = true
	add_child(macos_viewport)

	macos_desktop = MacOSDesktop.new()
	macos_desktop.name = "MacOSDesktop"
	macos_desktop.set_font(cjk_font)
	macos_desktop.safari_reload_requested.connect(func():
		if webview != null and webview.has_method("reload"):
			webview.call("reload")
	)
	macos_desktop.focus_zoom_requested.connect(func():
		if classroom_3d != null:
			if classroom_3d.view_mode == "laptop_focus":
				_set_camera_mode("desk")
			else:
				_set_camera_mode("laptop_focus")
	)
	macos_desktop.multiplayer_panel_requested.connect(func():
		_toggle_coop_modal()
	)
	macos_viewport.add_child(macos_desktop)
	macos_desktop.scale = Vector2(1.0, 832.0 / 800.0)
	lan_ip = _detect_lan_ip()
	macos_desktop.set_multiplayer_info("localhost:3000", "内置联机服 · LAN %s:3000" % lan_ip, false)
	macos_desktop.push_terminal_log("[LAN] Classroom co-op URL: http://%s:3000" % lan_ip)
	classroom_3d.set_laptop_viewport_tex(macos_viewport.get_texture())

	# 2. iPhone 16 Pro Signal Snake SubViewport (360x740 -> mapped to 3D iPhone inside desk drawer)
	phone_viewport = SubViewport.new()
	phone_viewport.name = "PhoneViewport"
	phone_viewport.size = Vector2i(360, 740)
	phone_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	phone_viewport.transparent_bg = false
	phone_viewport.handle_input_locally = true
	add_child(phone_viewport)

	phone_game = PhoneNeonSnake.new()
	phone_game.name = "DrawerSignalSnake"
	phone_game.position = Vector2.ZERO
	phone_game.size = Vector2(360, 740)
	phone_game.set_font(cjk_font)
	phone_game.setup("phone")
	phone_game.score_earned.connect(func(pts: int, csh: int, eng: float):
		controller.add_minigame_score(pts, csh, eng)
	)
	phone_viewport.add_child(phone_game)
	classroom_3d.set_phone_viewport_tex(phone_viewport.get_texture())


func _setup_godot_wry_webview() -> void:
	# Instantiate real godot_wry WebView2 ONLY in non-headless interactive runtime
	if DisplayServer.get_name() == "headless":
		return
	if not capture_dir.is_empty():
		return
	_ensure_stronghold_server_running()
	if not ClassDB.class_exists("WebView"):
		return
	var inst: Object = ClassDB.instantiate("WebView")
	if inst is Control:
		webview = inst as Control
		webview.name = "StrongholdWebView"
		webview.set("full_window_size", false)
		webview.set("transparent", false)
		webview.set("devtools", false)
		webview.set("focused_when_created", false)
		webview.set("forward_input_events", false)
		webview.set("autoplay", true)
		webview.set("background_color", Color("0A0E14"))
		webview.visible = false
		webview.set("url", STRONGHOLD_URL)
		if webview.has_signal("page_load_finished"):
			webview.connect("page_load_finished", Callable(self, "_on_webview_page_loaded"))
		if webview.has_signal("ipc_message"):
			webview.connect("ipc_message", Callable(self, "_on_webview_ipc_message"))
		ui_canvas.add_child(webview)
		if webview.has_method("set_visible"):
			webview.call("set_visible", false)
		if webview.has_method("update_visibility"):
			webview.call("update_visibility")
		_start_webview_frame_grabber()


func _start_webview_frame_grabber() -> void:
	if DisplayServer.get_name() == "headless" or not capture_dir.is_empty():
		return
	var script_abs: String = ProjectSettings.globalize_path("res://Tools/webview_frame_grabber.py")
	if not FileAccess.file_exists(script_abs):
		return
	live_frame_path = ProjectSettings.globalize_path("user://sp_live_frame.png")
	var py_exe: String = "pythonw.exe"
	frame_grabber_pid = OS.create_process(
		py_exe,
		PackedStringArray([script_abs, str(OS.get_process_id()), live_frame_path])
	)


func _poll_live_safari_frame(dt: float) -> void:
	if live_frame_path.is_empty() or macos_desktop == null:
		return
	live_frame_poll_accum += dt
	if live_frame_poll_accum < 0.65:
		return
	live_frame_poll_accum = 0.0
	if not FileAccess.file_exists(live_frame_path):
		return
	var mt: int = FileAccess.get_modified_time(live_frame_path)
	if mt > 0 and mt != live_frame_mtime:
		var img := Image.load_from_file(live_frame_path)
		if img != null and not img.is_empty():
			live_frame_mtime = mt
			macos_desktop.set_safari_live_texture(ImageTexture.create_from_image(img))


func _on_webview_page_loaded(_url: String = "") -> void:
	_inject_stronghold_defaults()


func _inject_stronghold_defaults() -> void:
	if webview == null or not webview.has_method("eval"):
		return
	var js := """
	(function() {
		try {
			var DEF_NAME = '博士_3B';
			if (!localStorage.getItem('sp.name')) {
				localStorage.setItem('sp.name', DEF_NAME);
			}
			// Mark 0.4.2 changelog as seen so players land straight on the game / multiplayer lobby
			var SEEN_KEY = 'sp.pref.release-seen.0.4.2';
			if (!localStorage.getItem(SEEN_KEY)) {
				localStorage.setItem(SEEN_KEY, '1');
			}
			var applyUX = function() {
				var target = localStorage.getItem('sp.name') || DEF_NAME;
				var inp = document.querySelector('.title-screen input, input[type="text"]');
				if (inp && !inp.value) {
					var desc = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value');
					if (desc && desc.set) {
						desc.set.call(inp, target);
					} else {
						inp.value = target;
					}
					inp.dispatchEvent(new Event('input', { bubbles: true }));
					inp.dispatchEvent(new Event('change', { bubbles: true }));
				}
				// Auto-close the initial release-notes overlay once if it appeared before SEEN_KEY took effect
				if (!window.__cablefieldClosedNotes) {
					var dialogs = document.querySelectorAll('[role="dialog"], .modal, .dialog');
					for (var i = 0; i < dialogs.length; i++) {
						var txt = dialogs[i].textContent || '';
						if (txt.indexOf('更新说明') !== -1 || txt.indexOf('Release Notes') !== -1) {
							var btns = dialogs[i].querySelectorAll('button');
							for (var j = btns.length - 1; j >= 0; j--) {
								var bt = (btns[j].textContent || '').trim();
								if (bt === '关闭' || bt === 'Close') {
									window.__cablefieldClosedNotes = true;
									btns[j].click();
									break;
								}
							}
						}
					}
				}
			};
			applyUX();
			if (!window.__cablefieldNameTimer) {
				var tries = 0;
				window.__cablefieldNameTimer = setInterval(function() {
					applyUX();
					tries += 1;
					if (tries >= 20) {
						clearInterval(window.__cablefieldNameTimer);
						window.__cablefieldNameTimer = null;
					}
				}, 250);
			}
			// Bidirectional telemetry observer: report live route, room code, match & round state to Cablefield
			if (!window.__cablefieldStateTimer) {
				window.__cablefieldLastSig = '';
				window.__cablefieldStateTimer = setInterval(function() {
					try {
						var route = 'lobby';
						if (document.querySelector('.title-screen')) route = 'title';
						else if (document.querySelector('.game-screen, canvas.field-canvas, .match-hud, .battle-hud')) route = 'game';
						else if (document.querySelector('.room-screen, .room-code, .room-seats')) route = 'room';
						var roomCode = '';
						var qs = new URLSearchParams(location.search || '');
						if (qs.get('room')) roomCode = qs.get('room').toUpperCase();
						if (!roomCode) {
							var rcEl = document.querySelector('.room-code, [data-room-code]');
							if (rcEl) {
								var m = (rcEl.textContent || '').match(/[A-Z0-9]{4,8}/);
								if (m) roomCode = m[0];
							}
						}
						var players = 1;
						var seats = document.querySelectorAll('.room-seat.is-occupied, .player-row, .seat-card.is-filled');
						if (seats && seats.length > 0) players = seats.length;
						var roundTag = '';
						var bodyTxt = (document.body && document.body.innerText) ? document.body.innerText.slice(0, 600) : '';
						var rm = bodyTxt.match(/第\\s*(\\d+)\\s*回合|Round\\s*(\\d+)|R(\\d+)\\b/i);
						if (rm) roundTag = 'R' + (rm[1] || rm[2] || rm[3]);
						var payload = { route: route, roomCode: roomCode, inMatch: route === 'game', players: players, roundTag: roundTag };
						var sig = JSON.stringify(payload);
						if (sig !== window.__cablefieldLastSig) {
							window.__cablefieldLastSig = sig;
							if (window.ipc && window.ipc.postMessage) {
								window.ipc.postMessage('state:' + sig);
							}
						}
					} catch (e2) {}
				}, 1500);
			}
			if (!window.__cablefieldKeyHook) {
				window.__cablefieldKeyHook = true;
				window.addEventListener('keydown', function(e) {
					var el = document.activeElement;
					var typing = el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' || el.isContentEditable);
					if (e.key === 'Escape') {
						if (typing && el.blur) el.blur();
						if (window.ipc && window.ipc.postMessage) window.ipc.postMessage('focus_parent');
						return;
					}
					if (e.ctrlKey || e.metaKey || e.altKey || e.repeat) return;
					var k = (e.key || '').toLowerCase();
					if (k === 'h' && window.ipc && window.ipc.postMessage) {
						e.preventDefault();
						e.stopImmediatePropagation();
						window.ipc.postMessage('boss_key');
					} else if (typing) return;
					else if (k === 'm' && window.ipc && window.ipc.postMessage) {
						e.preventDefault();
						window.ipc.postMessage('coop_panel');
					} else if (k === '1' && window.ipc && window.ipc.postMessage) {
						window.ipc.postMessage('cam:desk');
					} else if (k === '2' && window.ipc && window.ipc.postMessage) {
						window.ipc.postMessage('cam:drawer');
					} else if (k === 'f' && window.ipc && window.ipc.postMessage) {
						window.ipc.postMessage('cam:focus');
					}
				}, true);
			}
		} catch (err) {}
	})();
	"""
	webview.call("eval", js)


func _on_webview_ipc_message(msg: String) -> void:
	if msg.begins_with("state:"):
		var raw_json: String = msg.trim_prefix("state:")
		var parsed: Variant = JSON.parse_string(raw_json)
		if parsed is Dictionary:
			_handle_stronghold_state_update(parsed as Dictionary)
		return
	match msg:
		"boss_key":
			if controller.state == RoundController.State.PLAYING:
				_toggle_emergency_hide()
			if webview != null and webview.has_method("focus_parent"):
				webview.call("focus_parent")
		"coop_panel":
			_toggle_coop_modal()
		"focus_parent":
			if webview != null and webview.has_method("focus_parent"):
				webview.call("focus_parent")
		"cam:desk":
			_set_camera_mode("desk")
		"cam:drawer":
			_set_camera_mode("drawer")
		"cam:focus":
			if classroom_3d != null and classroom_3d.view_mode == "laptop_focus":
				_set_camera_mode("desk")
			else:
				_set_camera_mode("laptop_focus")


func _handle_stronghold_state_update(st: Dictionary) -> void:
	var prev_route: String = sp_route
	var prev_round: String = sp_round_tag
	sp_route = String(st.get("route", "lobby"))
	sp_room_code = String(st.get("roomCode", ""))
	sp_in_match = bool(st.get("inMatch", false))
	sp_round_tag = String(st.get("roundTag", ""))
	sp_players_count = maxi(1, int(st.get("players", 1)))

	if controller.state == RoundController.State.PLAYING and not controller.device_sim.is_hidden and is_instance_valid(webview) and last_web_visible:
		var coop_mult: float = 1.5 if (not sp_room_code.is_empty() or sp_players_count > 1) else 1.0
		if sp_in_match and sp_route == "game" and prev_route != "game":
			controller.add_minigame_score(int(round(45.0 * coop_mult)), int(round(10.0 * coop_mult)), 14.0 * coop_mult)
			if macos_desktop != null:
				macos_desktop.push_terminal_log("[Stronghold] 实战开局 · 联机同步已激活")
		elif sp_in_match and sp_route == "game" and not sp_round_tag.is_empty() and sp_round_tag != prev_round:
			controller.add_minigame_score(int(round(35.0 * coop_mult)), int(round(8.0 * coop_mult)), 12.0 * coop_mult)
			if macos_desktop != null:
				macos_desktop.push_terminal_log("[Stronghold] 推进至 %s (+¥%d / +%d%% 充能)" % [sp_round_tag, int(round(8.0 * coop_mult)), int(round(12.0 * coop_mult))])
		elif sp_route == "room" and prev_route != "room":
			if macos_desktop != null:
				macos_desktop.push_terminal_log("[Stronghold] 已进入联机房间 %s (%d 人)" % [("#" + sp_room_code) if not sp_room_code.is_empty() else "", sp_players_count])

	_refresh_coop_status_ui()


func _refresh_coop_status_ui() -> void:
	var in_coop: bool = (not sp_room_code.is_empty()) or sp_players_count > 1 or sp_route == "room" or sp_in_match
	var status_txt: String = "内置联机服 · LAN %s:3000" % lan_ip
	if sp_in_match:
		var rtag: String = (" · " + sp_round_tag) if not sp_round_tag.is_empty() else ""
		var rcode: String = (" #" + sp_room_code) if not sp_room_code.is_empty() else ""
		status_txt = "实战进行中%s%s (%d人)" % [rcode, rtag, sp_players_count]
	elif sp_route == "room" or not sp_room_code.is_empty():
		status_txt = "联机房间 #%s · %d 人就绪" % [sp_room_code if not sp_room_code.is_empty() else "LOCAL", sp_players_count]
	elif sp_route == "lobby":
		status_txt = "联机大厅在线 · LAN %s:3000" % lan_ip

	var short_url: String = active_stronghold_url.replace("http://", "").replace("https://", "")
	if macos_desktop != null:
		macos_desktop.set_multiplayer_info(short_url, status_txt, in_coop)
	if lbl_coop_lan_url != null:
		var share_url: String = "http://%s:3000" % lan_ip
		if not sp_room_code.is_empty():
			share_url += "/?room=" + sp_room_code
		lbl_coop_lan_url.text = share_url
	if lbl_coop_status != null:
		lbl_coop_status.text = "当前状态：%s  ·  服务器：%s" % [status_txt, active_stronghold_url]


func _detect_lan_ip() -> String:
	for addr: String in IP.get_local_addresses():
		if addr.find(":") != -1:
			continue
		if addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
	return "127.0.0.1"


func _ensure_stronghold_server_running() -> void:
	if server_autostart_attempted:
		return
	server_autostart_attempted = true
	server_pid_file = ProjectSettings.globalize_path("user://stronghold_server.pid")
	var script_abs: String = ProjectSettings.globalize_path("res://tools/start_stronghold.ps1")
	if FileAccess.file_exists(script_abs):
		OS.create_process(
			"powershell.exe",
			PackedStringArray([
				"-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden",
				"-File", script_abs, "-PidFile", server_pid_file, "-BindHost", "0.0.0.0", "-Port", "3000"
			])
		)


func _setup_phase2_bridge() -> void:
	if DisplayServer.get_name() == "headless" or not capture_dir.is_empty():
		return
	phase2_http = HTTPRequest.new()
	phase2_http.name = "Phase2BridgeHTTP"
	phase2_http.timeout = 1.5
	phase2_http.request_completed.connect(_on_phase2_http_completed)
	add_child(phase2_http)
	if not phase2_autostart_attempted:
		phase2_autostart_attempted = true
		phase2_pid_file = ProjectSettings.globalize_path("user://phase2_bridge.pid")
		var script_abs: String = ProjectSettings.globalize_path("res://Tools/start_phase2_bridge.ps1")
		if FileAccess.file_exists(script_abs):
			OS.create_process(
				"powershell.exe",
				PackedStringArray([
					"-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden",
					"-File", script_abs, "-PidFile", phase2_pid_file, "-Port", "4177"
				])
			)


func _step_phase2_bridge(_dt: float) -> void:
	if phase2_http == null:
		return
	if controller.state != RoundController.State.PLAYING:
		return
	if phase2_epoch != controller.round_epoch and not phase2_sync_in_flight:
		phase2_need_reset = true
		phase2_epoch = controller.round_epoch
		phase2_sent_ms = 0
	if phase2_sync_in_flight:
		return
	var due_ms := roundi(controller.round_elapsed * 1000.0) - phase2_sent_ms
	if due_ms < 280:
		return
	var req_dt_ms := mini(due_ms, 1200)
	phase2_sent_ms += req_dt_ms
	var payload := {
		"model": controller.laptop_id,
		"dt_ms": req_dt_ms,
		"active_device": controller.device_sim.active_device,
		"hidden": controller.device_sim.is_hidden,
		"strip_connected": controller.power_sim.power_supplied,
		"reset_round": phase2_need_reset,
		"upgrades": controller.upgrades,
		"profile": controller.wifi_sim.link_profile(),
	}
	var err: Error = phase2_http.request(
		PHASE2_BRIDGE_URL,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		JSON.stringify(payload)
	)
	if err == OK:
		phase2_sync_in_flight = true
	else:
		controller.release_telemetry()


func _on_phase2_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	phase2_sync_in_flight = false
	if phase2_epoch != controller.round_epoch:
		return
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and parsed.get("ok", false):
			parsed["epoch"] = phase2_epoch
			controller.apply_phase2_telemetry(parsed)
			phase2_need_reset = false
			return
	controller.release_telemetry()


func _exit_tree() -> void:
	if frame_grabber_pid > 0:
		OS.kill(frame_grabber_pid)
	for pf: String in [server_pid_file, phase2_pid_file]:
		if not pf.is_empty() and FileAccess.file_exists(pf):
			var f := FileAccess.open(pf, FileAccess.READ)
			if f != null:
				var pid_str: String = f.get_as_text().strip_edges()
				f.close()
				if pid_str.is_valid_int():
					var pid: int = int(pid_str)
					if pid > 0:
						OS.kill(pid)
			DirAccess.remove_absolute(pf)


const CLASS_STEP := 1.0 / 60.0
var class_accumulator := 0.0
var clock_epoch := -1

func _advance_class(delta: float) -> void:
	if clock_epoch != controller.round_epoch:
		class_accumulator = 0.0
		clock_epoch = controller.round_epoch
	if controller.state != RoundController.State.PLAYING:
		return
	class_accumulator += maxf(delta, 0.0)
	while class_accumulator + 1e-9 >= CLASS_STEP and controller.state == RoundController.State.PLAYING:
		class_accumulator -= CLASS_STEP
		controller.step(CLASS_STEP)


func _process(delta: float) -> void:
	_advance_class(delta)
	var dt := maxf(delta, 0.0)

	if coop_modal_open and controller.state != RoundController.State.PLAYING:
		_toggle_coop_modal(false)

	if classroom_3d != null:
		classroom_3d.set_look_enabled((not panel_view or not panel_view.visible) and controller.state == RoundController.State.PLAYING and capture_dir.is_empty() and not coop_modal_open and (devices == null or not devices.typing()))
		classroom_3d.sync_from_controller(controller, dt)

	if panel_view:panel_view.sync(dt,controller)
	_sync_3d_devices(dt)
	_step_phase2_bridge(dt)
	_poll_live_safari_frame(dt)
	_sync_webview_projection()
	_sync_all_ui(dt)


func _sync_3d_devices(dt: float) -> void:
	var d: DeviceSim = controller.device_sim
	var w: WifiSim = controller.wifi_sim
	var p: PowerGridSim = controller.power_sim

	var laptop_link := controller.network_for("laptop")
	var phone_link := controller.network_for("phone")
	var laptop_ping := w.ping_ms if not w.live else float(laptop_link.rtt_ms) if laptop_link.get("rtt_ms") != null else -1.0
	var laptop_loss := w.packet_loss if not w.live else float(laptop_link.loss_rate) if laptop_link.get("loss_rate") != null else -1.0
	if macos_desktop != null and (devices == null or not devices.enabled):
		macos_desktop.set_boss_key(d.is_hidden)
		macos_desktop.sync_telemetry(
			d.laptop_powered,
			d.laptop_battery,
			d.laptop_thermal,
			laptop_ping,
			laptop_loss,
			p.current_amps,
			p.breaker_cap_amps,
			controller.upgrades,
			dt
		)
		if not controller.last_event_text.is_empty():
			macos_desktop.push_terminal_log("[Room] " + controller.last_event_text)

	if phone_game != null:
		var in_drawer: bool = (classroom_3d != null and classroom_3d.view_mode == "drawer")
		phone_game.set_focused(in_drawer)
		phone_game.set_hidden(d.is_hidden)
		phone_game.sync_environment(d.phone_powered, 1.0,
			float(phone_link.rtt_ms) if phone_link.get("rtt_ms") != null else (0.0 if w.live else w.ping_ms),
			float(phone_link.loss_rate) if phone_link.get("loss_rate") != null else (0.0 if w.live else w.packet_loss))
		if controller.state == RoundController.State.PLAYING and not d.is_hidden and not coop_modal_open and in_drawer and (devices == null or !devices.enabled):
			phone_game.step_game(dt)

	if (devices == null or !devices.enabled) and controller.state == RoundController.State.PLAYING and d.laptop_powered and not d.is_hidden and macos_desktop != null and macos_desktop.is_safari_front():
		# Sync classroom Wi-Fi congestion spike into Safari as a sleek non-intrusive status chip
		wifi_banner_accum += dt
		if wifi_banner_accum >= 1.2 and webview != null and last_web_visible and webview.has_method("eval"):
			wifi_banner_accum = 0.0
			var show_lag: String = "true" if laptop_ping >= 210.0 else "false"
			var lag_ms: int = int(round(laptop_ping))
			var banner_js := "(function(){try{var id='__cf_wifi_chip';var el=document.getElementById(id);if(!%s){if(el)el.style.display='none';return;}if(!el){el=document.createElement('div');el.id=id;el.style.cssText='position:fixed;top:10px;right:12px;z-index:99999;padding:5px 11px;border-radius:0;background:rgba(12,15,20,0.88);border:1px solid rgba(255,180,30,0.65);color:#FFB41E;font:600 12px/1.2 system-ui,sans-serif;pointer-events:none;';document.body.appendChild(el);}el.textContent='教室 Wi-Fi 波动 %dms · 按 [3] 稳频';el.style.display='block';}catch(e){}})();" % [show_lag, lag_ms]
			webview.call("eval", banner_js)

	_poll_local_server_status(dt)


func _poll_local_server_status(dt: float) -> void:
	if not capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		if macos_desktop != null:
			macos_desktop.set_server_online(true)
		return
	if port_probe != null:
		port_probe.poll()
		var st: StreamPeerTCP.Status = port_probe.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			var was_offline: bool = not server_online_confirmed
			server_online_confirmed = true
			port_probe.disconnect_from_host()
			port_probe = null
			if macos_desktop != null:
				macos_desktop.set_server_online(true)
			if was_offline and not webview_reloaded_after_boot and webview != null and active_stronghold_url == STRONGHOLD_URL:
				webview_reloaded_after_boot = true
				if webview.has_method("load_url"):
					webview.call("load_url", active_stronghold_url)
				elif webview.has_method("reload"):
					webview.call("reload")
		elif st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			server_online_confirmed = false
			port_probe.disconnect_from_host()
			port_probe = null
			if macos_desktop != null:
				macos_desktop.set_server_online(false)
		return

	server_check_accum += dt
	var interval: float = 5.0 if server_online_confirmed else 1.0
	if server_check_accum >= interval:
		server_check_accum = 0.0
		port_probe = StreamPeerTCP.new()
		var err: Error = port_probe.connect_to_host("127.0.0.1", 3000)
		if err != OK:
			port_probe = null
			server_online_confirmed = false
			if macos_desktop != null:
				macos_desktop.set_server_online(false)


func _sync_webview_projection() -> void:
	if webview == null or classroom_3d == null or macos_desktop == null:
		return
	var should_show: bool = (
		controller.state == RoundController.State.PLAYING
		and not coop_modal_open
		and (not panel_view or not panel_view.visible)
		and not right_dragging
		and (devices == null or not devices.enabled)
		and classroom_3d.view_mode != "tactical"
		and not controller.device_sim.is_hidden
		and controller.device_sim.laptop_powered
		and macos_desktop.is_safari_front()
		and classroom_3d.is_laptop_facing_camera()
	)
	if should_show:
		var proj: Rect2 = classroom_3d.project_laptop_subrect(macos_desktop.get_safari_viewport_norm_rect())
		# Keep WebView2 strictly clear of the top HUD bar, right tactical rail, and bottom footer capsule
		var safe_rect := Rect2(Vector2(6.0, 56.0), Vector2(1072.0, 692.0))
		proj = proj.intersection(safe_rect)
		if proj.size.x < 240.0 or proj.size.y < 130.0:
			should_show = false
		else:
			# godot_wry v1.0.2 passes Control global_position/size directly as Win32 physical pixels,
			# ignoring Godot's canvas_items stretch & aspect="keep" letterboxing transform!
			# Multiply by viewport.get_screen_transform() so WebView2 aligns 1:1 at ANY window size or DPI.
			var stf: Transform2D = get_viewport().get_screen_transform()
			var phys_tl: Vector2 = stf * proj.position
			var phys_br: Vector2 = stf * (proj.position + proj.size)
			var phys_rect := Rect2(phys_tl.round(), (phys_br - phys_tl).round())
			if absf(phys_rect.position.x - last_web_rect.position.x) > 1.0 or absf(phys_rect.position.y - last_web_rect.position.y) > 1.0 or absf(phys_rect.size.x - last_web_rect.size.x) > 1.0 or absf(phys_rect.size.y - last_web_rect.size.y) > 1.0:
				webview.position = phys_rect.position
				webview.size = phys_rect.size
				last_web_rect = phys_rect
				if webview.has_method("resize"):
					webview.call("resize")
				if webview.has_method("zoom"):
					var dpi_scale: float = maxf(1.0, DisplayServer.screen_get_scale())
					var css_width: float = phys_rect.size.x / dpi_scale
					webview.call("zoom", clampf(css_width / 1220.0, 0.55, 1.0))

	if should_show != last_web_visible:
		last_web_visible = should_show
		webview.visible = should_show
		if webview.has_method("set_visible"):
			webview.call("set_visible", should_show)
		if webview.has_method("update_visibility"):
			webview.call("update_visibility")
		if should_show and webview.has_method("resize"):
			webview.call("resize")
		if should_show:
			_inject_stronghold_defaults()


func _set_camera_mode(mode: String) -> void:
	if classroom_3d == null:
		return
	if mode == "laptop_focus" and classroom_3d.view_mode != mode:
		rail_time = 0.0
		rail.modulate.a = 0.0
		rail.visible = false
	if devices and classroom_3d.view_mode != mode:
		devices.cancel_input()
	classroom_3d.set_view_mode(mode)
	if mode == "drawer":
		controller.set_active_device("phone")
	else:
		controller.set_active_device("laptop")
	if mode != "laptop_focus" and webview != null and webview.has_method("focus_parent"):
		webview.call("focus_parent")


func _toggle_emergency_hide() -> void:
	var hidden := controller.toggle_hide()
	right_dragging = false
	if devices:
		devices.set_masked(hidden)
	if macos_desktop:
		macos_desktop.set_boss_key(hidden)
	if phone_game:
		phone_game.set_hidden(hidden)
	_sync_webview_projection()


func _input(event: InputEvent) -> void:
	if panel_view and panel_view.visible and not (event is InputEventKey and event.keycode==KEY_H):
		panel_view.handle(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode == KEY_H and controller.state == RoundController.State.PLAYING and not coop_modal_open:
		if event.pressed and not event.echo:
			_toggle_emergency_hide()
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and devices:
			devices.drag.clear()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			right_dragging = false


func _unhandled_input(event: InputEvent) -> void:
	if controller.state==RoundController.State.HOME:
		if event is InputEventKey and event.pressed and not event.echo:
			home_store.key(event.keycode)
		return
	if coop_modal_open and event is InputEventMouse:
		return
	var legacy_input: bool = (devices == null or not devices.enabled) and not controller.device_sim.is_hidden and classroom_3d != null and classroom_3d.view_mode != "tactical"
	if controller.state == RoundController.State.PLAYING and !coop_modal_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I and (devices == null or !devices.typing()):
			rail_time = 0.0 if rail_time > 0 else 6.0
			return
		if devices and not controller.device_sim.is_hidden and devices.handle(event):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if controller.state == RoundController.State.PLAYING and classroom_3d != null:
			if right_dragging:
				classroom_3d.add_mouse_look(mm.relative)
				get_viewport().set_input_as_handled()
				return
			if legacy_input and macos_desktop != null:
				macos_desktop.handle_virtual_hover(classroom_3d.raycast_laptop_screen(mm.position))

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			right_dragging = mb.pressed
			if mb.pressed and webview != null and webview.has_method("focus_parent"):
				webview.call("focus_parent")
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and controller.state == RoundController.State.PLAYING:
			if webview != null and webview.has_method("focus_parent"):
				webview.call("focus_parent")
			# Raycast clicks directly onto the 3D MacBook Pro & 3D Drawer iPhone screens!
			if legacy_input:
				var lap_uv: Vector2 = classroom_3d.raycast_laptop_screen(mb.position)
				if classroom_3d.view_mode != "drawer" and lap_uv.x >= 0.0 and macos_desktop != null:
					macos_desktop.handle_virtual_click(lap_uv)
					get_viewport().set_input_as_handled()
					return
				var ph_uv: Vector2 = classroom_3d.raycast_phone_screen(mb.position)
				if classroom_3d.view_mode == "drawer" and ph_uv.x >= 0.0 and phone_game != null:
					if ph_uv.y > 0.78:
						if ph_uv.x < 0.27:
							phone_game.queue_direction(Vector2i.LEFT)
						elif ph_uv.x < 0.50:
							phone_game.queue_direction(Vector2i.UP)
						elif ph_uv.x < 0.73:
							phone_game.queue_direction(Vector2i.DOWN)
						else:
							phone_game.queue_direction(Vector2i.RIGHT)
					get_viewport().set_input_as_handled()
					return

	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return

	if controller.state == RoundController.State.PREP_SHOP and ke.keycode in [KEY_P, KEY_ESCAPE]:
		controller.resume_from_shop()
		return

	if controller.state != RoundController.State.PLAYING:
		if ke.keycode == KEY_ENTER or ke.keycode == KEY_SPACE:
			if controller.state == RoundController.State.TITLE:
				_on_start_campaign()
		return

	if coop_modal_open:
		if ke.keycode == KEY_ESCAPE:
			_toggle_coop_modal(false)
			get_viewport().set_input_as_handled()
		return

	# Arrow keys control Signal Snake inside the 3D drawer iPhone
	if legacy_input and classroom_3d.view_mode == "drawer" and phone_game != null:
		if phone_game.handle_key_input(ke):
			get_viewport().set_input_as_handled()
			return

	match ke.keycode:
		KEY_B:
			_open_panel()
		KEY_L:
			controller.power_sim.toggle_lights()
		KEY_1:
			_set_camera_mode("desk")
		KEY_F:
			if classroom_3d != null and classroom_3d.view_mode == "laptop_focus":
				_set_camera_mode("desk")
			else:
				_set_camera_mode("laptop_focus")
		KEY_2:
			_set_camera_mode("drawer")
		KEY_ESCAPE:
			if coop_modal_open:
				_toggle_coop_modal(false)
			elif webview != null and webview.has_method("focus_parent"):
				webview.call("focus_parent")
		KEY_M:
			_toggle_coop_modal()
		KEY_Q:
			if classroom_3d != null:
				classroom_3d.reset_look()
			if webview != null and webview.has_method("focus_parent"):
				webview.call("focus_parent")
		KEY_H:
			_toggle_emergency_hide()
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
				if classroom_3d.tactical_view:
					_set_camera_mode("desk")
				else:
					_set_camera_mode("tactical")
		KEY_P:
			controller.open_shop()
			_rebuild_shop_ui()


func _open_panel():
	if controller.state!=RoundController.State.PLAYING:return
	right_dragging=false
	if devices:devices.cancel_input()
	panel_view.epoch=controller.round_epoch
	panel_view.focus(true)

func _build_ui() -> void:
	ui_canvas = CanvasLayer.new()
	ui_canvas.name = "UILayer"
	add_child(ui_canvas)



	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.theme = ui_theme
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_canvas.add_child(ui_root)

	hud_layer = Control.new()
	hud_layer.name = "HUDLayer"
	hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hud_layer)

	_build_top_strip(hud_layer)
	rail = Control.new()
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(rail)
	_build_right_rail(rail)
	_build_footer_capsule(hud_layer)
	for button in hud_layer.find_children("*", "BaseButton", true, false):
		button.focus_mode = Control.FOCUS_NONE

	_build_title_modal(ui_root)
	_build_shop_modal(ui_root)
	_build_result_modal(ui_root)
	_build_coop_modal(ui_root)
	home_store=preload("res://presentation/home_store.gd").new()
	home_store.visible=false
	ui_root.add_child(home_store)
	home_store.leaving.connect(_leave_home)


func _build_top_strip(parent: Control) -> void:
	var glass := HudTheme.make_panel(Vector2(16, 10), Vector2(1248, 44), 16.0, 5.5, Color(0.035, 0.045, 0.062, 0.78), 0.008)
	parent.add_child(glass)

	var hbox := HBoxContainer.new()
	hbox.position = Vector2(28, 10)
	hbox.size = Vector2(1224, 44)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 12)
	parent.add_child(hbox)

	img_top_teacher = _make_icon_rect("teacher_chen.png", 32)
	hbox.add_child(img_top_teacher)

	lbl_top_round = Label.new()
	lbl_top_round.custom_minimum_size = Vector2(168, 0)
	lbl_top_round.add_theme_font_size_override("font_size", 12)
	lbl_top_round.add_theme_color_override("font_color", HudTheme.C_WHITE)
	hbox.add_child(lbl_top_round)

	hbox.add_child(_make_vdiv(24))

	var hp_vb := VBoxContainer.new()
	hp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_vb.add_theme_constant_override("separation", 3)
	lbl_top_hp = _make_mono_label("HP 100/100", 10, HudTheme.C_GRAY)
	bar_top_hp = ProgressBar.new()
	bar_top_hp.custom_minimum_size = Vector2(100, 5)
	bar_top_hp.show_percentage = false
	bar_top_hp.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.C_RED, 2))
	hp_vb.add_child(lbl_top_hp)
	hp_vb.add_child(bar_top_hp)
	hbox.add_child(hp_vb)

	var susp_vb := VBoxContainer.new()
	susp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	susp_vb.add_theme_constant_override("separation", 3)
	lbl_top_susp = _make_mono_label("怀疑 0%", 10, HudTheme.C_GRAY)
	bar_top_susp = ProgressBar.new()
	bar_top_susp.custom_minimum_size = Vector2(100, 5)
	bar_top_susp.show_percentage = false
	bar_top_susp.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(HudTheme.C_AMBER, 2))
	susp_vb.add_child(lbl_top_susp)
	susp_vb.add_child(bar_top_susp)
	hbox.add_child(susp_vb)

	hbox.add_child(_make_vdiv(24))

	hbox.add_child(_make_icon_rect("icon_cable.png", 18))
	var pwr_vb := VBoxContainer.new()
	pwr_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	pwr_vb.add_theme_constant_override("separation", 3)
	lbl_top_power = _make_mono_label("220V  0.00A", 11, HudTheme.C_WHITE)
	bar_top_power = ProgressBar.new()
	bar_top_power.custom_minimum_size = Vector2(88, 4)
	bar_top_power.show_percentage = false
	pwr_vb.add_child(lbl_top_power)
	pwr_vb.add_child(bar_top_power)
	hbox.add_child(pwr_vb)

	hbox.add_child(_make_vdiv(24))

	hbox.add_child(_make_icon_rect("icon_wifi.png", 18))
	lbl_top_wifi = _make_mono_label("65ms · 4%", 11, HudTheme.C_GRAY)
	lbl_top_wifi.custom_minimum_size = Vector2(96, 0)
	hbox.add_child(lbl_top_wifi)

	hbox.add_child(_make_vdiv(24))

	lbl_top_econ = _make_mono_label("⚡50%  ¥60", 11, HudTheme.C_WHITE)
	lbl_top_econ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_top_econ.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hbox.add_child(lbl_top_econ)

	hbox.add_child(_make_vdiv(24))

	lbl_top_bell = Label.new()
	lbl_top_bell.add_theme_font_size_override("font_size", 18)
	lbl_top_bell.add_theme_color_override("font_color", HudTheme.C_AMBER)
	hbox.add_child(lbl_top_bell)

	lbl_top_view = _make_mono_label("桌面视角", 10, HudTheme.C_GRAY)
	hbox.add_child(lbl_top_view)


func _build_right_rail(parent: Control) -> void:
	# Compact camera switcher (x=1084..1266, y=148..274)
	var sw_glass := HudTheme.make_panel(Vector2(1084, 148), Vector2(182, 126), 14.0, 5.5, Color(0.035, 0.045, 0.062, 0.80), 0.007)
	parent.add_child(sw_glass)

	var sw_vb := VBoxContainer.new()
	sw_vb.position = Vector2(1093, 158)
	sw_vb.size = Vector2(164, 106)
	sw_vb.add_theme_constant_override("separation", 6)
	parent.add_child(sw_vb)

	btn_mode_desk = Button.new()
	btn_mode_desk.text = "[1] 桌面电脑"
	btn_mode_desk.custom_minimum_size = Vector2(164, 31)
	btn_mode_desk.add_theme_font_size_override("font_size", 11)
	btn_mode_desk.pressed.connect(func(): _set_camera_mode("desk"))
	sw_vb.add_child(btn_mode_desk)

	btn_mode_focus = Button.new()
	btn_mode_focus.text = "[F] 凑近屏幕"
	btn_mode_focus.custom_minimum_size = Vector2(164, 31)
	btn_mode_focus.add_theme_font_size_override("font_size", 11)
	btn_mode_focus.pressed.connect(func(): _set_camera_mode("laptop_focus"))
	sw_vb.add_child(btn_mode_focus)

	btn_mode_drawer = Button.new()
	btn_mode_drawer.text = "[2] 抽屉手机"
	btn_mode_drawer.custom_minimum_size = Vector2(164, 31)
	btn_mode_drawer.add_theme_font_size_override("font_size", 11)
	btn_mode_drawer.pressed.connect(func(): _set_camera_mode("drawer"))
	sw_vb.add_child(btn_mode_drawer)
	for mode_button in [btn_mode_desk,btn_mode_drawer]:
		mode_button.icon=HudTheme.load_icon_tex("silhouette/18/icon_switch_device.png")

	# Action rail (x=1084..1266, y=288..738)
	var act_glass := HudTheme.make_panel(Vector2(1084, 288), Vector2(182, 450), 16.0, 5.5, Color(0.035, 0.045, 0.062, 0.80), 0.008)
	parent.add_child(act_glass)

	var act_vb := VBoxContainer.new()
	act_vb.position = Vector2(1093, 302)
	act_vb.size = Vector2(164, 422)
	act_vb.add_theme_constant_override("separation", 8)
	parent.add_child(act_vb)

	btn_hide = _make_dock_btn("icon_hide.png", "[H] 隐藏", func(): _toggle_emergency_hide())
	btn_strip = _make_dock_btn("icon_cable.png", "[C] 插拔排插", func(): controller.toggle_strip())
	btn_reset = _make_dock_btn("icon_breaker.png", "[R] 复位电闸", func(): controller.reset_breaker())
	btn_wifi_boost = _make_dock_btn("icon_wifi.png", "[3] Wi-Fi稳频", func(): controller.activate_wifi_boost())
	btn_attack = _make_dock_btn("icon_pulse.png", "[4] 过载冲击", func(): controller.activate_teacher_attack())
	btn_cam = _make_dock_btn("icon_camera.png", "[TAB] 战术俯视", func():
		if classroom_3d != null:
			_set_camera_mode("desk" if classroom_3d.tactical_view else "tactical")
	)
	var inspect_btn=_make_dock_btn("icon_inspect.png","[B] 配电箱",_open_panel)
	for btn: Button in [btn_hide, btn_strip, btn_reset, btn_wifi_boost, btn_attack, btn_cam,inspect_btn]:
		btn.custom_minimum_size = Vector2(164, 53)
		act_vb.add_child(btn)


func _build_footer_capsule(parent: Control) -> void:
	var glass := HudTheme.make_panel(Vector2(16, 752), Vector2(1248, 36), 14.0, 4.5, Color(0.03, 0.04, 0.055, 0.86), 0.005)
	parent.add_child(glass)

	var hb := HBoxContainer.new()
	hb.position = Vector2(28, 752)
	hb.size = Vector2(1224, 36)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(hb)

	var legend := _make_mono_label("[F] 聚焦   [2] 手机   [T] 平板   [O] 切换桌面   [I] 操作面板   [H] 隐藏" if OS.get_cmdline_user_args().has("--ue") else "WASD 转头看教室 · [1] 桌面电脑 · [F] 凑近屏幕 · [2] 低头看抽屉手机 · [H] 隐藏 · [I] 操作面板", 10, HudTheme.C_GRAY)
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

	var glass := HudTheme.make_panel(Vector2(200, 128), Vector2(880, 520), 22.0, 7.0, Color(0.047, 0.059, 0.078, 0.76), 0.010)
	title_modal.add_child(glass)

	var vb := VBoxContainer.new()
	vb.position = Vector2(236, 152)
	vb.size = Vector2(808, 472)
	vb.add_theme_constant_override("separation", 16)
	title_modal.add_child(vb)

	var title := Label.new()
	title.text = "CABLEFIELD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HudTheme.C_WHITE)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "课堂潜行    /    课桌电脑    /    抽屉手机"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", HudTheme.C_SLATE_EDGE)
	vb.add_child(sub)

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

	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = HudTheme.C_HAIRLINE
	vb.add_child(div)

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

	var start_btn := Button.new()
	start_btn.text = "在家准备"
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

	var sheet_pos := Vector2(130, 100)
	var sheet_sz := Vector2(1020, 600)
	var glass := HudTheme.make_panel(sheet_pos, sheet_sz, 22.0, 7.0, Color(0.047, 0.059, 0.078, 0.78), 0.010)
	shop_modal.add_child(glass)

	var main_vb := VBoxContainer.new()
	main_vb.position = sheet_pos + Vector2(24, 18)
	main_vb.size = sheet_sz - Vector2(48, 36)
	main_vb.add_theme_constant_override("separation", 12)
	shop_modal.add_child(main_vb)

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

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	main_vb.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shop_rows_box = VBoxContainer.new()
	shop_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_rows_box.add_theme_constant_override("separation", 4)
	scroll.add_child(shop_rows_box)
	body.add_child(scroll)

	var preview := PanelContainer.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.add_theme_stylebox_override("panel", HudTheme.make_panel_style(HudTheme.C_CARD_BG, HudTheme.C_HAIRLINE, 16, 1))
	body.add_child(preview)

	var p_vb := VBoxContainer.new()
	p_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	p_vb.add_theme_constant_override("separation", 10)
	preview.add_child(p_vb)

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
	bs.set_corner_radius_all(0)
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
	btn_shop_buy.pressed.connect(func():
		if controller.buy_upgrade(selected_shop_id):
			_rebuild_shop_ui()
	)
	p_vb.add_child(btn_shop_buy)

	var fline := ColorRect.new()
	fline.custom_minimum_size = Vector2(0, 1)
	fline.color = HudTheme.C_HAIRLINE
	main_vb.add_child(fline)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	lbl_shop_hint = _make_mono_label("", 11, HudTheme.C_DIM)
	lbl_shop_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(lbl_shop_hint)

	btn_shop_next = Button.new()
	btn_shop_next.icon = HudTheme.load_icon_tex("silhouette/18/icon_start_class.png")
	btn_shop_next.text = "进入下一节 →"
	btn_shop_next.custom_minimum_size = Vector2(200, 40)
	btn_shop_next.add_theme_font_size_override("font_size", 14)
	btn_shop_next.add_theme_stylebox_override("normal", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 10, 1))
	btn_shop_next.pressed.connect(func():
		if controller.state != RoundController.State.PREP_SHOP:
			return
		if controller.can_advance():
			phase2_need_reset = true
			controller.next_round()
		else:
			controller.resume_from_shop()
	)
	footer.add_child(btn_shop_next)
	main_vb.add_child(footer)


func _rebuild_shop_ui() -> void:
	if shop_rows_box == null:
		return
	for ch: Node in shop_rows_box.get_children():
		ch.queue_free()

	lbl_shop_cash.text = "资金 ¥%d" % controller.cash
	lbl_shop_progress.text = "当前进度 第 %d / 4 节" % (controller.current_round_index + 1)
	if controller.can_advance():
		btn_shop_next.text = "进入第 %d 节 →" % (controller.current_round_index + 2)
		lbl_shop_hint.text = "本节已结算"
	else:
		btn_shop_next.text = "返回课堂"
		lbl_shop_hint.text = "课堂已暂停    [P / Esc] 返回"

	for item: Dictionary in EquipmentDefs.get_items():
		var item_id: String = String(item["id"])
		var cur_lv: int = int(controller.upgrades.get(item_id, 0))
		var max_lv: int = int(item["max_level"])
		var cost: int = int(item["cost"])
		var is_sel: bool = (item_id == selected_shop_id)

		var row_panel := PanelContainer.new()
		row_panel.custom_minimum_size = Vector2(0, 64)
		var bg_c: Color = Color(0.11, 0.14, 0.18, 0.94) if is_sel else Color(0.04, 0.05, 0.07, 0.52)
		var sb := HudTheme.make_panel_style(bg_c, HudTheme.C_SLATE_EDGE if is_sel else HudTheme.C_HAIRLINE, 8, 1)
		sb.content_margin_left = 0
		row_panel.add_theme_stylebox_override("panel", sb)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row_panel.add_child(hb)

		var active_bar := ColorRect.new()
		active_bar.custom_minimum_size = Vector2(3, 46)
		active_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		active_bar.color = HudTheme.C_WHITE if is_sel else Color(0, 0, 0, 0)
		hb.add_child(active_bar)

		var ico := _make_icon_rect(String(EQUIP_ICONS.get(item_id, "equip_power_bank.png")), 40)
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

	var glass := HudTheme.make_panel(Vector2(370, 190), Vector2(540, 390), 22.0, 7.0, Color(0.047, 0.059, 0.078, 0.78), 0.010)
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


func _build_coop_modal(parent: Control) -> void:
	coop_modal = Control.new()
	coop_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	coop_modal.visible = false
	parent.add_child(coop_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.045, 0.56)
	coop_modal.add_child(dim)

	var glass := HudTheme.make_panel(Vector2(280, 165), Vector2(720, 440), 22.0, 7.0, Color(0.047, 0.059, 0.078, 0.84), 0.010)
	coop_modal.add_child(glass)

	var vb := VBoxContainer.new()
	vb.position = Vector2(316, 192)
	vb.size = Vector2(648, 386)
	vb.add_theme_constant_override("separation", 14)
	coop_modal.add_child(vb)

	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.text = "教室联机中心  ·  卫戍协议：盟约 v0.4.2"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", HudTheme.C_WHITE)
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "返回电脑  [Esc]"
	btn_close.custom_minimum_size = Vector2(124, 32)
	btn_close.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.08, 0.10, 0.13), HudTheme.C_TILE_EDGE, 8, 1))
	btn_close.pressed.connect(func(): _toggle_coop_modal(false))
	hdr.add_child(btn_close)
	vb.add_child(hdr)

	lbl_coop_status = _make_mono_label("当前状态：内置联机服就绪", 12, HudTheme.C_CAL_GREEN)
	vb.add_child(lbl_coop_status)

	var div1 := ColorRect.new()
	div1.custom_minimum_size = Vector2(0, 1)
	div1.color = HudTheme.C_HAIRLINE
	vb.add_child(div1)

	# Section 1: Host in your classroom seat (LAN invite link)
	var host_lbl := Label.new()
	host_lbl.text = "1. 邀请同教室 / 同局域网队友加入你的战局（支持 1–4 人联机协作）"
	host_lbl.add_theme_font_size_override("font_size", 13)
	host_lbl.add_theme_color_override("font_color", HudTheme.C_GRAY)
	vb.add_child(host_lbl)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 10)
	var url_box := PanelContainer.new()
	url_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url_box.add_theme_stylebox_override("panel", HudTheme.make_panel_style(Color("050608"), HudTheme.C_HAIRLINE, 8, 1))
	lbl_coop_lan_url = _make_mono_label("http://%s:3000" % lan_ip, 14, HudTheme.C_WHITE)
	lbl_coop_lan_url.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	url_box.add_child(lbl_coop_lan_url)
	host_row.add_child(url_box)

	var btn_copy := Button.new()
	btn_copy.text = "复制联机链接"
	btn_copy.custom_minimum_size = Vector2(138, 38)
	btn_copy.add_theme_stylebox_override("normal", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 8, 1))
	btn_copy.pressed.connect(func():
		var link: String = lbl_coop_lan_url.text
		DisplayServer.clipboard_set(link)
		if lbl_coop_feedback != null:
			lbl_coop_feedback.text = "已复制联机地址到剪贴板：%s（队友浏览器或 Cablefield 内直连即可）" % link
			lbl_coop_feedback.add_theme_color_override("font_color", HudTheme.C_CAL_GREEN)
	)
	host_row.add_child(btn_copy)
	vb.add_child(host_row)

	var div2 := ColorRect.new()
	div2.custom_minimum_size = Vector2(0, 1)
	div2.color = HudTheme.C_HAIRLINE
	vb.add_child(div2)

	# Section 2: Join friend's server or room code directly inside the MacBook
	var join_lbl := Label.new()
	join_lbl.text = "2. 直连队友电脑或远程房间（可填 192.168.x.x:3000、完整网址，或本机 4 位房间号）"
	join_lbl.add_theme_font_size_override("font_size", 13)
	join_lbl.add_theme_color_override("font_color", HudTheme.C_GRAY)
	vb.add_child(join_lbl)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 10)
	edit_coop_target = LineEdit.new()
	edit_coop_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_coop_target.custom_minimum_size = Vector2(0, 38)
	edit_coop_target.placeholder_text = "例如: 192.168.1.25:3000  或  ABCD"
	edit_coop_target.add_theme_font_size_override("font_size", 14)
	edit_coop_target.text_submitted.connect(func(txt: String): _connect_coop_target(txt))
	join_row.add_child(edit_coop_target)

	var btn_join := Button.new()
	btn_join.text = "立即连接"
	btn_join.custom_minimum_size = Vector2(116, 38)
	btn_join.add_theme_stylebox_override("normal", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 8, 1))
	btn_join.pressed.connect(func(): _connect_coop_target(edit_coop_target.text))
	join_row.add_child(btn_join)

	var btn_local := Button.new()
	btn_local.text = "切回本机服"
	btn_local.custom_minimum_size = Vector2(112, 38)
	btn_local.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.08, 0.10, 0.13), HudTheme.C_TILE_EDGE, 8, 1))
	btn_local.pressed.connect(func(): _connect_coop_target(STRONGHOLD_URL))
	join_row.add_child(btn_local)
	vb.add_child(join_row)

	lbl_coop_feedback = Label.new()
	lbl_coop_feedback.text = "提示：联机对战期间按 [H] 切高数课件时，WebSocket 联机会在后台保持不断线；联机协作享 +50% 过载充能。"
	lbl_coop_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_coop_feedback.add_theme_font_size_override("font_size", 12)
	lbl_coop_feedback.add_theme_color_override("font_color", HudTheme.C_DIM)
	vb.add_child(lbl_coop_feedback)


func _toggle_coop_modal(force_state: Variant = null) -> void:
	if controller.state != RoundController.State.PLAYING and force_state != false:
		return
	if force_state is bool:
		coop_modal_open = bool(force_state)
	else:
		coop_modal_open = not coop_modal_open
	if coop_modal != null:
		coop_modal.visible = coop_modal_open
	if coop_modal_open:
		right_dragging = false
		if devices: devices.cancel_input()
		_refresh_coop_status_ui()
		if webview != null and webview.has_method("focus_parent"):
			webview.call("focus_parent")
		if edit_coop_target != null:
			edit_coop_target.grab_focus()
	_sync_webview_projection()


func _connect_coop_target(raw_input: String) -> void:
	var s: String = raw_input.strip_edges()
	if s.is_empty():
		return
	var target_url: String = s
	if not (s.begins_with("http://") or s.begins_with("https://")):
		if s.find(".") == -1 and s.find(":") == -1 and s.length() <= 10:
			# Treated as a room code on the local integrated server
			target_url = STRONGHOLD_URL + "/?room=" + s.to_upper()
		else:
			target_url = "http://" + s
	active_stronghold_url = target_url
	if webview != null:
		if webview.has_method("load_url"):
			webview.call("load_url", target_url)
		else:
			webview.set("url", target_url)
	if macos_desktop != null:
		macos_desktop.push_terminal_log("[LAN] Connected Safari -> " + target_url)
	if lbl_coop_feedback != null:
		lbl_coop_feedback.text = "正在连接：%s" % target_url
		lbl_coop_feedback.add_theme_color_override("font_color", HudTheme.C_CAL_GREEN)
	_refresh_coop_status_ui()
	_toggle_coop_modal(false)


func _on_start_campaign() -> void:
	phase2_need_reset = true
	controller.line_seed_offset=randi() if not OS.get_cmdline_user_args().has("--fixed-line") and DisplayServer.get_name()!="headless" else 0
	controller.start_campaign()
	home_store.enter(controller,cjk_font,preferred_laptop)
	_sync_all_ui(0)

func _leave_home():
	classroom_3d.fit_macbook(controller.products[controller.laptop_id].specs)
	phase2_need_reset=true
	if macos_desktop != null:
		macos_desktop.set_boss_key(false)
		macos_desktop.set_active_app("safari")
	if phone_game != null:
		phone_game.restart_game()
	_set_camera_mode("desk")


func _on_result_primary_pressed() -> void:
	match controller.state:
		RoundController.State.ROUND_CLEAR:
			phase2_need_reset = true
			controller.next_round()
		RoundController.State.GAME_OVER:
			phase2_need_reset = true
			controller.restart_current_round()
		RoundController.State.CAMPAIGN_VICTORY:
			_on_start_campaign()


func _sync_all_ui(dt: float) -> void:
	if title_modal == null or hud_layer == null:
		return
	var st: RoundController.State = controller.state
	var is_play: bool = (st == RoundController.State.PLAYING)

	home_store.visible = st==RoundController.State.HOME
	title_modal.visible = (st == RoundController.State.TITLE)
	shop_modal.visible = (st == RoundController.State.PREP_SHOP)
	result_modal.visible = (
		st == RoundController.State.ROUND_CLEAR
		or st == RoundController.State.GAME_OVER
		or st == RoundController.State.CAMPAIGN_VICTORY
	)
	hud_layer.visible = is_play and (not panel_view or not panel_view.visible)
	if not is_play and was_playing:
		right_dragging = false
		if devices: devices.cancel_input()
	if is_play and !was_playing:
		rail_time = 3.0
	was_playing = is_play
	rail_time = maxf(0, rail_time - dt)
	rail.modulate.a = move_toward(rail.modulate.a, 1.0 if rail_time > 0 else 0.0, dt*5)
	rail.visible = rail.modulate.a > 0.0

	var p_file: String = TEACHER_PORTRAITS[clampi(controller.current_round_index, 0, TEACHER_PORTRAITS.size() - 1)]
	var p_tex: Texture2D = HudTheme.load_icon_tex(p_file)
	if img_top_teacher != null and p_tex != null:
		img_top_teacher.texture = p_tex
	if img_result_portrait != null and p_tex != null:
		img_result_portrait.texture = p_tex

	btn_result_primary.icon=HudTheme.load_icon_tex("silhouette/18/icon_start_class.png") if st==RoundController.State.ROUND_CLEAR else null
	if st == RoundController.State.ROUND_CLEAR:
		lbl_result_title.text = "下课胜利"
		lbl_result_title.add_theme_color_override("font_color", HudTheme.C_GREEN)
		lbl_result_body.text = "完成方式: %s\n当前总分: %d   资金: ¥%d" % ["击溃老师" if controller.last_win_mode == "ELIMINATION" else "坚持到下课", controller.score, controller.cash]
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
		lbl_result_body.text = "成功躲过全部老师的巡查！\n最终总分: %d   剩余资金: ¥%d" % [controller.score, controller.cash]
		btn_result_shop.visible = false
		btn_result_primary.text = "重新挑战"

	lbl_top_round.text = "第%d节 %s" % [controller.current_round_index + 1, String(controller.current_round_cfg.get("short_title", ""))]
	var t: TeacherAISim = controller.teacher_sim
	lbl_top_hp.text = "HP %d/%d%s" % [int(round(t.hp)), int(round(t.max_hp)), " 晕眩" if t.stun_timer > 0.0 else ""]
	bar_top_hp.max_value = maxf(1.0, t.max_hp)
	bar_top_hp.value = t.hp

	lbl_top_susp.text = "怀疑 %d%%%s" % [int(round(t.suspicion)), " 伪装" if controller.device_sim.is_hidden else ""]
	bar_top_susp.max_value = 100.0
	bar_top_susp.value = t.suspicion

	var p: PowerGridSim = controller.power_sim
	var p_col: Color = HudTheme.C_RED if (p.tripped or p.relay_open) else (HudTheme.C_DIM if not p.power_supplied else (HudTheme.C_AMBER if p.warning else HudTheme.C_GREEN))
	lbl_top_power.text = "%.0fV  %.2fA" % [p.bus_v,p.current_amps]
	lbl_top_power.add_theme_color_override("font_color", p_col)
	bar_top_power.max_value = maxf(1.0, p.breaker_cap_amps)
	bar_top_power.value = p.current_amps
	bar_top_power.add_theme_stylebox_override("fill", HudTheme.make_progress_fill(p_col, 2))

	var w: WifiSim = controller.wifi_sim
	var w_col: Color = HudTheme.C_GREEN if w.boost_remaining > 0.0 else (HudTheme.C_RED if w.disconnected else (HudTheme.C_AMBER if w.ping_ms >= 150.0 else HudTheme.C_GRAY))
	var ping_text := "%dms" % roundi(w.ping_ms) if w.has_rtt else "—"
	var loss_text := "%d%%" % roundi(w.packet_loss * 100.0) if w.has_loss else "—"
	lbl_top_wifi.text = "离线" if w.disconnected else ping_text + " · " + loss_text
	lbl_top_wifi.add_theme_color_override("font_color", w_col)

	lbl_top_econ.text = "⚡%d%%  ¥%d" % [int(round(controller.skill_energy)), controller.cash]
	var secs: int = maxi(0, ceili(controller.bell_remaining - 1e-9))
	lbl_top_bell.text = "%02d:%02d" % [secs / 60, secs % 60]

	var vm: String = classroom_3d.view_mode if classroom_3d != null else "desk"
	lbl_top_view.text = {"desk": "桌面视角", "laptop_focus": "凑近屏幕", "drawer": "抽屉手机", "tactical": "俯视网格"}.get(vm, "桌面视角")

	var act_sb := HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 8, 1)
	var idle_sb := HudTheme.make_button_style(Color(0.05, 0.06, 0.08, 0.65), HudTheme.C_HAIRLINE, 8, 1)
	btn_mode_desk.add_theme_stylebox_override("normal", act_sb if vm == "desk" else idle_sb)
	btn_mode_focus.add_theme_stylebox_override("normal", act_sb if vm == "laptop_focus" else idle_sb)
	btn_mode_drawer.add_theme_stylebox_override("normal", act_sb if vm == "drawer" else idle_sb)

	var d: DeviceSim = controller.device_sim
	btn_hide.text = "[H] 恢复" if d.is_hidden else "[H] 隐藏"
	btn_strip.text = "[C] 拔掉排插" if p.strip_connected else "[C] 插上排插"
	btn_reset.text = "[R] %.1fs" % p.reset_cooldown if (p.tripped and p.reset_cooldown > 0.0) else "[R] 复位电闸"
	btn_reset.disabled = not is_play or not p.tripped or p.reset_cooldown > 0.0 or p.relay_open
	btn_wifi_boost.text = "[3] %.0fs" % w.boost_remaining if w.boost_remaining > 0.0 else ("[3] CD%.0f" % w.boost_cooldown if w.boost_cooldown > 0.0 else "[3] Wi-Fi稳频")
	btn_wifi_boost.disabled = not is_play or w.boost_cooldown > 0.0
	btn_attack.text = "[4] 过载冲击"
	btn_attack.disabled = not is_play or controller.skill_energy < RoundController.TEACHER_ATTACK_ENERGY_COST
	btn_cam.text = "[TAB] 回课桌" if vm == "tactical" else "[TAB] 战术俯视"

	lbl_footer_status.text = controller.last_event_text
	if p.relay_open:
		lbl_footer_cal.text="保护 %.1fs"%p.recovery
	elif p.tripped:
		lbl_footer_cal.text = "CAL: TRIPPED"
		lbl_footer_cal.add_theme_color_override("font_color", HudTheme.C_RED)
	elif p.warning:
		lbl_footer_cal.text = p.voltage_fault if p.voltage_fault!="" else "CAL: HIGH LOAD"
		lbl_footer_cal.add_theme_color_override("font_color", HudTheme.C_AMBER)
	elif controller.phase2_bridge_live:
		var focused: Dictionary = d.snapshots[d.focused_device()]
		var hot := bool(focused.get("throttled", false))
		lbl_footer_cal.text = "%s · %.1fW · %.1fWh · %.0f°C%s" % [
			focused.get("model_name", d.focused_device()), focused.get("consumption_w", 0.0),
			focused.get("battery_wh", 0.0), focused.get("temperature_c", 0.0), " · 降频" if hot else ""]
		lbl_footer_cal.add_theme_color_override("font_color", HudTheme.C_AMBER if hot else HudTheme.C_CAL_GREEN)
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
	if filename.begins_with("icon_") or filename in ["equip_surge_strip.png","equip_wifi_booster.png"]:
		var pixels=18 if sz<=18 and filename.begins_with("icon_") and filename not in ["icon_wifi.png","icon_cable.png"] else (32 if sz<=32 else 64)
		filename="silhouette/%d/%s"%[pixels,filename]
	tr.texture = HudTheme.load_icon_tex(filename)
	return tr


func _make_dock_btn(icon_file: String, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.icon = HudTheme.load_icon_tex("silhouette/64/"+icon_file)
	b.expand_icon = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_constant_override("h_separation", 8)
	b.add_theme_stylebox_override("normal", HudTheme.make_button_style(Color(0.07, 0.09, 0.12, 0.86), HudTheme.C_HAIRLINE, 10, 1))
	b.add_theme_stylebox_override("hover", HudTheme.make_button_style(HudTheme.C_SLATE, HudTheme.C_SLATE_EDGE, 10, 1))
	b.pressed.connect(cb)
	return b


func _run_screenshot_capture() -> void:
	DirAccess.make_dir_recursive_absolute(capture_dir)

	# 1. Seated at desk looking at 3D MacBook Pro ON desk running full macOS Desktop + Safari localhost:3000
	_on_start_campaign()
	home_store.key(KEY_ENTER)
	home_store.key(KEY_ENTER)
	_set_camera_mode("desk")
	if classroom_3d != null:
		classroom_3d.reset_look()
		classroom_3d.snap_camera_immediate()
	await _wait_frames(10)
	_save_shot("godot_shot_desk_macos_safari.png")

	# 2. Turned head right (+32° yaw) with WASD — 3D MacBook physically stays planted on desk to your left!
	if classroom_3d != null:
		classroom_3d.set_look_offsets(32.0, 2.0)
		classroom_3d.snap_camera_immediate()
	await _wait_frames(10)
	_save_shot("godot_shot_wasd_turn_right.png")

	# 3. Lean-in Focus [F] showing macOS Activity Monitor (real live hardware telemetry graphs!)
	_set_camera_mode("laptop_focus")
	if macos_desktop != null:
		macos_desktop.set_active_app("monitor")
	if classroom_3d != null:
		classroom_3d.reset_look()
		classroom_3d.snap_camera_immediate()
	await _wait_frames(10)
	_save_shot("godot_shot_macos_apps.png")

	# 4. Look down [2] into 3D desk drawer showing 3D iPhone 16 Pro physically lying beside textbooks!
	controller.start_round(2)
	controller.cash = 240
	_set_camera_mode("drawer")
	if classroom_3d != null:
		classroom_3d.reset_look()
		classroom_3d.snap_camera_immediate()
	if phone_game != null:
		phone_game.queue_direction(Vector2i.UP)
	for i in range(28):
		controller.step(0.04)
		_sync_3d_devices(0.04)
		if i == 10 and phone_game != null:
			phone_game.queue_direction(Vector2i.RIGHT)
	await _wait_frames(10)
	_save_shot("godot_shot_drawer_phone_3d.png")

	# 5. Museum Dual-Column Prep Shop
	controller.cash = 320
	controller.buy_upgrade("surge_strip")
	selected_shop_id = "power_bank"
	controller.open_shop()
	_rebuild_shop_ui()
	await _wait_frames(10)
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
