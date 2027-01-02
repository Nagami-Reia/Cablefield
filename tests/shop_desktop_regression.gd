extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS ", label)

func press(scene: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	scene._unhandled_input(event)
	scene._sync_all_ui(0.0)

func wallet(ctrl: RoundController) -> Array:
	return [ctrl.score, ctrl.cash, ctrl.skill_energy]

func _run() -> void:
	var scene = load("res://presentation/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var ctrl: RoundController = scene.controller
	ctrl.next_round()
	check(ctrl.state == RoundController.State.TITLE, "no advance from title")
	scene._on_start_campaign()
	scene.home_store.key(KEY_ENTER)
	scene.home_store.key(KEY_ENTER)
	ctrl.bell_remaining = 23.5
	ctrl.teacher_sim.hp = 41.0
	for i in 4:
		press(scene, KEY_P)
		check(scene.shop_modal.visible and scene.btn_shop_next.text == "返回课堂", "mid-class shop offers resume")
		ctrl.next_round()
		check(ctrl.state == RoundController.State.PREP_SHOP, "direct advance rejected during shop")
		scene.btn_shop_next.pressed.emit()
		scene.btn_shop_next.pressed.emit()
		ctrl.next_round()
	check(ctrl.state == RoundController.State.PLAYING and ctrl.current_round_index == 0 and ctrl.score == 0, "four shop loops cannot skip class")
	check(ctrl.bell_remaining == 23.5 and ctrl.teacher_sim.hp == 41.0, "resume preserves time and teacher HP")
	for code in [KEY_P, KEY_ESCAPE]:
		press(scene, KEY_P)
		press(scene, code)
		check(ctrl.state == RoundController.State.PLAYING, "keyboard resume")
	var initial := wallet(ctrl)
	check(scene.webview == null and scene.macos_desktop.is_safari_front(), "offline desktop in foreground")
	for i in 200:
		scene._sync_3d_devices(.05)
	check(wallet(ctrl) == initial, "ten seconds idle grant no points, cash or energy")
	var status := {"inMatch":true, "route":"game", "roundTag":"R1"}
	scene._handle_stronghold_state_update(status)
	check(wallet(ctrl) == initial, "no rewards from stale state without WebView")
	scene.webview = Control.new()
	scene.add_child(scene.webview)
	scene.last_web_visible = true
	scene._handle_stronghold_state_update({"route":"lobby"})
	scene._handle_stronghold_state_update(status)
	scene._handle_stronghold_state_update(status)
	check(wallet(ctrl) == [45, initial[1]+10, 64.0], "one match entry reward despite repeated updates")
	status.roundTag = "R2"
	scene._handle_stronghold_state_update(status)
	scene._handle_stronghold_state_update(status)
	check(wallet(ctrl) == [80, initial[1]+18, 76.0], "one wave reward despite repeated updates")
	scene.last_web_visible = false
	status.roundTag = "R3"
	scene._handle_stronghold_state_update(status)
	check(wallet(ctrl) == [80, initial[1]+18, 76.0], "hidden desktop grants nothing")
	scene.webview.free()
	scene.webview = null
	scene._on_start_campaign()
	scene.home_store.key(KEY_ENTER)
	scene.home_store.key(KEY_ENTER)
	for i in 4:
		ctrl.next_round()
		check(ctrl.current_round_index == i and ctrl.state == RoundController.State.PLAYING, "no advance before settlement")
		ctrl.bell_remaining = .01
		ctrl.step(.02)
		if i < 3:
			scene.btn_result_shop.pressed.emit()
			check(ctrl.can_advance(), "settled shop permits advance")
			if i == 0:
				check(ctrl.buy_upgrade("power_bank"), "settled shop purchase")
			scene.btn_shop_next.pressed.emit()
			scene.btn_shop_next.pressed.emit()
	check(ctrl.state == RoundController.State.CAMPAIGN_VICTORY and ctrl.score == 1000, "four legitimate clears win once")
	scene.free()
	quit(1 if failures else 0)
