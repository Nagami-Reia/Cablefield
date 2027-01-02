extends SceneTree

var failures := 0

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		failures+=1
		push_error(label)
	else:print("PASS ",label)

func click(p):
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.global_position=p
		e.pressed=down
		root.push_input(e,true)

func run():
	var scene=load("res://presentation/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var c=scene.controller
	scene._on_start_campaign()
	var ui=scene.home_store
	var wallet=c.cash
	var bell=c.bell_remaining
	c.step(120)
	check(c.state==c.State.HOME and c.bell_remaining==bell and c.round_elapsed==0 and not c.depart(),"home freezes class, no departure without laptop")
	check(not c.buy_device("pocket") and not c.pack_device("mbp14") and not c.buy_upgrade("power_bank") and c.cash==wallet,"reject unmapped and unowned devices")
	await process_frame
	click(Vector2(914,207))
	click(Vector2(950,594))
	check(c.laptop_id=="air" and c.inventory.has("air") and c.cash==wallet-180,"mouse purchase and automatic packing")
	check(not c.buy_device("air") and not c.buy_device("mbp14") and c.cash==wallet-180,"no duplicate or overdraft")
	click(Vector2(890,450))
	check(c.upgrades.surge_strip==1 and c.cash==wallet-290 and not c.toggle_extra("wifi_booster"),"original strip price, no accessory overdraft")
	ui.key(KEY_3)
	ui.key(KEY_4)
	check(c.upgrades.wifi_booster==1 and c.cash==wallet-280,"keyboard accessory selection")
	ui.key(KEY_4)
	click(Vector2(820,707))
	check(c.cash==wallet and not c.return_device("air") and not c.depart(),"single refund")
	ui.key(KEY_2)
	ui.key(KEY_ENTER)
	check(c.cash==wallet-240 and c.laptop_id=="mbp14","keyboard purchase")
	click(Vector2(1096,711))
	check(c.state==c.State.PLAYING and not ui.visible and c.device_sim.laptop_capacity_wh==72.4,"class receives purchased model")
	check(not c.return_device("mbp14") and not c.buy_device("air") and not c.depart(),"class locks inventory")
	c.restart_current_round()
	check(c.laptop_id=="mbp14" and c.cash==wallet-240,"retry preserves purchase")
	c.bell_remaining=.01
	c.step(.05)
	c.next_round()
	check(c.current_round_index==1 and c.laptop_id=="mbp14","next lesson keeps packed laptop")
	scene._on_start_campaign()
	check(c.cash==wallet and not c.inventory.has("mbp14") and c.laptop_id.is_empty(),"fresh campaign resets purchases")
	scene.free()
	quit(1 if failures else 0)
