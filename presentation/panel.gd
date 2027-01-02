extends Control

const MODEL="res://assets/models/gltf/ClassroomPanel.glb"
const CLOSE=Rect2(1096,18,150,46)
const DOOR=Rect2(36,18,168,46)
const WALL=[1,2,3,6]
var grid:PowerGridSim
var room:Classroom3D
var mount:Node3D
var door:Node3D
var handles=[]
var rockers=[]
var lamps=[]
var monitor
var dark=StandardMaterial3D.new()
var cam:Camera3D
var opened=false
var held=-1
var start_y=0.0
var displacement=0.0
var hover=-1
var font:Font
var epoch=-1
var knob_lights=[]

func setup(game):
	room=game.classroom_3d
	grid=game.controller.power_sim
	font=game.cjk_font
	size=Vector2(1280,800)
	visible=false
	mouse_filter=MOUSE_FILTER_STOP
	mount=Node3D.new()
	room.add_child(mount)
	mount.name="DistributionPanel"
	mount.position=Vector3(4.199,1.52,-2.2)
	mount.rotation.y=-PI/2
	var model=load(MODEL).instantiate()
	mount.add_child(model)
	door=model.find_child("Door",true,false)
	for i in 8:handles.append(model.find_child("Lever_%02d"%i,true,false))
	for pattern in ["Breaker*","Conduit_*"]:
		for node in room.find_children(pattern,"MeshInstance3D",true,false):node.hide()
	cam=Camera3D.new()
	mount.add_child(cam)
	cam.position=Vector3(.064,0,.49)
	cam.near=.012
	cam.fov=45
	cam.environment=room.get_node("WorldEnvironment").environment.duplicate()
	cam.environment.tonemap_exposure=.39
	dark.albedo_color=Color("343937")
	var ivory=StandardMaterial3D.new()
	ivory.albedo_color=Color("eae8df")
	var on=StandardMaterial3D.new()
	on.albedo_color=Color("63dc92")
	on.emission_enabled=true
	on.emission=Color("38ad63")
	room._add_box_child(mount,"WallPlate",Vector3(.245,0,.005),Vector3(.123,.086,.01),ivory)
	for i in 4:
		var x=.2045+.027*i
		room._add_box_child(mount,"Socket",Vector3(x,0,.0105),Vector3(.027,.062,.002),dark)
		var k=room._add_box_child(mount,"Rocker",Vector3(x,0,.014),Vector3(.0258,.060,.006),ivory)
		rockers.append(k)
		knob_lights.append(room._add_box_child(k,"Indicator",Vector3(0,.021,.0032),Vector3(.008,.002,.0005),on))
		var label=Label3D.new()
		label.font=font
		label.text=grid.LABELS[WALL[i]]
		label.font_size=42
		label.pixel_size=.00016
		label.no_depth_test=true
		label.outline_size=0
		label.modulate=Color("20272c")
		label.position=Vector3(0,-.011,.0033)
		k.add_child(label)
	for lamp in room.find_children("LightDiffuser*","MeshInstance3D",true,false):
		lamps.append([lamp,1 if lamp.global_position.z<=0 else 2,lamp.material_override])
	monitor=room.find_child("MiniITX_Screen",true,false)
	if monitor:lamps.append([monitor,6,monitor.material_override])
	# Small wall wash for the cabinet; the room's daylight remains independent.
	var fill=OmniLight3D.new()
	cam.add_child(fill)
	fill.position=Vector3(-.18,.19,-.12)
	fill.omni_range=.86
	fill.light_energy=.025
	fill.visible=false

func focus(value):
	visible=value
	held=-1
	hover=-1
	opened=false
	if visible:cam.make_current()
	else:room.camera.make_current()
	cam.get_child(0).visible=value
	queue_redraw()

func sync(dt,ctrl):
	if epoch!=ctrl.round_epoch or ctrl.state!=RoundController.State.PLAYING:
		if visible:focus(false)
		epoch=ctrl.round_epoch
	door.rotation.x=move_toward(door.rotation.x,-1.80 if opened else 0.0,dt*6.0)
	for i in 8:
		var target=-.56 if grid.lever_up(i) else .56
		if held==i:target=clampf(target+displacement*.04,-.56,.56)
		handles[i].rotation.x=move_toward(handles[i].rotation.x,target,dt*11)
	for i in 4:
		rockers[i].rotation.x=-.066 if grid.switches[i] else .066
		knob_lights[i].visible=grid.output(WALL[i])
	for pair in lamps:
		pair[0].material_override=pair[2] if grid.output(pair[1]) else dark
	if visible:queue_redraw()

func pick(p):
	if CLOSE.has_point(p):return 20
	if DOOR.has_point(p):return 21
	var local=mount.to_local(cam.project_position(p,.475))*1000
	if abs(local.x)<137 and abs(local.y)<76 and not opened:return 21
	if abs(local.x)<137 and local.y>65 and opened:return 21
	if abs(local.y)<34 and local.x>=191 and local.x<299:return 10+floori((local.x-191)/27)
	if opened and door.rotation.x < -1.5 and abs(local.y-2)<26 and abs(local.x)<108:
		for i in 8:
			if abs(local.x-handles[i].position.x*1000)<(18 if i in [0,5,6,7] else 9):return i
	return -1

func handle(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_B,KEY_ESCAPE:focus(false)
			KEY_SPACE:opened=not opened
			KEY_L:grid.toggle_lights()
			KEY_R:grid.try_reset_breaker()
		held=-1
	if e is InputEventMouse:
		hover=pick(e.position)
		mouse_default_cursor_shape=CURSOR_POINTING_HAND if hover>=0 else CURSOR_ARROW
		if held>=0:displacement=e.position.y-start_y
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				held=hover
				start_y=e.position.y
				displacement=0
			else:
				if held>=0 and held<8 and opened:
					if abs(displacement)>8:grid.set_lever(held,displacement<0)
					elif hover==held:grid.set_lever(held,not grid.lever_up(held))
				elif held==hover:
					if held==20:focus(false)
					elif held==21:opened=not opened
					elif held>=10 and held<14:grid.switches[held-10]=not grid.switches[held-10]
				if held>=0 and held<8 and OS.get_cmdline_user_args().has("--fixed-line"):
					print("panel lever ",held," up=",grid.lever_up(held)," supply=",grid.power_supplied)
				held=-1
		queue_redraw()

func _draw():
	var ink=Color("11181c")
	var lime=Color("d6ff36")
	for rect in [CLOSE,DOOR,Rect2(36,715,1210,63)]:draw_rect(rect,ink)
	draw_string(font,Vector2(55,48),"空格    关盖" if opened else "空格    开盖",0,-1,19,lime)
	draw_string(font,Vector2(1115,48),"Esc    返回",0,-1,19)
	var status="点击开盖，向上合闸，向下分闸" if not opened else "点击或上下拖动拨杆"
	if hover>=0 and hover<8:status="%s   %s   %.0f W   %.2f A"%[grid.LABELS[hover],"合" if grid.lever_up(hover) else "分",grid.watts[hover],grid.amps[hover]]
	if grid.tripped:status=grid.trip_reason+("   %.1f s"%grid.reset_cooldown if grid.reset_cooldown>0 else "   R 复位")
	elif grid.relay_open:status="电压保护断开   %.1f s"%grid.recovery
	elif grid.voltage_fault!="":status=grid.voltage_fault
	draw_string(font,Vector2(58,754),"进线 %.1f V     母线 %.1f V     %.2f A"%[grid.incoming_v,grid.bus_v,grid.current_amps],0,-1,19,lime)
	draw_string(font,Vector2(535,754),status,0,-1,19,Color("ff9467") if grid.tripped or grid.relay_open or grid.voltage_fault!="" else Color.WHITE)
	draw_string(font,Vector2(996,754),"L   开关教室照明",0,-1,18)
