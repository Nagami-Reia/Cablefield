extends Node3D
const Screen=preload("res://screen.gd")
var tcp=StreamPeerTCP.new()
var cam=Camera3D.new()
var bindings = preload("res://bindings.gd").new()
var screens={}
var ids=["d1","d2","d3"]
var active="d1"
var focus=""
var drag=[]
var queue=[]
var pending=false
var incoming=""
var acc=0.0
var hud=Label.new()
var message=""
var cap=""
var frames=[]
var ready_data=false
var rig=preload("res://rig.gd").new()
var notebook
var angles=0.0
var orbit=false
var clock=0.0
var start_usec=0
func _ready():
	var args=OS.get_cmdline_user_args()
	if args.size()>1:cap=args[1]
	Engine.max_fps=90
	tcp.connect_to_host("127.0.0.1",int(args[0]))
	add_child(cam)
	add_child(rig)
	rig.camera=cam
	cam.fov=39
	cam.current=true
	var world=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("222837")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d4deff")
	env.ambient_light_energy=.47
	world.environment=env
	add_child(world)
	get_viewport().msaa_3d=Viewport.MSAA_4X
	var sun=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-52,-35,0)
	sun.light_energy=.78
	sun.shadow_enabled=true
	var rim=OmniLight3D.new()
	add_child(rim)
	rim.position=Vector3(3,3,-2)
	rim.light_color=Color("ffbb84")
	rim.light_energy=1.4
	rim.omni_range=7
	var kit=model("desk_workstation_kit",Vector3.ZERO,1.0)
	var table=kit.find_child("Hero_DeskTop",true,false)
	var groups={
		"HeroPowerStrip":[Vector3(.29,.75,3.06),Vector3(4.38,0,.58)],
		"HeroPowerBank":[Vector3(-.31,.75,3.14),Vector3(-3.59,.027,.24)],
		"HeroPowerBrick":[Vector3(.14,.75,2.86),Vector3(3.52,.027,.12)],
		"HeroNotebook":[Vector3(.15,.75,3.15),Vector3(-4.4,0,.46)],
		"HeroPen":[Vector3(.15,.75,3.15),Vector3(-4.4,0,.46)]
	}
	for m in kit.find_children("*","MeshInstance3D",true,false):
		m.hide()
		for prefix in groups:
			if m.name.begins_with(prefix):
				m.scale*=7.2
				m.position=(m.position-groups[prefix][0])*7.2+groups[prefix][1]
				m.show()
	table.position=Vector3(0,-.15,0)
	table.scale=Vector3(15,10,12)
	table.show()
	table.material_override=rig._make_oak_plank_material()
	table.material_override.albedo_color=Color("90877f")
	cube(self,Vector3(0,.01,.3),Vector3(7.94,.025,4.2),"29323b")
	model("WhiteCable",Vector3(2.42,.03,1.34),8.0)
	model("MagSafe3",Vector3(.88,.03,1.18),8.0)
	for id in ids:
		var vp=SubViewport.new()
		vp.disable_3d=true
		vp.size=Vector2i(640,420)
		vp.render_target_update_mode=SubViewport.UPDATE_ONCE
		add_child(vp)
		var ui=Screen.new()
		vp.add_child(ui)
		var mount=Node3D.new()
		add_child(mount)
		mount.rotation.x=-.19
		var panel=MeshInstance3D.new()
		panel.mesh=QuadMesh.new()
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture=vp.get_texture()
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
		panel.material_override=mat
		mount.add_child(panel)
		var body=cube(mount,Vector3(0,0,-.05),Vector3.ONE,"0d1219")
		var back=cube(mount,Vector3(0,0,-.086),Vector3.ONE,"686f78")
		screens[id]={"vp":vp,"ui":ui,"panel":panel,"mount":mount,"body":body,"back":back,"key":""}
	notebook=model("Notebook",Vector3(-1.68,.026,1.14),8.7)
	if notebook:
		notebook.find_child("Display_Hinge",true,false).rotation.x=-PI/2-.19
	else:
		rig._build_hero_macbook_3d()
		rig.hero_macbook_3d.position=Vector3(-1.68,.026,1.07)
		rig.hero_macbook_3d.scale=Vector3.ONE*8.95
	rig._build_drawer_phone_3d()
	rig.drawer_phone_3d.reparent(screens.d3.mount,false)
	rig.drawer_phone_3d.transform=Transform3D.IDENTITY
	rig.drawer_phone_3d.scale=Vector3(7.6,8.05,7.6)
	for x in [1.08,2.7]:
		cube(self,Vector3(x,.065,.06),Vector3(.82,.08,.75),"646971")
		cube(self,Vector3(x,.38,-.16),Vector3(.34,.72,.16),"656d78")
	var overlay=CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(hud)
	hud.position=Vector2(24,856)
	hud.add_theme_font_size_override("font_size",16)
	hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_y",2)
	camera_pose()
	if cap!="":capture()
func model(file,p,k):
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var path=ProjectSettings.globalize_path("res://").path_join(("../../../assets/models/gltf/" if file=="desk_workstation_kit" else "../Models/")+file+".glb").simplify_path()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(path),"",state)!=OK:return null
	var root=doc.generate_scene(state)
	add_child(root)
	root.position=p
	root.scale=Vector3.ONE*k
	return root
func cube(parent,p,dimensions,color):
	var m=MeshInstance3D.new()
	m.mesh=BoxMesh.new()
	m.mesh.size=dimensions
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.roughness=.65
	m.material_override=mat
	parent.add_child(m)
	m.position=p
	return m
func sync(s):
	var id=s.instance_id
	var item=screens[id]
	var key=str(s["size"])
	item.mount.visible=s.visibility.visible or s.power_state!="awake"
	if id=="d1" and notebook:notebook.visible=item.mount.visible
	if id=="d1" and !notebook:rig.hero_macbook_3d.visible=item.mount.visible
	if item.key!=key:
		item.key=key
		var logical=Vector2(s["size"][0],s["size"][1])
		var ratio=logical.x/logical.y
		var width=3.0 if s.kind=="Laptop" else (.75 if s.kind=="Smartphone" else (1.36 if ratio<1 else 2.04))
		var dims=Vector2(width,width/ratio)
		var px=Vector2(s.pixels[0],s.pixels[1])
		if (px.x>px.y)!=(ratio>1):px=Vector2(px.y,px.x)
		item.vp.size=Vector2i(px)
		item.ui.scale=px/logical
		item.panel.mesh.size=dims
		item.body.mesh.size=Vector3(width+.095,dims.y+.095,.095)
		item.back.mesh.size=Vector3(width+.12,dims.y+.12,.04)
		var index=ids.find(id)
		item.mount.position=Vector3([-1.68,1.08,2.7][index],dims.y*.5+[.18,.29,.18][index],.05)
		if id=="d1":
			item.body.hide()
			item.back.hide()
			if notebook:
				var hinge=notebook.find_child("Display_Hinge",true,false)
				item.mount.position=hinge.to_global(Vector3(0,.00075,.1303))
			else:
				item.mount.position=rig.hero_macbook_3d.get_node("LidPivot").to_global(Vector3(0,.117,.002))
		camera_pose()
	item.ui.receive(s)
	item.panel.material_override.albedo_color=Color.WHITE*(.5+s.visibility.brightness*.67)
	item.vp.render_target_update_mode=SubViewport.UPDATE_ONCE
func camera_pose():
	var target=Vector3(-.08,.91,.45)
	var from=Vector3(sin(angles)*6,4.14,7.08*cos(angles))
	if focus!="":
		var mount=screens[focus].mount
		var dims=screens[focus].panel.mesh.size
		var dist=max(dims.y,dims.x/1.6)*1.65
		target=mount.position
		from=target+mount.global_basis.z*dist
	cam.position=from
	cam.look_at(target,Vector3.UP)
func uv(id,p,outside=false):
	var panel=screens[id].panel
	if !panel.is_visible_in_tree():return null
	if !outside:
		var mapped=rig._raycast_quad_uv(p,panel,panel.mesh.size.x,panel.mesh.size.y)
		return null if mapped.x<0 else mapped*Vector2(screens[id].ui.w,screens[id].ui.h)
	var inv=panel.global_transform.affine_inverse()
	var o=inv*cam.project_ray_origin(p)
	var dir=inv.basis*cam.project_ray_normal(p)
	if absf(dir.z)<.00001:return null
	var distance=-o.z/dir.z
	if distance<=0:return null
	var hit=o+distance*dir
	var v=Vector2(hit.x,-hit.y)/panel.mesh.size+Vector2(.5,.5)
	if !outside and !Rect2(0,0,1,1).has_point(v):return null
	return v*Vector2(screens[id].ui.w,screens[id].ui.h)
func send(op,app="",arg=null):
	queue.append([active,op,app,arg])
func keypress(key):
	var s=screens[active].ui.data
	if s.is_empty() or !s.visibility.visible or !s.active_app:return
	send("input",s.active_app,{"instance":s.windows[s.active_app].viewport_id,"key":key})
func down(p):
	drag=[]
	for id in ids:
		if focus!="" and id!=focus:continue
		var at=uv(id,p)
		if at==null:continue
		active=id
		var ui=screens[id].ui
		var s=ui.data
		if s.is_empty() or !s.visibility.visible:return
		var hit=ui.pick(at)
		if !hit.size():return
		var op=hit[1]
		var app=hit[2]
		if op in ["move","resize","divider","focus","key"] and s.windows.has(app):
			if s.active_app!=app:send("focus",app)
			if op=="key":
				send("input",app,{"instance":s.windows[app].viewport_id,"key":hit[3]})
			else:drag=[op,app,at,s.windows[app].rect.duplicate()]
		else:send(op,app,hit[3])
		return
func motion(p):
	if !drag.size():return
	var at=uv(active,p,true)
	if at==null:return
	var delta=at-drag[2]
	var r=drag[3].duplicate()
	if drag[0]=="divider":
		var ui=screens[active].ui
		send("divider",drag[1],(at.y-42)/(ui.h-104) if ui.h>ui.w else at.x/ui.w)
	elif drag[0]=="focus":
		if drag[1]=="snake" and delta.length()>24:
			keypress(("Left" if delta.x<0 else "Right") if abs(delta.x)>abs(delta.y) else ("Up" if delta.y<0 else "Down"))
			drag=[]
	else:
		var idx=0 if drag[0]=="move" else 2
		r[idx]+=delta.x
		r[idx+1]+=delta.y
		send("rect",drag[1],r)
func _notification(what):
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_WM_MOUSE_EXIT]:
		drag=[]
		orbit=false
func _input(e):
	if !ready_data:return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT:
		orbit=e.pressed and !drag.size() and focus==""
	elif e is InputEventMouseButton or e is InputEventScreenTouch:
		if e.pressed:down(e.position)
		else:drag=[]
	elif e is InputEventMouseMotion or e is InputEventScreenDrag:
		if orbit:
			angles=clamp(angles+e.relative.x*.002,-.37,.37)
			camera_pose()
		else:motion(e.position)
	elif e is InputEventKey and e.pressed:
		var s=screens[active].ui.data
		var code=e.keycode
		if code>=KEY_F1 and code<=KEY_F10:clock=0
		if code in [KEY_F1,KEY_F2,KEY_F3,KEY_ESCAPE]:
			drag=[]
			orbit=false
			if code==KEY_ESCAPE:focus=""
			else:
				active=ids[code-KEY_F1]
				focus=active
			camera_pose()
		elif code==KEY_F4:send("plug")
		elif code==KEY_F5:send("isp")
		elif code==KEY_F6:send("SetWireless","",{"enabled":!s.network_enabled})
		elif code==KEY_F7:send("Wake" if s.power_state=="sleep" else "Sleep")
		elif code==KEY_F8:send("PowerOn" if s.power_state=="off" else "PowerOff")
		elif code==KEY_F9:send("RevealDevice" if !s.visibility.visible else "HideDevice")
		elif code==KEY_F10:send("ap")
		elif s.active_app=="notes":
			if code==KEY_BACKSPACE:keypress("Backspace")
			elif code==KEY_ENTER:keypress("Enter")
			elif e.unicode>=32:keypress(String.chr(e.unicode))
		else:
			var keys={KEY_Z:"Z",KEY_C:"C",KEY_LEFT:"Left",KEY_UP:"Up",KEY_DOWN:"Down",KEY_RIGHT:"Right",KEY_SPACE:"Fire",KEY_R:"Restart",KEY_ENTER:"Fire"}
			if keys.has(code):keypress(keys[code])
func _process(dt):
	tcp.poll()
	if tcp.get_status()!=StreamPeerTCP.STATUS_CONNECTED:return
	clock+=dt
	hud.visible=clock<7.0 or cap!=""
	acc=minf(.25,acc+dt)
	if tcp.get_available_bytes():
		incoming+=tcp.get_utf8_string(tcp.get_available_bytes())
		if incoming.ends_with("\n"):
			var reply=JSON.parse_string(incoming)
			incoming=""
			pending=false
			if reply==null or not bindings.valid(reply.devices):
				push_error("Rejected invalid device bindings")
				get_tree().quit(1)
				return
			for s in reply.devices:sync(s)
			message=reply.error
			if !ready_data:start_usec=Time.get_ticks_usec()
			ready_data=true
	if !pending and (acc>=.05 or queue.size()):
		var steps=floori(acc/.05)
		acc-=steps*.05
		tcp.put_data((JSON.stringify({"steps":steps,"actions":queue})+"\n").to_utf8_buffer())
		pending=true
		queue=[]
	if ready_data:
		var s=screens[active].ui.data
		hud.text="F1–3   Focus     ESC   Desk     F4   Cable     F5   ISP     F6   Radio     F7   Sleep     F8   Power     F9   Hide      /      "+active+"    "+("CABLED" if s.attached else "UNPLUGGED")+"    "+s.network+"    "+message
		if cap!="":frames.append(dt*1000)
func shot(tag):
	await get_tree().create_timer(.39).timeout
	await RenderingServer.frame_post_draw
	var img=get_viewport().get_texture().get_image()
	img.save_png(cap+"/"+tag+".png")
func press(code):
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	_input(e)
func point(id,at):
	var panel=screens[id].panel
	var ui=screens[id].ui
	var norm=at/Vector2(ui.w,ui.h)-Vector2(.5,.5)
	var local=norm*panel.mesh.size
	return cam.unproject_position(panel.to_global(Vector3(local.x,-local.y,0)))
func tap(op,app=""):
	var ui=screens[active].ui
	for hit in ui.hits:
		if hit[1]==op and (app=="" or hit[2]==app):
			var at=hit[0].get_center()
			var p=point(active,at)
			assert(uv(active,p).distance_to(at)<.1)
			down(p)
			drag=[]
			await get_tree().create_timer(.18).timeout
			return
	print("MISSING ",op,app)
func capture():
	DirAccess.make_dir_recursive_absolute(cap)
	while !ready_data:await get_tree().process_frame
	var refs=[]
	for id in ids:
		refs.append(screens[id].vp.get_instance_id())
		for pt in [Vector2(45,76),Vector2(282,421)]:
			assert(uv(id,point(id,pt)).distance_to(pt)<.1)
	await shot("desk")
	await tap("open","star")
	press(KEY_F1)
	await get_tree().create_timer(.2).timeout
	var corner=Vector2(180,120)
	assert(uv(active,point(active,corner)).distance_to(corner)<.1)
	down(point(active,corner))
	motion(point(active,corner+Vector2(62,28)))
	drag=[]
	await get_tree().create_timer(.2).timeout
	assert(screens.d1.ui.data.windows.star.rect[0]>100)
	press(KEY_SPACE)
	press(KEY_LEFT)
	press(KEY_SPACE)
	await shot("laptop")
	await tap("home")
	await tap("open","notes")
	await tap("split")
	await shot("focus")
	press(KEY_F2)
	await tap("rotate")
	await tap("open","notes")
	await tap("home")
	await tap("open","blocks")
	await tap("split")
	press(KEY_SPACE)
	press(KEY_RIGHT)
	press(KEY_SPACE)
	var ui=screens.d2.ui
	var mid=Vector2(ui.w/2,ui.h/2)
	down(point(active,mid))
	motion(point(active,mid+Vector2(52,0)))
	drag=[]
	await get_tree().create_timer(.2).timeout
	assert(ui.data.windows.blocks.rect[2]>ui.w*.5)
	await shot("tablet")
	press(KEY_F3)
	await tap("open","snake")
	press(KEY_SPACE)
	await get_tree().create_timer(.62).timeout
	press(KEY_UP)
	await shot("phone")
	press(KEY_ESCAPE)
	await shot("three")
	press(KEY_F1)
	press(KEY_F4)
	press(KEY_F5)
	await shot("outage")
	for i in 100:
		send("open","snake")
		send("close","snake")
	await get_tree().create_timer(.6).timeout
	for i in ids.size():
		assert(screens[ids[i]].vp.get_instance_id()==refs[i])
	assert(!screens.d1.ui.data.windows.has("snake"))
	print("SURFACES preserved 3, open/close 100, UV and drag tested")
	frames.sort()
	var total=0.
	for v in frames:total+=v
	print("FRAMES ",frames.size()," FPS ",1000*frames.size()/total," P95_MS ",frames[floori(frames.size()*.95)]," STATIC_PEAK ",OS.get_static_memory_peak_usage()," SIM_RATE ",(screens.d1.ui.data.sim_time_us-650000)/(Time.get_ticks_usec()-start_usec+1.0))
	get_tree().quit()
