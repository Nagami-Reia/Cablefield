extends SceneTree

func _initialize():
	var device = DeviceSim.new()
	for awake in [false,true]:
		var payload = {"powered":awake,"battery_percent":80}
		device.apply_phase2_snapshot({"laptop":payload,"phone":payload},true)
		device.step(0.05,true)
		if device.laptop_powered!=awake or device.phone_powered!=awake:
			quit(1)
			return
	var adapter = load("res://presentation/round_devices.gd").new()
	root.add_child(adapter)
	adapter.set_process(true)
	adapter.game={"classroom_3d":{"view_mode":"laptop_focus"}}
	adapter.panels={"d1":{"data":{"visibility":{"visible":true},"active_app":"notes","windows":{"notes":{"viewport_id":"note"}}}}}
	for code in [KEY_I,KEY_O,KEY_T]:
		var key=InputEventKey.new()
		key.pressed=true
		key.keycode=code
		if !adapter.handle(key) or adapter.queue.back()[3].key!=String.chr(code).to_lower():
			quit(2)
			return
	adapter.free()
	print("PASS sleeping devices remain off, I/O/T reach notes")
	quit(0)
