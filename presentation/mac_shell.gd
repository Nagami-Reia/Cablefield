extends RefCounted

# The host owns windows and apps. This renderer owns only the desktop popover.
var canvas: Node2D
var bg := ColorRect.new()
var logo := preload("res://assets/macos/apple_logo.png")
var finder := preload("res://assets/macos/dock_finder.png")
var monitor := preload("res://assets/macos/dock_monitor.png")
var popover := ""
var hover := Vector2(-1,-1)
var styles := {}
var fg := Color("fbfbff")
var slate := Color("23232c")

func _init(screen):
	canvas = screen
	bg.show_behind_parent = true
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform bool cool;
void fragment(){
	vec2 p = UV;
	float x = p.x;
	float y = p.y;
	float u = x + 0.19*sin(4.0*y+0.9) - 0.21*y;
	float f = y + 0.38*sin(4.2*u-0.8) - 0.36*x;
	vec3 sky = mix(vec3(0.055,0.038,0.18),vec3(0.37,0.19,0.86),smoothstep(-0.15,0.55,f));
	sky += vec3(0.14,0.32,0.46)*exp(-5.0*abs(f-0.3));
	for(int i=0;i<6;i++) {
		float k=float(i);
		float a = 0.14 + k*0.103 + 0.27*sin(4.7*x-2.85+k*0.32) + 0.14*cos(5.1*x+1.6-k*0.35);
		float t = y-a + 0.08*sin(x*7.0 + k*0.35);
		vec3 edge = mix(vec3(1.,0.82,0.58),vec3(1.,0.28,0.48),x);
		vec3 shade = mix(vec3(0.92,0.11,0.23),vec3(0.22,0.025,0.46),x);
		if(i>1){
			edge=mix(vec3(1.,0.35,0.73),vec3(0.63,0.67,1.),x);
			shade=mix(vec3(0.43,0.025,0.53),vec3(0.10,0.025,0.40),x);
		}
		if(i>3){
			edge=mix(vec3(0.35,0.84,1.),vec3(0.29,0.32,1.),x);
			shade=vec3(0.055,0.04,0.32);
		}
		vec3 fold=mix(shade,edge,exp(-max(0.,t)*(7.+12.*x)));
		fold+=0.12*exp(-abs(t)*150.);
		fold*=0.76+0.24*cos(7.*x+k*0.6);
		sky=mix(sky,fold,smoothstep(-0.002,0.002,t));
	}
	if(cool) sky=vec3(sky.b*0.36+sky.r*0.12,sky.r*0.72+sky.g*0.4,sky.b*0.85+sky.r*0.34);
	COLOR=vec4(sky,1.);
}"""
	bg.material = ShaderMaterial.new()
	bg.material.shader = shader
	canvas.add_child(bg)

func sync(snapshot):
	bg.size = Vector2(snapshot.size[0],snapshot.size[1])
	bg.material.set_shader_parameter("cool",snapshot.model_id=="air")
	bg.visible = snapshot.visibility.visible and not snapshot.condition.damage
	if not bg.visible: popover = ""

func plate(r: Rect2, color: Color, radius: int, shadow := 0):
	var key := str(color.to_rgba32(),":",radius,":",shadow)
	if styles.has(key):
		canvas.draw_style_box(styles[key],r)
		return
	var style := StyleBoxFlat.new()
	styles[key] = style
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.shadow_size = shadow
	style.shadow_offset = Vector2(0,shadow*0.32)
	style.shadow_color = Color(0,0,0,.32)
	canvas.draw_style_box(style,r)

func icon(id,rect: Rect2):
	if id=="finder" or id=="monitor":
		canvas.draw_texture_rect(finder if id=="finder" else monitor,rect,false)
		return
	var c := rect.get_center()
	var u := rect.size.x/48.0
	var palette := {"relay":"1475ec","snake":"14ad77","notes":"fffdf9","star":"5927c8","blocks":"fb633a","blockfall":"252761"}
	plate(rect,Color(palette[id]),roundi(11*u),3)
	if id=="notes":
		plate(Rect2(rect.position,Vector2(48,15)*u),Color("ffc831"),roundi(9*u))
		canvas.box(Rect2(rect.position+Vector2(0,8)*u,Vector2(48,7)*u),Color("ffc831"))
		for i in 3:
			canvas.box(Rect2(c+Vector2(-19,-2+i*8)*u,Vector2(38,1)*u),Color("bcc1c8"))
	elif id=="relay":
		for i in 3:
			canvas.draw_arc(c+Vector2(0,12)*u,(9+i*6)*u,-2.36,-.78,24,fg,3.8*u,true)
		canvas.draw_circle(c+Vector2(0,12)*u,3*u,fg)
	elif id=="snake":
		for v in [Vector2(-12,10),Vector2(-4,10),Vector2(-4,2),Vector2(-4,-6),Vector2(4,-6),Vector2(12,-6)]:
			canvas.draw_circle(c+v*u,5.1*u,fg)
		canvas.draw_circle(c+Vector2(13,-7)*u,1.8*u,slate)
	elif id=="star":
		var points := PackedVector2Array()
		for i in 10:
			points.append(c+Vector2.UP.rotated(i*PI/5.0)*u*(18 if i%2==0 else 8))
		canvas.draw_colored_polygon(points,Color("ffde83"))
	else:
		var tiles = [[0,0,1],[0,1,1],[1,1,1],[2,1,1],[1,0,2],[2,0,2],[0,2,3],[1,2,3],[2,2,3]] if id=="blockfall" else [[0,0,0],[1,1,0],[2,0,0],[0,2,0],[2,2,0]]
		for tile in tiles:
			plate(Rect2(c+Vector2(tile[0]*11-16,tile[1]*11-16)*u,Vector2.ONE*10*u),[fg,Color("4de4ff"),Color("ffbd39"),Color("e266ff")][tile[2]],2)

func desktop():
	var x = canvas.w-69
	var y = 93
	for id in ["blockfall","notes","relay"]:
		if not canvas.names.has(id): continue
		var r := Rect2(x-30,y-30,60,60)
		icon(id,r)
		canvas.label(Vector2(x-64,y+53),canvas.names[id],16,Color("220e47"),1,128)
		canvas.label(Vector2(x-64,y+51),canvas.names[id],16,fg,1,128)
		canvas.action(Rect2(x-55,y-36,110,95),"open",id)
		y+=111

func titlebar(id,win,bar,app):
	plate(bar,Color("ececf0") if win.focused else Color("cdcdd3"),10)
	canvas.box(Rect2(bar.position+Vector2(0,18),Vector2(bar.size.x,20)),Color("ececf0") if win.focused else Color("cdcdd3"))
	canvas.action(bar,"move" if win.mode=="float" else "focus",id)
	var ops = ["close","min","float" if win.mode=="full" else "full"]
	for i in 3:
		var p = bar.position + Vector2(20+i*23,19)
		canvas.draw_circle(p,7.5,[Color("ff5f57"),Color("febc2e"),Color("28c840")][i],true,-1,true)
		if Rect2(bar.position,Vector2(82,38)).has_point(hover):
			canvas.glyph(canvas.ACTION_ART[ops[i]],Rect2(p-Vector2(6,6),Vector2(12,12)),Color("27232a"))
		canvas.action(Rect2(p-Vector2(11,14),Vector2(22,28)),ops[i],id)
	canvas.center(bar,canvas.names[id],16,slate)
	if id in ["snake","star","blocks","blockfall"]:
		var control := Rect2(bar.end-Vector2(57,38),Vector2(54,38))
		canvas.center(control,"▶" if app.paused else "Ⅱ",18,slate)
		canvas.action(control,"resume" if app.paused else "pause",id)

func top():
	var d = canvas.data
	var w = canvas.w
	canvas.box(Rect2(0,0,w,38),Color("191632"))
	canvas.draw_texture_rect(logo,Rect2(17,7,23,23),false)
	canvas.action(Rect2(0,0,49,38),"menu","about")
	var app = canvas.names.get(d.active_app,"Finder")
	canvas.label(Vector2(54,25),app,17,fg)
	canvas.action(Rect2(50,0,canvas.font.get_string_size(app,0,-1,17).x+20,38),"menu","apps")
	var x = 70 + canvas.font.get_string_size(app,0,-1,17).x
	for pair in [["Applications","apps"],["Window","windows"],["About","about"]]:
		var width = canvas.font.get_string_size(pair[0],0,-1,16).x+24
		canvas.label(Vector2(x+12,25),pair[0],16,fg)
		canvas.action(Rect2(x,0,width,38),"menu",pair[1])
		x+=width
	var clock = Time.get_datetime_dict_from_system()
	canvas.label(Vector2(w-100,25),"%02d:%02d" % [clock.hour,clock.minute],17,fg,1,92)
	var wifi = Vector2(w-119,26)
	for i in 3:
		canvas.draw_arc(wifi,5+i*5,-2.36,-.78,20,fg if d.network=="AP LINK" else Color("807f94"),2.5,true)
	canvas.draw_circle(wifi,2,fg)
	var cell := Rect2(w-177,12,31,15)
	canvas.draw_rect(cell,fg,false,1.5)
	canvas.box(Rect2(w-144,16,2,7),fg)
	canvas.box(Rect2(w-175,14,27*d.battery_percent/100,11),Color("51d77d") if d.charging else fg)
	canvas.label(Vector2(w-257,25),"%d%%" % roundi(d.battery_percent),16,fg,2,71)
	canvas.action(Rect2(w-260,0,260,38),"menu","status")

func dock():
	var d = canvas.data
	var ids = ["finder"]
	for id in ["notes","relay","snake","star","blocks","blockfall"]:
		if canvas.names.has(id): ids.append(id)
	ids.append("monitor")
	var x = (canvas.w-ids.size()*56)/2.0
	var y = canvas.h-60
	plate(Rect2(x-8,y,ids.size()*56+16,57),Color("28273e"),15,9)
	for id in ids:
		var r := Rect2(x+6,y+4,44,44)
		var hit := Rect2(x,y,56,56)
		if hit.has_point(hover):
			r=r.grow(4)
			r.position.y-=5
			var tip := Rect2(x-46,y-45,148,30)
			plate(tip,slate,6)
			canvas.center(tip,canvas.names.get(id,"Finder" if id=="finder" else "Activity Monitor"),14,fg)
		icon(id,r)
		if d.windows.has(id) or id=="finder":
			canvas.draw_circle(Vector2(x+28,y+52),2.1,fg)
		if id=="finder" or id=="monitor":
			canvas.action(hit,"menu","apps" if id=="finder" else "status")
		else:
			canvas.action(hit,"open",id)
		x+=56
	if popover!="": popup()

func popup():
	var d = canvas.data
	var m = d.desktop
	var rows = []
	var x = 12
	var title = "Applications"
	if popover=="about":
		title=m.title+"   /   "+m.chip
		rows=[["Display","%.1f″   %d × %d" % [m.diagonal,d.pixels[0],d.pixels[1]]],
			["CPU / GPU","%d / %d cores" % [m.cpu,m.gpu]],["Unified memory","%d GB" % m.ram],
			["Battery","%.1f Wh" % d.capacity_wh]]
	elif popover=="status":
		title="Activity Monitor"
		x=canvas.w-342
		rows=[["Power","%.1f W" % d.consumption_w],["Battery","%.1f / %.1f Wh" % [d.battery_wh,d.capacity_wh]],
			["Thermal","%.1f °C   %s" % [d.temperature_c,d.thermal_state]],["Game perf.","%.1f" % d.performance],
			["Wi-Fi",d.network],["Latency","—" if d.network_summary.rtt_ms==null else "%.1f ms" % d.network_summary.rtt_ms]]
	elif popover=="windows":
		title="Window"
		x=208
		rows.append(["Show Desktop","","home",""])
		for a in d.applications:
			rows.append([canvas.names[a.app_id],"","open",a.app_id])
		if d.applications.size()>1:
			var first=d.active_app if d.active_app else d.applications[0].app_id
			var second=d.applications[0].app_id
			if first==second:second=d.applications[1].app_id
			rows.append(["Tile Windows","","split",first,second])
	else:
		x=64
		for a in d.apps:
			rows.append([a.name,"●" if d.windows.has(a.id) else "","open",a.id])
	canvas.action(Rect2(0,0,canvas.w,canvas.h),"menu","")
	var panel := Rect2(x,42,330,56+rows.size()*36)
	plate(panel,Color("f7f7fa"),12,16)
	canvas.label(Vector2(x+18,73),title,18,slate)
	for i in rows.size():
		var row=rows[i]
		var r := Rect2(x+7,85+i*36,316,35)
		var hot = r.has_point(hover) and row.size()>2
		if hot: plate(r,Color("146bf3"),6)
		var art={"Tile Windows":"split","Power":"power","Latency":"speedtest"}.get(row[0],"")
		if art!="":canvas.glyph(art,Rect2(r.position+Vector2(10,8),Vector2(18,18)),fg if hot else slate)
		canvas.label(r.position+Vector2(36 if art!="" else 12,23),row[0],16,fg if hot else slate)
		canvas.label(r.position+Vector2(10,23),row[1],16,fg if hot else Color("505161"),2,294)
		if row.size()>2:
			canvas.action(r,row[2],row[3],row[4] if row.size()>4 else null)
