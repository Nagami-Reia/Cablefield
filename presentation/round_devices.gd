extends Node

var bindings = preload("res://systems/DeviceOS/Desk/bindings.gd").new()
var game
var fitted_model := ""
var tcp := StreamPeerTCP.new()
var panels = {}
var active = "d1"
var tablet = false
var enabled = true
var queue = []
var drag = []
var notes_blurred := false
var masked := false

func cancel_input():
	if panels.has("d1") and panels.d1.get("mac"):
		panels.d1.mac.popover=""
		panels.d1.mac.hover=Vector2(-1,-1)
	drag.clear()
	queue.clear()

func set_masked(value: bool):
	masked = value
	notes_blurred = true
	cancel_input()
	refresh()

var pending = false
var sent_epoch := -1
var local_epoch := -1
var deadline_ms := 0
var sent_steps := 0
var incoming := PackedByteArray()

func setup(owner_game, port):
	game = owner_game
	local_epoch = game.controller.round_epoch
	deadline_ms = Time.get_ticks_msec()+5000
	for id in ["d1","d2","d3"]:
		var panel = load("res://systems/DeviceOS/Desk/screen.gd").new()
		panels[id] = panel
		var vp = game.phone_viewport if id=="d3" else game.macos_viewport
		vp.add_child(panel)
		panel.z_index = 100
	tcp.connect_to_host("127.0.0.1",port)

func refresh():
	game.controller.device_sim.tablet_selected = tablet and enabled
	for id in panels:
		var ui = panels[id]
		ui.visible = enabled and !masked and (id=="d3" or (id=="d2")==tablet)
	game.macos_desktop.visible = !enabled and !masked
	game.phone_game.visible = !enabled and !masked

func _exit_tree():
	# Closing a Windows socket with an unread reply resets the host connection.
	var deadline := Time.get_ticks_msec() + 500
	while pending and Time.get_ticks_msec() < deadline:
		tcp.poll()
		if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		var count := tcp.get_available_bytes()
		if count == 0:
			OS.delay_msec(2)
			continue
		var reply := tcp.get_data(count)
		if reply[0] != OK:
			break
		if reply[1].has(10):
			pending = false
	tcp.disconnect_from_host()

func _process(_dt):
	var ctrl = game.controller
	if local_epoch != ctrl.round_epoch:
		local_epoch = ctrl.round_epoch
		queue.clear()
		drag.clear()
		sent_steps = 0
		tablet = false
		masked = ctrl.device_sim.is_hidden
		notes_blurred = false
		for ui in panels.values():
			ui.data = {}
			ui.hits.clear()
			ui.queue_redraw()
		refresh()
	tcp.poll()
	if tcp.get_status()!=StreamPeerTCP.STATUS_CONNECTED or (pending and Time.get_ticks_msec()>deadline_ms):
		if tcp.get_status()!=StreamPeerTCP.STATUS_CONNECTING or Time.get_ticks_msec()>deadline_ms:
			push_warning("Device host unavailable, using local simulation")
			ctrl.release_telemetry()
			tcp.disconnect_from_host()
			enabled=false
			refresh()
			set_process(false)
		return
	var n=tcp.get_available_bytes()
	if n:
		incoming.append_array(tcp.get_data(n)[1])
		if incoming[-1]==10:
			var reply=JSON.parse_string(incoming.get_string_from_utf8())
			incoming.clear()
			pending=false
			if sent_epoch!=local_epoch:return
			if not bindings.valid(reply,true,ctrl.device_sim.snapshots) or reply[0].sim_time_us < ctrl.last_sample_us or (not ctrl.laptop_id.is_empty() and reply.any(func(row): return row.instance_id=="d1" and row.model_id!=ctrl.laptop_id)):
				push_error("Rejected mismatched classroom devices")
				cancel_input()
				tcp.disconnect_from_host()
				return
			for s in reply:
				var ui=panels[s.instance_id]
				if s.instance_id=="d1" and s.has("desktop") and s.model_id!=fitted_model:
					game.classroom_3d.fit_macbook(s.desktop)
					fitted_model=s.model_id
				ui.scale=Vector2(ui.get_viewport().size)/Vector2(s["size"][0],s["size"][1])
				ui.receive(s)
			refresh()
			var lap=panels.d1.data
			game.controller.apply_phase2_telemetry({"ok":true,"epoch":sent_epoch,"engine":"DeviceOS","laptop":lap,"phone":panels.d3.data,"tablet":panels.d2.data})
	if ctrl.state==RoundController.State.HOME or ctrl.laptop_id.is_empty():return
	var due := floori(ctrl.round_elapsed * 20.0 + 0.000001) - sent_steps
	if !pending and (due>0 or queue.size() or panels.d1.data.is_empty()):
		var steps := mini(due, 5)
		sent_steps += steps
		sent_epoch=local_epoch
		deadline_ms=Time.get_ticks_msec()+3000
		var focus_ids = {"laptop":"d1", "tablet":"d2", "phone":"d3"}
		var packet={
			"model":ctrl.laptop_id,"profile":ctrl.wifi_sim.link_profile(), "round":sent_epoch, "upgrades":ctrl.upgrades,
			"focus":focus_ids[ctrl.device_sim.focused_device()], "steps":steps, "actions":queue,
			"hide":ctrl.device_sim.is_hidden, "supply":ctrl.power_sim.power_supplied
		}
		tcp.put_data((JSON.stringify(packet)+"\n").to_utf8_buffer())
		pending=true
		queue=[]

func send(op,app="",arg=null):
	queue.append([active,op,app,arg])

func keypress(key):
	var s=panels[active].data
	if s.is_empty() or !s.visibility.visible or !s.active_app:return
	send("input",s.active_app,{"instance":s.windows[s.active_app].viewport_id,"key":key})

func typing():
	if notes_blurred or masked or !enabled or !is_processing():return false
	var mode=game.classroom_3d.view_mode
	var id="d3" if mode=="drawer" else ("d2" if tablet else "d1")
	var s=panels[id].data
	return mode in ["drawer","laptop_focus"] and !s.is_empty() and s.visibility.visible and s.active_app=="notes"

func handle(e):
	if masked or !is_processing() or panels.d1.data.is_empty():return false
	var room=game.classroom_3d
	if room.view_mode=="tactical":
		drag.clear()
		return false
	if e is InputEventKey and e.pressed:
		if e.keycode==KEY_H:return false
		if enabled and not tablet and panels.d1.get("mac") and panels.d1.mac.popover!="":
			if e.keycode==KEY_ESCAPE: panels.d1.mac.popover=""
			return true
		if e.keycode==KEY_ESCAPE and typing():
			notes_blurred=true
			return true
		if !typing() and e.keycode in [KEY_O,KEY_T]:
			if e.echo:return true
			if e.keycode==KEY_O:enabled=!enabled
			else:
				enabled=true
				tablet=!tablet
				game._set_camera_mode("laptop_focus")
			drag=[]
			refresh()
			return true
		if !enabled:return false
		active="d3" if room.view_mode=="drawer" else ("d2" if tablet else "d1")
		var s=panels[active].data
		if s.is_empty() or !s.visibility.visible:return false
		if typing():
			if e.keycode in [KEY_ENTER,KEY_BACKSPACE]:keypress("Enter" if e.keycode==KEY_ENTER else "Backspace")
			elif e.keycode>=KEY_A and e.keycode<=KEY_Z:keypress(String.chr(e.keycode).to_lower())
			elif e.keycode==KEY_SPACE:keypress(" ")
			return true
		if s.active_app=="notes":return false
		var keys={KEY_LEFT:"Left",KEY_UP:"Up",KEY_DOWN:"Down",KEY_RIGHT:"Right",KEY_SPACE:"Fire",KEY_Z:"Z",KEY_ENTER:"Fire"}
		if s.active_app=="blockfall" and e.keycode==KEY_C:
			keypress("C")
			return true
		if keys.has(e.keycode):
			keypress(keys[e.keycode])
			return true
	if !enabled or !(e is InputEventMouse):return false
	if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return false
	if e is InputEventMouseButton and !e.pressed:
		drag=[]
		return false
	if e is InputEventMouseMotion and !drag.size() and (tablet or room.view_mode=="drawer" or not panels.d1.mac):return false
	var phone=room.view_mode=="drawer"
	var uv=room.raycast_phone_screen(e.position) if phone else room.raycast_laptop_screen(e.position)
	if uv.x<0:
		if panels.d1.mac: panels.d1.mac.hover=Vector2(-1,-1)
		return false
	active="d3" if phone else ("d2" if tablet else "d1")
	var ui=panels[active]
	if ui.data.is_empty() or !ui.data.visibility.visible:return true
	var at=uv*Vector2(ui.w,ui.h)
	if e is InputEventMouseMotion:
		if ui.mac: ui.mac.hover=at
		if drag.is_empty():return false
		if drag[4]!=active:return true
		var delta=at-drag[2]
		if drag[0]=="divider":
			send("divider",drag[1],(at.y-42)/(ui.h-104) if ui.h>ui.w else at.x/ui.w)
		elif drag[0]=="focus":
			if drag[1]=="snake" and delta.length()>24:
				keypress(("Left" if delta.x<0 else "Right") if abs(delta.x)>abs(delta.y) else ("Up" if delta.y<0 else "Down"))
				drag=[]
		else:
			var r=drag[3].duplicate()
			var idx=0 if drag[0]=="move" else 2
			r[idx]+=delta.x
			r[idx+1]+=delta.y
			send("rect",drag[1],r)
		return true
	var hit=ui.pick(at)
	if ui.mac:
		if hit.size() and hit[1]=="menu":
			ui.mac.popover="" if ui.mac.popover==hit[2] else hit[2]
			ui.queue_redraw()
			return true
		ui.mac.popover=""
	if hit.size():
		var op=hit[1]
		var app=hit[2]
		notes_blurred = app!="notes"
		var s=ui.data
		if op in ["move","resize","divider","focus","key"] and s.windows.has(app):
			if s.active_app!=app:send("focus",app)
			if op=="key":send("input",app,{"instance":s.windows[app].viewport_id,"key":hit[3]})
			else:drag=[op,app,at,s.windows[app].rect.duplicate(),active]
		else:send(op,app,hit[3])
	return true
