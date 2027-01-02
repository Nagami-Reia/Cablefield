extends SceneTree
var errors=0
func check(ok,msg):
	if not ok:
		errors+=1
		push_error(msg)
	else:print("PASS ",msg)
func _initialize():
	call_deferred("run")
func click(point,dy=0):
	for pressed in [true,false]:
		var e=InputEventMouseButton.new()
		e.pressed=pressed
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=point if pressed else point+Vector2(0,dy)
		root.push_input(e,true)
func key(code):
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	root.push_input(e,true)
func run():
	var game=load("res://presentation/main.tscn").instantiate()
	root.add_child(game)
	game._on_start_campaign()
	game.home_store.key(KEY_ENTER)
	game.home_store.key(KEY_ENTER)
	await process_frame
	game.set_process(false)
	var c=game.controller
	var grid=c.power_sim
	var ui=game.panel_view
	key(KEY_B)
	check(ui.visible and ui.cam.current and not ui.opened,"inspect")
	var pos=ui.cam.unproject_position(ui.handles[5].global_position)
	click(pos)
	ui.sync(.4,c)
	check(ui.opened and grid.power_supplied,"cover blocks switches")
	for i in 8:
		var p=ui.cam.unproject_position(ui.handles[i].global_position)
		check(ui.pick(p)==i,"handle "+str(i))
	click(pos,32)
	ui.sync(.2,c)
	check(not grid.power_supplied and grid.strip_connected and grid.output(1) and grid.output(6) and ui.handles[5].rotation.x>0,"drag down isolates outlets")
	click(pos,-30)
	check(grid.power_supplied,"drag up")
	click(ui.cam.unproject_position(ui.rockers[3].global_position))
	ui.sync(.1,c)
	check(not grid.output(6) and ui.monitor.material_override==ui.dark and grid.power_supplied,"media rocker")
	key(KEY_L)
	check(not grid.output(1) and not grid.output(2) and not grid.output(3),"group light off")
	key(KEY_L)
	grid.set_lever(1,false)
	check(not grid.output(1) and grid.output(2),"independent lighting")
	grid.set_lever(0,false)
	grid.advance(.1,50)
	check(grid.current_amps==0 and grid.bus_v==0 and not grid.tripped,"manual off")
	key(KEY_H)
	check(c.device_sim.is_hidden,"global hide remains available during inspection")
	key(KEY_ESCAPE)
	check(not ui.visible and ui.room.camera.current,"return")
	grid.configure({}, {})
	grid.advance(.01,0)
	check(is_equal_approx(grid.current_amps,408.0/(220*.95)),"AC metering")
	grid.source_v=238
	grid.advance(1,0)
	check(grid.warning and not grid.relay_open,"quality warning only")
	grid.source_v=160
	grid.advance(.1,0)
	check(not grid.relay_open,"short dip filtered")
	grid.advance(.11,0)
	check(grid.relay_open and not grid.power_supplied and not grid.tripped,"undervoltage relay")
	grid.source_v=220
	grid.advance(29,0)
	check(grid.relay_open,"recovery wait")
	grid.advance(1.1,0)
	check(grid.power_supplied,"automatic recovery")
	grid.source_v=275
	grid.advance(.25,0)
	check(grid.relay_open,"overvoltage relay")
	grid.configure({"branch_fault_chance":1.0},{})
	for i in 65:grid.advance(1.0/60,0)
	check(grid.trip_index==5 and grid.live(1) and not grid.power_supplied,"fault selective trip")
	grid.branch_fault_chance=0
	grid.advance(5,0)
	check(grid.set_lever(5,true) and grid.power_supplied,"branch reset")
	grid.breaker_cap_amps=1
	grid.extra_w[5]=1500
	grid.advance(.05,0)
	check(grid.trip_index==0 and not grid.output(1) and grid.bus_v==0,"main trip")
	game.free()
	quit(errors)
