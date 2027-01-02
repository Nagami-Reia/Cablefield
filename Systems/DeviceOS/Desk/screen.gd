extends Node2D
var data = {}
var mac
var hits = []
var font = SystemFont.new()
var ink = Color("10172a")
var white = Color("edf3f2")
var mint = Color("bcfc68")
var blue = Color("829eff")
var amber = Color("ff9d64")
var muted = Color("95a7bb")
var dark = Color("182239")
var w = 0.0
var h = 0.0
var laptop = false
var phone = false
var names = {}
var icons = {"snake":"S","star":"X","blocks":"B","blockfall":"F","notes":"N","relay":"R"}
var colors = {}
func _ready():
	font.font_names = PackedStringArray(["Segoe UI","Microsoft YaHei","Arial"])
	font.font_weight = 650
	colors = {"snake":mint,"star":amber,"blocks":blue,"blockfall":Color("43d4f5"),"notes":white,"relay":Color("88edf1")}

func box(r,c):
	draw_rect(r,c)
func label(pos,text,sz,c,align=0,width=-1.0):
	draw_string(font,pos,str(text),align,width,sz,c)
func center(r,text,sz,c):
	label(Vector2(r.position.x,r.get_center().y+sz*.34),text,sz,c,HORIZONTAL_ALIGNMENT_CENTER,r.size.x)
func action(r,op,app="",arg=null):
	hits.append([r,op,app,arg])
const ACTION_ART={"close":"close","min":"minimize","full":"fullscreen","float":"restore","split":"split","rotate":"rotate"}
var art_cache={}
func glyph(key,rect,tint):
	var px=18 if rect.size.x<=18 else (32 if rect.size.x<=32 else 64)
	var file="assets/icons/silhouette/%d/icon_%s.png"%[px,key]
	if not art_cache.has(file):
		var path=ProjectSettings.globalize_path("res://"+file)
		if not FileAccess.file_exists(path):
			path=ProjectSettings.globalize_path("res://../../../"+file).simplify_path()
		if not FileAccess.file_exists(path):return false
		art_cache[file]=ImageTexture.create_from_image(Image.load_from_file(path))
	draw_texture_rect(art_cache[file],rect,false,tint)
	return true

func button(r,text,op,app="",arg=null,bg=Color("2d3953"),fg=Color("eef2ff"),sz=15):
	box(r,bg)
	var key=ACTION_ART.get(op,"")
	if key=="" or text=="BACK" or not glyph(key,Rect2(r.get_center()-Vector2(12,12),Vector2(24,24)),fg):
		center(r,text,sz,fg)
	action(r,op,app,arg)
func pick(p):
	for j in range(hits.size()-1,-1,-1):
		if hits[j][0].has_point(p):
			return hits[j]
	return []
func receive(s):
	names.clear()
	hits.clear()
	if mac and s.get("desktop",{}).get("family")!="mac":
		mac.bg.queue_free()
		mac=null
	data=s
	if s.get("desktop",{}).get("family")=="mac":
		if not mac: mac=load("res://presentation/mac_shell.gd").new(self)
		mac.sync(s)
	w=s.size[0]
	h=s.size[1]
	laptop=s.kind=="Laptop"
	phone=s.kind=="Smartphone"
	for a in s.apps:
		names[a.id]=a.name
	queue_redraw()
func _draw():
	hits.clear()
	if data.is_empty():return
	if not mac or not mac.bg.visible: box(Rect2(0,0,w,h),ink)
	if !data.visibility.visible or data.condition.damage:
		if data.condition.seized or data.power_state in ["off","sleep"]:
			glyph("confiscated" if data.condition.seized else "power",Rect2(w/2-22,h/2-70,44,44),muted)
		center(Rect2(0,0,w,h), "RESTRICTED" if data.condition.damage or data.condition.seized else data.power_state.to_upper(),22,muted)
		return
	var fore=data.foreground_apps
	if mac:
		mac.desktop()
		mac.top()
	else:
		if fore.is_empty() or laptop:
			home()
		box(Rect2(0,0,w,38),Color("0c1222"))
		var net=data.network
		label(Vector2(14,25),net,15,mint if net=="AP LINK" else amber)
		var battery=("%.1f%%" % data.battery_percent)+(" +" if data.charging else "")
		var t=("THR " if data.thermal_state=="throttled" else "")+"%d°C" % data.temperature_c
		label(Vector2(0,25),t+"    "+("AC" if data.external_supply_w>0 else "BAT")+"   "+battery,15,white,HORIZONTAL_ALIGNMENT_RIGHT,w-15)
		if !phone:
			label(Vector2(0,25),"FIELD  /  "+("DESK" if laptop else "PAD"),14,muted,HORIZONTAL_ALIGNMENT_CENTER,w)
	var order=data.windows.keys()
	order.sort_custom(func(a,b):return data.windows[a].z_order<data.windows[b].z_order)
	for id in order:
		var win=data.windows[id]
		if win.visible:window(id,win)
	if data.split:
		var a=data.windows[data.split[0]].rect
		var vert=h>w
		var r=Rect2(0,a[1]+a[3],w,8) if vert else Rect2(a[2],42,8,h-104)
		box(r,muted)
		action(r.grow(6),"divider",fore[0])
	if mac: mac.dock()
	else: dock()
func home():
	var accent=amber if phone else (blue if laptop else mint)
	var style="POCKET" if phone else ("WORKSPACE" if laptop else "STUDIO")
	var left=24 if phone else 36
	for j in 17:
		var pts=PackedVector2Array()
		for i in 81:
			var u=i/80.0
			pts.append(Vector2(u*w,h*(.46+.22*sin(u*5+j*.063)+j*.014)))
		draw_polyline(pts,Color(accent,.24),1.6,true)
	label(Vector2(left,92),"0"+data.instance_id.right(1)+"     ///     "+style,16,accent)
	label(Vector2(left,146),"Recent" if data.recent else ("On hand" if phone else ("Workbench" if laptop else "Launchpad")),38 if phone else 46,white)
	var i=0
	var cols=2 if phone else (3 if w<860 else 6)
	var gap=10
	var width=(w-2*left-gap*(cols-1))/cols
	var height=minf(142,(h-252)/ceil(float(maxi(1,data.apps.size()))/cols)-gap)
	for app in data.apps:
		var id=app.id
		if data.recent and !data.windows.has(id):continue
		var r=Rect2(left+(i%cols)*(width+gap),179+floori(float(i)/cols)*(height+gap),width,height)
		var c=colors[id]
		box(r,c if !phone else dark)
		var fg=ink if !phone else c
		var p=r.position+Vector2(15,14)
		for y in 5:
			for x in 5:
				if ({"snake":[31,1,31,16,31],"star":[17,10,4,10,17],"blockfall":[30,18,30,4,4],"blocks":[28,20,31,5,7],"notes":[31,0,31,0,14],"relay":[4,5,21,21,31]}[id][y] & (1<<x)):
					box(Rect2(p+Vector2(x,y)*7,Vector2(6,6)),fg)
		label(Vector2(r.position.x+13,r.end.y-14),app.name,16 if width<155 else 18,fg)
		if data.windows.has(id):box(Rect2(r.end.x-17,r.position.y+10,7,7),fg)
		action(r,"open",id)
		i+=1
	if data.recent and !i:label(Vector2(left,205),"No applications",19,muted)
func dock():
	var y=h-54
	box(Rect2(0,y-3,w,57),Color("0d1426"))
	if phone:
		button(Rect2(8,y,105,46),"BACK","min" if data.foreground_apps.size() else "home",data.active_app if data.active_app else "")
		button(Rect2(120,y,w-240,46),"HOME","home","",null,amber,ink)
		button(Rect2(w-113,y,105,46),"RECENT","recent")
		return
	button(Rect2(7,y,79,46),"APPS","home","",null,mint,ink)
	var x=92
	for app in data.applications:
		var id=app.app_id
		var width=92 if laptop else 40
		button(Rect2(x,y,width,46),names[id].split(" ")[0] if laptop else icons[id],"open",id,null,colors[id] if data.foreground_apps.has(id) else dark,ink if data.foreground_apps.has(id) else white)
		x+=width+5
	if !laptop:button(Rect2(w-88,y,80,46),"ROTATE","rotate")
	if data.applications.size()>1:
		var first=data.active_app if data.active_app else data.applications[0].app_id
		var second=data.applications[0].app_id
		if second==first:second=data.applications[1].app_id
		button(Rect2(w-(94 if laptop else 180),y,85,46),"SPLIT","split",first,second)
func window(id,win):
	var a=win.rect
	var r=Rect2(a[0],a[1],a[2],a[3])
	var pos=r.position
	var c=colors[id]
	var bar=Rect2(pos,Vector2(r.size.x,38))
	if mac: mac.plate(r,dark,10,14)
	else: box(r,dark)
	action(r,"focus",id)
	var app
	for one in data.applications:
		if one.app_id==id:app=one
	if mac:
		mac.titlebar(id,win,bar,app)
	else:
		box(bar,c if win.focused else muted)
		action(bar,"move" if win.mode=="float" else "focus",id)
		var controls=[["×","close"],["–","min"]]
		if laptop:controls.append(["+" if win.mode!="full" else "↙","full" if win.mode!="full" else "float"])
		if id in ["snake","star","blocks","blockfall"]:controls.append([">" if app.paused else "II","resume" if app.paused else "pause"])
		var right=r.end.x
		for item in controls:
			right-=36
			button(Rect2(right,pos.y,36,38),item[0],item[1],id,null,Color.TRANSPARENT,ink,19)
		label(pos+Vector2(10,25),names[id] if right-pos.x>143 else icons[id],16,ink)
	var inside=Rect2(pos+Vector2(0,38),r.size-Vector2(0,38))
	var s=data.cores[id]
	if id=="notes":
		box(inside,Color("edece2"))
		var y=inside.position.y+28
		while y<inside.end.y-6:
			draw_line(Vector2(pos.x+10,y),Vector2(r.end.x-10,y),Color("cbd1ce"))
			y+=24
		var line=""
		y=inside.position.y+24
		for ch in s.text+"|":
			if ch=="\n" or font.get_string_size(line+ch,0,-1,16).x>inside.size.x-32:
				label(Vector2(pos.x+14,y),line,16,ink)
				line=""
				y+=24
				if y>inside.end.y-4:break
			if ch!="\n":line+=ch
	elif id=="relay":
		var rtt=data.network_summary.get("rtt_us")
		glyph("speedtest",Rect2(inside.get_center()-Vector2(16,54),Vector2(32,32)),c)
		center(inside,("%.1f ms" % (rtt/1000)) if rtt!=null else "—",34,c)
		label(inside.position+Vector2(14,32),app.result.to_upper(),17,white)
	else:game(id,s,inside,c,app)
	if win.mode=="float":
		if not mac:box(Rect2(r.end-Vector2(14,14),Vector2(14,14)),c)
		action(Rect2(r.end-Vector2(22,22),Vector2(22,22)),"resize",id)
func game(id,s,r,c,app):
	if id=="blockfall":
		blockfall(s,r,c,app)
		return
	var cell=minf((r.size.y-100)/16,(r.size.x-24)/14)
	var origin=r.get_center()-Vector2(7,8)*cell-Vector2(0,8)
	var area=Rect2(origin,Vector2(14,16)*cell)
	box(area,Color("080f20"))
	label(r.position+Vector2(10,21),"%05d" % s.score,16,c)
	if id=="snake":
		for i in range(1,14):
			draw_line(origin+Vector2(i*cell,0),origin+Vector2(i*cell,16*cell),Color("132037"))
		for i in range(1,16):
			draw_line(origin+Vector2(0,i*cell),origin+Vector2(14*cell,i*cell),Color("132037"))
		for n in s.body+[s.food]:
			var p=origin+Vector2(int(n)%14,floor(n/14))*cell
			box(Rect2(p+Vector2.ONE,Vector2.ONE*(cell-2)),amber if n==s.food else (white if n==s.body[0] else c))
	elif id=="star":
		button(Rect2(r.end.x-109,r.position.y,104,28),"LINK "+app.result if app.online else "OFFLINE","network",id,null,dark,c,12)
		for i in 56:
			box(Rect2(origin+Vector2((i*37)%109/109.0*14,(i*17)%97/97.0*16)*cell,Vector2(2,2)),muted)
		for e in s.enemies:
			var p=origin+Vector2(e[0]+.8,e[1])*cell
			box(Rect2(p-Vector2(.5,.3)*cell,Vector2(1,.6)*cell),c)
			box(Rect2(p-Vector2(.14,.14)*cell,Vector2(.28,.28)*cell),ink)
		for b in s.bullets:box(Rect2(origin+Vector2(b[0]+.8,b[1])*cell,Vector2(.14,.6)*cell),mint)
		var ship=origin+Vector2(s.x+.8,14.4)*cell
		draw_colored_polygon(PackedVector2Array([ship+Vector2(0,-1)*cell,ship+Vector2(-.65,.5)*cell,ship+Vector2(.65,.5)*cell]),white)
		if s.shield:draw_arc(ship,cell*1.1,0,TAU,32,mint,2)
		for i in int(s.lives):box(Rect2(origin.x+4+i*12,area.end.y-6,9,3),amber)
	else:
		var unit=cell*2.7
		for i in 25:
			var tile=Rect2(origin+Vector2(.25,1)*cell+Vector2(i%5,floor(i/5.0))*unit,Vector2.ONE*(unit-3))
			box(tile,c if s.grid[i] else dark)
			if i==s.cursor:draw_rect(tile,white,false,2)
			action(tile,"key",id,i)
		label(Vector2(r.end.x-106,r.position.y+21),"MOVES "+str(int(s.moves)),14,c)
	if s.phase!="playing" or app.paused:
		var text="START" if s.phase=="ready" else ("PAUSED" if app.paused else s.phase.to_upper()+"  /  RETRY")
		button(Rect2(area.get_center()-Vector2(93,20),Vector2(186,40)),text,"resume" if app.paused else "key",id,"Fire",c,ink)
	var keys=["Left","Up","Down","Right"] if id=="snake" else (["Left","Fire","Right"] if id=="star" else ["Fire","Restart"])
	var bw=(r.size.x-24)/keys.size()
	for i in keys.size():
		button(Rect2(r.position.x+12+i*bw,r.end.y-46,bw-3,36),keys[i],"key",id,keys[i],Color("2b3c58"),white,14)

func blockfall(s,r,c,app):
	var id="blockfall"
	var b=s.board
	var cell=minf((r.size.y-80)/20,(r.size.x-20)/10)
	var origin=r.get_center()-Vector2(5,10)*cell-Vector2(0,10)
	var palette=[ink,Color("43d4f5"),Color("ffc462"),Color("bd92ff"),Color("59ecd4"),Color("ff607d"),Color("698bff"),Color("ff9055")]
	label(r.position+Vector2(10,21),"%05d   LV %d   /   %d" % [s.score,s.level,b.lines],14,c)
	box(Rect2(origin,Vector2(10,20)*cell),Color("080f20"))
	var size=Vector2.ONE*(cell-1)
	for y in 20:
		for x in 10:
			var n=int(b.grid[y][x])
			if n:box(Rect2(origin+Vector2(x,y)*cell,size),palette[n])
	for point in s.shape:
		var offset=Vector2(b.x+point[0],point[1])
		draw_rect(Rect2(origin+(offset+Vector2(0,s.landing))*cell,size),muted,false,1)
		box(Rect2(origin+(offset+Vector2(0,b.y))*cell,size),palette[int(b.id)])
	if s.phase!="playing" or app.paused:
		button(Rect2(r.get_center()-Vector2(86,18),Vector2(172,36)),"PAUSED" if app.paused else "RETRY","resume" if app.paused else "key",id,"Fire",c,ink)
	var keys=["Left","Z","Down","Right","Fire"]
	var bw=(r.size.x-12)/keys.size()
	for i in keys.size():
		button(Rect2(r.position.x+6+i*bw,r.end.y-44,bw-2,36),"Drop" if i==4 else keys[i],"key",id,keys[i],Color("2b3c58"),white,12)
