extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var scene=load("res://presentation/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene._on_start_campaign()
	var ctrl=scene.controller
	var a=load("res://presentation/round_devices.gd").new()
	root.add_child(a)
	a.set_process(true)
	a.game=scene
	scene.devices=a
	var s={"visibility":{"visible":true},"active_app":"notes","windows":{"notes":{"viewport_id":"note"}}}
	a.panels={"d1":{"data":s}}
	scene._set_camera_mode("laptop_focus")
	for code in [KEY_H,KEY_F,KEY_O,KEY_T]:
		var key=InputEventKey.new()
		key.pressed=true
		key.keycode=code
		scene._unhandled_input(key)
	print("AUDIT notes H/F/O/T hidden=",ctrl.device_sim.is_hidden," mode=",scene.classroom_3d.view_mode," commands=",a.queue)
	if ctrl.device_sim.is_hidden:scene._toggle_emergency_hide()
	s.active_app="blockfall"
	s.windows={"blockfall":{"viewport_id":"game"}}
	scene._set_camera_mode("tactical")
	var k=InputEventKey.new()
	k.pressed=true
	k.keycode=KEY_SPACE
	scene._unhandled_input(k)
	print("AUDIT tactical Space commands=",a.queue)
	a.enabled=false
	var cash=ctrl.cash
	var score=ctrl.score
	for i in 45:scene._sync_3d_devices(.05)
	print("AUDIT legacy without WebView=",scene.webview==null," cash_delta=",ctrl.cash-cash," score_delta=",ctrl.score-score)
	var telemetry={"ok":true,"laptop":{"powered":false,"charging":false,"battery_percent":50,"consumption_w":0.0},"phone":{"powered":true}}
	ctrl.apply_phase2_telemetry(telemetry)
	print("AUDIT powered=",ctrl.device_sim.laptop_powered," inferred_charging=",ctrl.device_sim.is_laptop_charging(true))
	ctrl.restart_current_round()
	print("AUDIT restart ctrl_live=",ctrl.phase2_bridge_live," sim_live=",ctrl.device_sim.phase2_live)
	scene._process(.20)
	print("AUDIT after 200ms bell delta=",55.0-ctrl.bell_remaining)
	a.free()
	scene.free()
	quit()
