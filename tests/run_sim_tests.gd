extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== CABLEFIELD HEADLESS SIMULATION TESTS ===")
	_test_1_defs()
	_test_2_power_grid_sim()
	_test_3_wifi_sim()
	_test_4_teacher_ai_sim()
	_test_5_round_controller_campaign()
	_test_6_laptop_space_shooter()
	_test_7_phone_neon_snake()
	_test_8_main_scene_load()
	_test_9_stronghold_protocol_and_wasd_look()
	_test_10_macos_desktop_and_3d_devices()

	print("=== SUMMARY: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("[PASS] %s" % msg)
	else:
		failed += 1
		push_error("[FAIL] %s" % msg)


func _test_1_defs() -> void:
	var rounds: Array[Dictionary] = RoundDefs.get_rounds()
	_assert_true(rounds.size() == 4, "RoundDefs returns 4 rounds")
	_assert_true(
		float(rounds[0]["teacher_hp"]) < float(rounds[1]["teacher_hp"])
		and float(rounds[1]["teacher_hp"]) < float(rounds[2]["teacher_hp"])
		and float(rounds[2]["teacher_hp"]) < float(rounds[3]["teacher_hp"]),
		"Teacher HP escalates across all 4 rounds"
	)
	_assert_true(
		float(rounds[0]["duration"]) < float(rounds[3]["duration"]),
		"Round duration escalates from Round 1 to Round 4"
	)
	var items: Array[Dictionary] = EquipmentDefs.get_items()
	_assert_true(items.size() == 6, "EquipmentDefs returns 6 upgrades")


func _test_2_power_grid_sim() -> void:
	var sim := PowerGridSim.new()
	var r1: Dictionary = RoundDefs.get_round(0)
	sim.configure(r1, {"surge_strip": 0})
	_assert_true(is_equal_approx(sim.breaker_cap_amps, 32.0), "PowerGrid main rating 32 A")

	# Normal load
	sim.step(0.1, true, false, false, 0.2)
	_assert_true(sim.power_supplied and not sim.tripped, "Normal load stays powered")

	sim.extra_w[5]=2900
	sim.step_metered(.1,{})
	_assert_true(sim.amps[5]/16>=.85 and sim.warning,"Branch warns at high demand")
	sim.extra_w[5]=8600
	for i in 130:sim.step_metered(.1,{})
	_assert_true(sim.tripped and not sim.power_supplied, "Overload trips breaker")
	_assert_true(not sim.try_reset_breaker(), "Cannot reset during 4.5s cooldown")
	sim.extra_w[5]=0
	sim.step(4.6, false, false, false, 0.0)
	_assert_true(sim.try_reset_breaker() and not sim.tripped, "Breaker resets after cooldown")

	# Strip protection cannot change the wall rating.
	sim.configure(r1, {"surge_strip": 2})
	_assert_true(is_equal_approx(sim.breaker_cap_amps, 32.0) and sim.strip_level==2, "Strip protection independent of breaker")

	# Teacher unplug
	sim.unplug_by_teacher()
	_assert_true(not sim.strip_connected and not sim.power_supplied, "Teacher unplug cuts strip power")


func _test_3_wifi_sim() -> void:
	var sim := WifiSim.new()
	var r3: Dictionary = RoundDefs.get_round(2)
	sim.configure(r3, {})
	sim.step(0.1)
	var p0: float = sim.ping_ms
	sim.step(2.6)
	var p1: float = sim.ping_ms
	_assert_true(absf(p1 - p0) > 10.0, "Wi-Fi congestion waves dynamically vary ping")
	_assert_true(sim.trigger_boost(), "Wi-Fi boost triggers cleanly")
	_assert_true(sim.ping_ms < p1 * 0.5, "Wi-Fi boost immediately lowers ping")


func _test_4_teacher_ai_sim() -> void:
	var sim := TeacherAISim.new()
	var r2: Dictionary = RoundDefs.get_round(1) # unplugs_strip = true
	sim.configure(r2, {})
	var start_pos: Vector2 = sim.pos_xz
	sim.step(0.8, "laptop", false, true, Vector2(99, 99))
	_assert_true(sim.pos_xz.distance_to(start_pos) > 0.2, "Teacher patrols along waypoints")

	# Place directly looking at player (+Z) moving toward +Z so cone stays aimed
	sim.active_route = [Vector2(0.0, 4.0)]
	sim.route_idx = 0
	sim.pause_timer = 0.0
	sim.pos_xz = Vector2(0.0, 0.0)
	sim.yaw = 0.0 # facing +Z
	var r_lap: Dictionary = sim.step(0.5, "laptop", false, true, Vector2(0.0, 2.0))
	var susp_lap: float = float(r_lap["suspicion"])
	_assert_true(bool(r_lap["seeing_player"]) and susp_lap > 0.0, "Vision cone detects player desk")

	# Phone lowers suspicion gain rate by 60%
	sim.pos_xz = Vector2(0.0, 0.0)
	sim.yaw = 0.0
	sim.suspicion = 0.0
	var r_ph: Dictionary = sim.step(0.5, "phone", false, true, Vector2(0.0, 2.0))
	var susp_ph: float = float(r_ph["suspicion"])
	_assert_true(susp_ph < susp_lap * 0.5, "Phone lowers suspicion gain vs Laptop")

	# Boss key hide drops suspicion
	sim.suspicion = 50.0
	sim.step(0.5, "laptop", true, true, Vector2(0.0, 2.0))
	_assert_true(sim.suspicion < 50.0, "Boss Key hide cools down suspicion")

	# Round 2 unplugs strip near right aisle
	sim.pos_xz = TeacherAISim.STRIP_WORLD_XZ + Vector2(0.2, 0.0)
	sim.unplug_cd = 0.0
	var r_unplug: Dictionary = sim.step(0.05, "laptop", false, true, Vector2(99, 99))
	_assert_true(bool(r_unplug["unplugged_strip"]), "Round 2 teacher unplugs nearby energized strip")

	# Damage + stun + elimination
	sim.take_damage(50.0)
	_assert_true(sim.stun_timer > 1.0 and sim.alert_state == "STUNNED", "Damage stuns teacher")
	sim.take_damage(999.0)
	_assert_true(sim.hp <= 0.0, "Teacher HP reaches 0 on elimination")


func _test_5_round_controller_campaign() -> void:
	var ctrl := RoundController.new()
	ctrl.start_campaign()
	ctrl.buy_device("air")
	ctrl.depart()
	_assert_true(ctrl.state == RoundController.State.PLAYING, "Campaign starts Round 1 in PLAYING")

	# Survival victory
	ctrl.bell_remaining = 0.05
	ctrl.step(0.1)
	_assert_true(ctrl.state == RoundController.State.ROUND_CLEAR and ctrl.last_win_mode == "SURVIVAL", "Survival victory when bell hits 0")

	# Prep shop purchase
	ctrl.open_shop()
	var cash_before: int = ctrl.cash
	_assert_true(ctrl.buy_upgrade("power_bank"), "Prep Shop buys power_bank")
	_assert_true(ctrl.cash < cash_before and int(ctrl.upgrades["power_bank"]) == 1, "Purchase deducts cash and increments level")

	# Elimination victory across remaining rounds to CAMPAIGN_VICTORY
	ctrl.next_round() # Round 2
	ctrl.teacher_sim.hp = 10.0
	ctrl.skill_energy = 100.0
	ctrl.activate_teacher_attack()
	_assert_true(ctrl.state == RoundController.State.ROUND_CLEAR and ctrl.last_win_mode == "ELIMINATION", "Elimination victory when teacher HP hits 0")

	ctrl.next_round() # Round 3
	ctrl.bell_remaining = 0.02
	ctrl.step(0.05)
	_assert_true(ctrl.state == RoundController.State.ROUND_CLEAR, "Round 3 cleared")

	ctrl.next_round() # Round 4
	ctrl.bell_remaining = 0.02
	ctrl.step(0.05)
	_assert_true(ctrl.state == RoundController.State.CAMPAIGN_VICTORY, "Clearing Round 4 reaches CAMPAIGN_VICTORY")


func _test_6_laptop_space_shooter() -> void:
	var game := LaptopSpaceShooter.new()
	game.setup("laptop")
	game.set_focused(true)
	game.enemies.clear()
	game.player_x = 160.0
	game.spawn_test_enemy(160.0, 120.0)
	var earned := {"pts": 0, "cash": 0, "energy": 0.0}
	game.score_earned.connect(func(p: int, c: int, e: float):
		earned["pts"] += p
		earned["cash"] += c
		earned["energy"] += e
	)
	game.fire_player_laser()
	for _i in range(25):
		game.step_game(0.02)
	_assert_true(int(earned["pts"]) > 0 and int(earned["cash"]) > 0 and float(earned["energy"]) > 0.0, "Star Breaker laser hit awards score, cash, and energy")

	# Blackout pauses
	var prev_score: int = game.game_score
	game.sync_environment(false, 0.0, 50.0, 0.0)
	game.fire_player_laser()
	game.step_game(0.1)
	_assert_true(not game.is_powered and game.game_score == prev_score, "Star Breaker pauses cleanly on blackout")
	game.free()


func _test_7_phone_neon_snake() -> void:
	var game := PhoneNeonSnake.new()
	game.setup("phone")
	game.set_focused(true)
	var start_len: int = game.snake.size()
	var head: Vector2i = game.snake[0]
	game.place_food_at(head + Vector2i.RIGHT)
	# Heavy Wi-Fi lag (500ms, 50% loss) must NOT break/pause phone snake!
	game.sync_environment(true, 1.0, 500.0, 0.50)
	game.queue_direction(Vector2i.RIGHT)
	game.step_game(0.20)
	var st: Dictionary = game.get_debug_state()
	_assert_true(int(st["length"]) == start_len + 1 and int(st["score"]) > 0, "Signal Snake eats food, grows, and scores even at 500ms Wi-Fi lag")
	game.free()


func _test_8_main_scene_load() -> void:
	var packed: PackedScene = load("res://presentation/main.tscn")
	_assert_true(packed != null, "main.tscn loads cleanly")
	if packed == null:
		return
	var inst: Node = packed.instantiate()
	_assert_true(inst != null, "main.tscn instantiates cleanly")
	root.add_child(inst)
	inst._process(0.016)
	_assert_true(inst.panel_view.handles.size()==8, "main.tscn loaded all eight breaker handles")
	root.remove_child(inst)
	inst.free()


func _test_9_stronghold_protocol_and_wasd_look() -> void:
	var sp := LaptopStrongholdProtocol.new()
	sp.setup("laptop")
	sp.set_focused(true)
	var st0: Dictionary = sp.get_debug_state()
	_assert_true(int(st0["deployed"]) == 2 and int(st0["bench"]) == 1, "Stronghold Protocol starts with 2 deployed + 1 bench")

	# 3-of-a-kind Elite ★2 auto-merge (1 swift already on bench, recruit 2 more!)
	sp.gold = 20
	sp.recruit_operator_by_id("swift", 2)
	sp.recruit_operator_by_id("swift", 2)
	var st_merge: Dictionary = sp.get_debug_state()
	_assert_true(int(st_merge["merges"]) == 1, "Stronghold Protocol auto-merges 3 identical operators into ★2 Elite")

	# Deploy with 4-way facing wheel
	_assert_true(sp.open_facing_wheel_for_bench(0, Vector2i(2, 2)), "Facing wheel opens on valid ground tile")
	_assert_true(sp.confirm_facing("left"), "Confirming facing deploys operator")

	# Combat phase spawns enemies & kills emit score_earned
	var earned := {"pts": 0, "cash": 0, "energy": 0.0}
	sp.score_earned.connect(func(p: int, c: int, e: float):
		earned["pts"] += p
		earned["cash"] += c
		earned["energy"] += e
	)
	sp.start_wave_combat()
	for _i in range(200):
		sp.step_game(0.05)
	_assert_true(int(sp.get_debug_state()["kills"]) > 0 and int(earned["pts"]) > 0, "Stronghold combat kills enemies and awards Cablefield score/cash/energy")

	# Boss Key & blackout handling
	sp.set_hidden(true)
	_assert_true(sp.is_hidden, "Stronghold supports Boss Key fake calculus slide")
	sp.set_hidden(false)
	sp.sync_environment(false, 0.0, 50.0, 0.0)
	_assert_true(not sp.is_powered, "Stronghold pauses cleanly on blackout")
	sp.free()

	# Classroom3D WASD over-the-shoulder look clamping (±148°)
	var c3d := Classroom3D.new()
	c3d.set_view_mode("desk_laptop")
	c3d.set_look_offsets(999.0, -999.0)
	_assert_true(c3d.look_yaw_deg <= 148.01 and c3d.look_yaw_deg >= 140.0 and c3d.look_pitch_deg >= -42.0, "Classroom3D supports ±148 deg over-the-shoulder rear look")
	c3d.set_view_mode("tactical")
	c3d.apply_wasd_step(10.0, true, false, false, true)
	_assert_true(c3d.tac_pan_xz.x <= 2.401 and c3d.tac_pan_xz.y >= -2.201, "Classroom3D clamps tactical WASD pan cleanly")
	c3d.free()


func _test_10_macos_desktop_and_3d_devices() -> void:
	var mac := MacOSDesktop.new()
	_assert_true(mac.is_safari_front(), "MacOSDesktop opens with Safari active")
	var sr: Rect2 = mac.get_safari_viewport_norm_rect()
	_assert_true(sr.size.x > 0.7 and sr.size.y > 0.5, "Safari normalized viewport rect is valid")

	for app_id: String in ["finder", "monitor", "terminal", "settings", "safari"]:
		mac.set_active_app(app_id)
		_assert_true(mac.active_app == app_id, "MacOSDesktop switches cleanly to %s" % app_id)

	mac.set_boss_key(true)
	_assert_true(mac.boss_key_active and mac.active_app == "keynote" and not mac.is_safari_front(), "Boss Key [H] switches macOS to Keynote and hides Safari")
	mac.set_boss_key(false)
	_assert_true(not mac.boss_key_active and mac.is_safari_front(), "Disabling Boss Key restores Safari")

	mac.sync_telemetry(false, 0.0, 35.0, 50.0, 0.0, 0.0, 15.0, {}, 0.016)
	_assert_true(not mac.is_powered and not mac.is_safari_front(), "Power blackout switches macOS to low-battery screen")
	mac.set_multiplayer_info("192.168.1.10:3000", "联机房间 #AB12 · 2 人就绪", true)
	_assert_true(mac.safari_display_url == "192.168.1.10:3000" and mac.coop_in_room, "MacOSDesktop updates Safari multiplayer URL and co-op badge")
	mac.free()

	var sp_srv_abs: String = ProjectSettings.globalize_path("res://vendor/stronghold-protocol/server/index.js")
	var sp_pixi_abs: String = ProjectSettings.globalize_path("res://vendor/stronghold-protocol/public/vendor/pixi.min.js")
	var sp_ws_abs: String = ProjectSettings.globalize_path("res://vendor/stronghold-protocol/node_modules/ws/package.json")
	_assert_true(FileAccess.file_exists(sp_srv_abs) and FileAccess.file_exists(sp_pixi_abs) and FileAccess.file_exists(sp_ws_abs), "Integrated Stronghold Protocol v0.4.2 runtime exists under vendor/")

	var c3d := Classroom3D.new()
	c3d.set_view_mode("desk")
	c3d.set_look_offsets(0.0, 0.0)
	_assert_true(c3d.is_laptop_facing_camera(), "3D MacBook faces camera when looking forward at desk")
	c3d.set_look_offsets(3.5, 0.0)
	_assert_true(not c3d.is_laptop_facing_camera(), "3D MacBook immediately hides 2D WebView on head turn (>=1.2 deg) to keep 3D alignment")
	c3d.set_view_mode("drawer")
	_assert_true(not c3d.is_laptop_facing_camera(), "Drawer view disables laptop WebView overlay")
	c3d.free()

	# Teacher multi-state tactical AI & rear-flanking tests
	var tf := TeacherAISim.new()
	tf.configure(RoundDefs.get_round(0), {"privacy_screen": 2})
	var reached_behind: bool = false
	var seen_states: Dictionary = {}
	for _k in range(320):
		var r: Dictionary = tf.step(0.1, "laptop", true, true, RoundController.PLAYER_DESK_XZ)
		seen_states[String(r.get("behavior_state", ""))] = true
		if bool(r.get("flanking_behind", false)):
			reached_behind = true
	_assert_true(reached_behind, "Teacher walks down aisle to flank behind player chair")
	_assert_true(seen_states.size() >= 3, "Teacher switches between multiple tactical states instead of looping in circles")

	# Overclock hit triggers knockback, hit flash, stun state, and VFX sequence
	var pre_pos: Vector2 = tf.pos_xz
	var pre_seq: int = tf.attack_event_seq
	tf.take_damage(38.0, RoundController.PLAYER_DESK_XZ)
	_assert_true(tf.attack_event_seq == pre_seq + 1 and tf.hit_flash_timer > 0.3 and tf.behavior_state == "STUNNED" and tf.pos_xz.distance_to(pre_pos) > 0.15, "Overclock attack triggers knockback, hit flash, stun state, and VFX event")

	# Rear flanking bypasses side privacy screen (higher suspicion rate than frontal detection)
	tf.stun_timer = 0.0
	tf.behavior_state = "REAR_FLANK"
	tf.pos_xz = Vector2(0.0, 4.10)
	tf.yaw = PI # facing -Z straight at player desk (0.0, 2.86)
	tf.suspicion = 0.0
	tf.step(0.5, "laptop", false, true, RoundController.PLAYER_DESK_XZ)
	var rear_susp: float = tf.suspicion
	tf.pos_xz = Vector2(0.0, 1.50)
	tf.yaw = 0.0 # facing +Z from front
	tf.suspicion = 0.0
	tf.step(0.5, "laptop", false, true, RoundController.PLAYER_DESK_XZ)
	var front_susp: float = tf.suspicion
	_assert_true(rear_susp > front_susp * 1.5, "Rear flanking bypasses side privacy screen and escalates suspicion faster")

	# RoundController applies Phase 1+2 C++20 Wh & thermal snapshot cleanly
	var rc := RoundController.new()
	rc.start_campaign()
	rc.buy_device("air")
	rc.depart()
	rc.apply_phase2_telemetry(preload("res://tests/device_fixture.gd").frame({
		"ok": true,
		"engine": "phase1+phase2-cpp20",
		"laptop": {"model_name": "Aero 13", "capacity_wh": 52.6, "battery_wh": 34.2, "battery_percent": 65.0, "consumption_w": 28.6, "external_supply_w": 58.6, "temperature_c": 66.5, "throttled": true, "performance": 78.0, "powered": true},
		"phone": {"capacity_wh": 14.0, "battery_wh": 9.1, "battery_percent": 65.0, "consumption_w": 8.0, "temperature_c": 30.0, "powered": true},
		"network": {"rtt_ms": 48.0, "loss_rate": 0.02}
	}))
	_assert_true(rc.phase2_bridge_live and absf(rc.device_sim.laptop_wh - 34.2) < 0.01 and rc.device_sim.laptop_throttled, "RoundController syncs real Phase 1+2 Wh, W, and thermal throttle telemetry")
