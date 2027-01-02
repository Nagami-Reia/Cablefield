extends Control

signal leaving
const PAPER := Color("e1e4df")
const INK := Color("101317")
const LIME := Color("d6ff36")
const DIM := Color("a3acb2")
const WHITE := Color("f5f7f5")
const ROWS := [Rect2(808,170,412,92),Rect2(808,274,412,92)]
const EXTRAS := [Rect2(808,426,200,76),Rect2(1020,426,200,76)]
const BUY := Rect2(808,568,412,62)
const GO := Rect2(951,684,269,64)
const BACK := Rect2(754,684,172,64)
var ctrl: RoundController
var font: Font
var bold := SystemFont.new()
var mono := SystemFont.new()
var index := 0
var hover := -1
var held := -1
var intro := 0.0
var slide := 0.0
var message := ""
var dots: Texture2D

func _ready():
	size=Vector2(1280,800)
	bold.font_names=PackedStringArray(["Microsoft YaHei","Segoe UI"])
	bold.font_weight=700
	mono.font_names=PackedStringArray(["Consolas","Courier New"])
	var tile := Image.create(128,128,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed=1234
	for y in 128:
		for x in 128:
			tile.set_pixel(x,y,Color(0,0,0,0.19 if x%8==0 and y%8==0 else rng.randf()*0.039))
	dots=ImageTexture.create_from_image(tile)
	mouse_filter=MOUSE_FILTER_STOP

func enter(c,face,preferred):
	ctrl=c
	font=face
	index=maxi(0,ctrl.products.keys().find(preferred))
	hover=-1
	held=-1
	message=""
	intro=1
	slide=1
	visible=true
	queue_redraw()

func _process(dt):
	if visible and (intro>0 or slide>0):
		intro=move_toward(intro,0,dt*3.4)
		slide=move_toward(slide,0,dt*4.5)
		queue_redraw()

func target(p):
	for i in ROWS.size():
		if ROWS[i].has_point(p):return i
	for i in EXTRAS.size():
		if EXTRAS[i].has_point(p):return i+5
	if BUY.has_point(p):return 2
	if GO.has_point(p):return 3
	if BACK.has_point(p) and not ctrl.laptop_id.is_empty():return 4
	return -1

func _gui_input(e):
	if e is InputEventMouse:
		hover=target(e.position)
		mouse_default_cursor_shape=CURSOR_POINTING_HAND if hover>=0 else CURSOR_ARROW
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:held=hover
			else:
				if held==hover and hover>=0:activate(hover)
				held=-1
		queue_redraw()
		accept_event()

func key(code):
	match code:
		KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_TAB: activate(1-index)
		KEY_1:activate(0)
		KEY_2:activate(1)
		KEY_3:activate(5)
		KEY_4:activate(6)
		KEY_ENTER,KEY_SPACE:activate(3 if ctrl.laptop_id==ctrl.products.keys()[index] else 2)
		KEY_BACKSPACE:activate(4)

func activate(n):
	if ctrl.state!=RoundController.State.HOME:return
	var id=ctrl.products.keys()[index]
	message=""
	if n<2:
		if n!=index:slide=1
		index=n
	elif n==2:
		if ctrl.inventory.has(id):ctrl.pack_device(id)
		elif not ctrl.buy_device(id):message="余额不足，先退回已购电脑" if ctrl.laptop_id!="" else "余额不足，请先退回选配件"
	elif n==4:
		if ctrl.return_device(ctrl.laptop_id):message="已退回，资金已返还"
	elif n>=5:
		var extra=ctrl.EXTRAS[n-5]
		if not ctrl.toggle_extra(extra):
			message="请先购买电脑" if ctrl.laptop_id=="" else "余额不足"
		else:
			message="配件已装包，再次选择可退回" if ctrl.upgrades[extra] else "配件已退回"
	elif n==3:
		if ctrl.depart():
			visible=false
			leaving.emit()
		else:message="请先购买一台笔记本"
	queue_redraw()

func txt(x,y,text,sz,col,face=null,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(face if face else font,Vector2(x,y),str(text),align,width,sz,col)
func mid(rect,text,col):
	txt(rect.position.x,rect.get_center().y+7,text,19,col,bold,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
func quad(points,c):
	draw_colored_polygon(PackedVector2Array(points),c)
func rule(x,y,w,c):
	draw_rect(Rect2(x,y,w,1),c)

func _draw():
	if not ctrl:return
	draw_rect(Rect2(0,0,1280,800),INK)
	draw_rect(Rect2(0,0,1280,5),Color("24282c"))
	for x in range(60,164,9):
		draw_line(Vector2(x,49),Vector2(x+10,29),LIME,3)
	txt(186,46,"CABLEFIELD   /   00",18,WHITE,mono)
	txt(60,114,"上学前",45,WHITE,bold)
	txt(225,111,"家中   /   设备商店",20,DIM)
	txt(815,55,"可用资金",16,DIM)
	txt(950,66,"¥ %d"%ctrl.cash,42,LIME,mono,270,HORIZONTAL_ALIGNMENT_RIGHT)
	rule(808,87,412,Color("3b4146"))
	var id=ctrl.products.keys()[index]
	var product=ctrl.products[id]
	var specs=product.specs
	var packed=ctrl.laptop_id
	var owned=ctrl.inventory.has(id)
	var affordable=ctrl.cash>=product.price
	txt(808,144,"选择笔记本",24,WHITE,bold)
	txt(1102,143,"01  /  02" if index==0 else "02  /  02",16,DIM,mono,118,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(60,150,708,480),PAPER)
	draw_texture_rect(dots,Rect2(60,150,708,480),true)
	for i in 4:
		var p=Vector2(83+662*(i%2),173+434*floori(i/2.0))
		draw_line(p-Vector2(5,0),p+Vector2(5,0),INK,1)
		draw_line(p-Vector2(0,5),p+Vector2(0,5),INK,1)
	txt(108,192,product.title.to_upper()+"  /  "+product.chip,17,INK,mono)
	txt(109,608,"%.1f × %.1f × %.1f mm"%[specs.width_mm,specs.depth_mm,specs.thickness_mm],15,INK,mono)
	txt(555,608,"%.2f kg"%(specs.mass_g/1000.0),16,INK,mono,161,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_set_transform(Vector2(24*slide*slide,12*intro),0,Vector2.ONE)
	laptop(id=="mbp14")
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for i in ROWS.size():
		var row=ROWS[i]
		var item=ctrl.products.values()[i]
		var selected=index==i
		var fg=INK if selected else WHITE
		draw_rect(row,PAPER if selected else Color("292f34") if hover==i else Color("1b2025"))
		draw_rect(row,WHITE if hover==i else Color("3b4146"),false,1)
		var y=row.position.y
		txt(830,y+38,item.title,23,fg,bold)
		txt(830,y+69,"%s   /   %.1f″   /   %d GB"%[item.chip,item.specs.diagonal_in,item.ram],16,fg if selected else DIM,mono)
		txt(1090,y+54,"已装包" if item.model_id==packed else "¥ %d"%item.price,20,fg,bold,106,HORIZONTAL_ALIGNMENT_RIGHT)
	txt(808,401,"%d × %d px"%[specs.width_px,specs.height_px],18,DIM,mono)
	txt(1010,401,"%.1f Wh"%specs.capacity_wh,18,DIM,mono,210,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in EXTRAS.size():
		var rect=EXTRAS[i]
		var item=EquipmentDefs.get_item(ctrl.EXTRAS[i])
		var added=ctrl.upgrades[item.id]>0
		var hot=hover==i+5
		draw_rect(rect,Color("282f36") if hot else Color("1b2025"))
		draw_rect(rect,LIME if added else WHITE if hot else Color("3b4146"),false,1)
		var tex=HudTheme.load_icon_tex("silhouette/64/equip_"+item.id+".png")
		if tex:draw_texture_rect(tex,Rect2(rect.position+Vector2(7,14),Vector2(48,48)),false)
		txt(rect.position.x+61,456,item.name,16,WHITE,bold)
		txt(rect.position.x+61,483,"[%d]  %s"%[i+3,"已装包" if added else "¥ %d"%item.cost],15,LIME if added else DIM,mono)
	var hint=message
	if hover in [5,6]:
		var item=EquipmentDefs.get_item(ctrl.EXTRAS[hover-5])
		if not message:hint=("退回   /   " if ctrl.upgrades[item.id] else "选配   /   ")+item.short_desc
	txt(808,544,hint if hint else ("出门前可全额退回" if owned else "购买后余额   ¥ %d"%(ctrl.cash-product.price) if affordable else "资金不足"),16,DIM if not message else Color("ffbc67"))
	draw_rect(BUY,Color("2a3035") if owned or not affordable else WHITE if hover==2 else LIME)
	mid(BUY,"已装入书包" if owned else "购买并装包   /   ¥ %d"%product.price,WHITE if owned else DIM if not affordable else INK)
	rule(60,658,1160,Color("41464a"))
	txt(60,706,"书包",19,WHITE,bold)
	txt(148,707,("未选择电脑" if packed=="" else ctrl.products[packed].title)+"    /    iPad mini    /    iPhone 16 Pro",18,WHITE)
	txt(60,746,"←  →   切换机型      3 / 4   选配或退回      Enter   确认      Backspace   退回电脑",15,DIM)
	if packed!="":
		draw_rect(BACK,WHITE if hover==4 else Color("57616b"),false,1)
		mid(BACK,"退回电脑",WHITE)
	draw_rect(GO,Color("262c30") if packed=="" else WHITE if hover==3 else LIME)
	var go_color=DIM if packed=="" else INK
	var start=HudTheme.load_icon_tex("silhouette/32/icon_start_class.png")
	draw_texture_rect(start,Rect2(GO.position+Vector2(59,18),Vector2(28,28)),false,go_color)
	mid(Rect2(GO.position+Vector2(32,0),GO.size-Vector2(32,0)),"出发上学",go_color)
	if intro>0:draw_rect(Rect2(0,0,1280,800),Color(0.06,0.07,0.09,intro*intro))

func laptop(pro):
	var metal=Color("555a60") if pro else Color("bdc5cc")
	var edge=Color("30353b") if pro else Color("939da5")
	var a=Vector2(163,260)
	var u=Vector2(408,-44)
	var v=Vector2(42,241)
	var base=a+v
	var front=Vector2(136,65)
	draw_set_transform(Vector2(411,522),-0.085,Vector2(1,0.17))
	for i in 18:
		draw_circle(Vector2.ZERO,201+i*5,Color(0.06,0.08,0.1,0.029))
	draw_set_transform(Vector2(24*slide*slide,12*intro),0,Vector2.ONE)
	draw_polyline(PackedVector2Array([base,a,a+u,base+u]),edge,6,true)
	quad([a,a+u,base+u,base],Color("10141a"))
	var o=a+u*0.016+v*0.026
	var w=u*0.968
	var h=v*0.91
	quad([o,o+w,o+w+h,o+h],Color("10202e") if pro else Color("183340"))
	for j in 94:
		var t=j/93.0
		var path=PackedVector2Array()
		for k in 81:
			var x=k/80.0
			var y=0.49+0.36*(t-0.5)+0.23*sin(5.3*x+2.8*t)+0.084*cos(9*x-2*t)
			path.append(o+w*x+h*y)
		var col=Color("5c68d7").lerp(Color("f3bbff"),t) if pro else Color("359dba").lerp(Color("deff68"),t)
		draw_polyline(path,col,1.35,true)
	quad([o+w*0.45,o+w*0.55,o+w*0.55+h*0.045,o+w*0.45+h*0.045],INK)
	var drop=Vector2(0,9 if pro else 5)
	quad([base,base+front,base+front+u,base+front+u+drop,base+front+drop,base+drop],edge)
	quad([base,base+u,base+u+front,base+front],metal)
	for row in 6:
		for key in 14:
			if row==5 and key in [5,6,7,8]:continue
			var p=base+u*(0.059+key*0.063)+front*(0.052+row*0.092)
			var cap=u*(0.309 if row==5 and key==4 else 0.057)
			quad([p,p+cap,p+cap+front*0.073,p+front*0.073],Color("1a1e23"))
			if row<5:draw_line(p+cap*0.38+front*0.032,p+cap*0.55+front*0.032,Color("777f88"),0.8,true)
	if pro:
		for side in [0.02,0.957]:
			for i in 14:
				var p=base+u*side+front*(0.06+i*0.037)
				draw_line(p,p+u*0.025,Color("31383e"),1,true)
	var pad=base+u*0.334+front*0.62
	draw_polyline(PackedVector2Array([pad,pad+u*0.332,pad+u*0.332+front*0.33,pad+front*0.33,pad]),edge,1,true)
	draw_line(base+front,base+front+u,Color("e3e7ed"),1.2,true)
	draw_line(base+front+u*0.44,base+front+u*0.56,edge,3,true)
