extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var scene=load("res://presentation/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene._on_start_campaign()
	var ctrl=scene.controller
	for i in 4:
		var key=InputEventKey.new()
		key.pressed=true
		key.keycode=KEY_P
		scene._unhandled_input(key)
		scene._sync_all_ui(.016)
		if !scene.shop_modal.visible:break
		scene.btn_shop_next.pressed.emit()
	print("SHOP_P_SKIP state=",RoundController.State.keys()[ctrl.state]," score=",ctrl.score," win_reason=",ctrl.last_win_mode)
	scene._on_start_campaign()
	var before=ctrl.cash
	for i in 45:scene._sync_3d_devices(.05)
	print("NO_WEBVIEW cash_delta=",ctrl.cash-before," score=",ctrl.score)
	ctrl.apply_phase2_telemetry({"ok":true,"laptop":{"battery_percent":50,"charging":false,"powered":false}})
	ctrl.step(.05)
	print("SLEEP powered=",ctrl.device_sim.laptop_powered," inferred_charging=",ctrl.device_sim.is_laptop_charging(true))
	ctrl.restart_current_round()
	print("RESET ctrl_live=",ctrl.phase2_bridge_live," sim_live=",ctrl.device_sim.phase2_live)
	var start=ctrl.bell_remaining
	scene._process(.20)
	print("CLOCK after 200ms bell delta=",start-ctrl.bell_remaining)
	scene.free()
	quit()
