extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var game=load("res://presentation/main.tscn").instantiate()
	root.add_child(game)
	game._on_start_campaign()
	game.home_store.key(KEY_ENTER)
	game.home_store.key(KEY_ENTER)
	game._open_panel()
	for opened in [false,true]:
		game.panel_view.opened=opened
		for i in 28:await RenderingServer.frame_post_draw
		game.panel_view.door.rotation.x=-1.8 if opened else 0
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://Panel%s.png"%("Open" if opened else "Closed"))
	game.free()
	quit()
