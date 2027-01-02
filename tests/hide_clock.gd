extends SceneTree

var failures := 0

func _initialize():
	call_deferred("run")

func check(ok, label):
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)

func key(code, echo=false):
	var e := InputEventKey.new()
	e.pressed = true
	e.echo = echo
	e.keycode = code
	return e

func run():
	var scene = load("res://presentation/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var c = scene.controller
	for fps in [15,30,60,144]:
		scene._on_start_campaign()
		scene.home_store.key(KEY_ENTER)
		scene.home_store.key(KEY_ENTER)
		var start = c.bell_remaining
		for i in fps:
			scene._advance_class(1.0 / fps)
		check(is_equal_approx(start-c.bell_remaining,1.0) and is_equal_approx(c.round_elapsed,1.0), "one second at %d FPS" % fps)
	scene._process(.20)
	check(is_equal_approx(c.round_elapsed,1.2), "200 ms hitch retained")
	c.open_shop()
	scene._advance_class(2.0)
	c.resume_from_shop()
	scene._advance_class(.05)
	check(is_equal_approx(c.round_elapsed,1.25), "shop time excluded")
	scene._advance_class(.012)
	c.restart_current_round()
	scene._advance_class(.006)
	check(c.round_elapsed==0.0, "restart drops previous fraction")
	c.bell_remaining = .05
	scene._advance_class(.2)
	check(c.bell_remaining==0.0 and is_equal_approx(c.round_elapsed,.05) and c.can_advance(), "no time beyond bell")
	scene._on_start_campaign()
	scene.home_store.key(KEY_ENTER)
	scene.home_store.key(KEY_ENTER)
	var a = load("res://presentation/round_devices.gd").new()
	root.add_child(a)
	a.set_process(true)
	a.game=scene
	scene.devices=a
	var s={"visibility":{"visible":true},"active_app":"notes","windows":{"notes":{"viewport_id":"note"}}}
	a.panels={"d1":{"data":s},"d2":{"data":s},"d3":{"data":s}}
	scene._set_camera_mode("laptop_focus")
	scene._unhandled_input(key(KEY_F))
	check(a.queue.size()==1 and a.queue[0][3].key=="f", "Notes owns typing")
	scene._unhandled_input(key(KEY_ESCAPE))
	scene._unhandled_input(key(KEY_F))
	check(scene.classroom_3d.view_mode=="desk", "Esc returns shortcuts to classroom")
	scene._set_camera_mode("laptop_focus")
	a.notes_blurred=false
	a.drag=["move"]
	scene._unhandled_input(key(KEY_A))
	scene._input(key(KEY_H))
	scene._input(key(KEY_H,true))
	check(c.device_sim.is_hidden and a.masked and not a.panels.d1.visible and a.queue.is_empty() and a.drag.is_empty(), "H masks immediately, cancels input and ignores repeat")
	s.active_app="blockfall"
	s.windows={"blockfall":{"viewport_id":"game"}}
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	scene._unhandled_input(click)
	scene._unhandled_input(key(KEY_SPACE))
	check(a.queue.is_empty(), "hidden device blocked")
	scene._input(key(KEY_H))
	scene._set_camera_mode("tactical")
	scene._unhandled_input(key(KEY_SPACE))
	check(a.queue.is_empty(), "tactical camera blocked while revealed")
	scene._set_camera_mode("laptop_focus")
	a.drag=["move"]
	click.pressed=false
	scene._input(click)
	check(a.drag.is_empty(), "release over GUI ends drag")
	scene.coop_modal_open=true
	click.button_index=MOUSE_BUTTON_RIGHT
	click.pressed=true
	scene._unhandled_input(click)
	check(not scene.right_dragging, "modal blocks camera drag")
	scene._unhandled_input(key(KEY_SPACE))
	check(a.queue.is_empty(), "modal blocks game")
	scene.coop_modal_open=false
	scene._unhandled_input(key(KEY_SPACE))
	check(a.queue.size()==1 and a.queue[0][3].key=="Fire", "focused game receives one drop")
	a.free()
	scene.free()
	quit(1 if failures else 0)
