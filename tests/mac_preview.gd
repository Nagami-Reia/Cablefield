extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var screen = load("res://systems/DeviceOS/Desk/screen.gd").new()
	var display := SubViewport.new()
	display.size = Vector2i(1280,832)
	display.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(display)
	display.add_child(screen)
	for model in ["mbp14","air"]:
		var samples = JSON.parse_string(FileAccess.get_file_as_string("res://"+model+".json"))
		for i in 5:
			var sample = samples[mini(i,2)] if i<3 else samples[0]
			screen.receive(sample)
			screen.scale = Vector2(display.size) / Vector2(screen.w,screen.h)
			screen.mac.popover = ["","","","about","status"][i]
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			if i==0:
				assert(screen.pick(Vector2(screen.w-69,93)).slice(1,3)==["open","blockfall"])
				assert(screen.pick(Vector2(24,16))[1]=="menu")
			if i==1:
				var r = sample.windows.blockfall.rect
				for j in 3:
					assert(screen.pick(Vector2(r[0]+20+j*23,r[1]+19))[1]==["close","min","full"][j])
			var img = display.get_texture().get_image()
			assert(img.save_png("res://"+model+str(i)+".png")==OK)
		print("PASS desktop, game, split, about, status ",model)
	quit()
