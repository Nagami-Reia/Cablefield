extends Node

var server := TCPServer.new()
var peer: StreamPeerTCP
var pointer := Vector2.ZERO
var buffer := ""
var waiting := false
var buttons := 0

func _ready() -> void:
	if server.listen(0, "127.0.0.1") != OK:
		get_tree().quit(1)
		return
	var f := FileAccess.open("res://port.txt", FileAccess.WRITE)
	f.store_string(str(server.get_local_port()))
	f.close()
	RenderingServer.frame_post_draw.connect(_send_frame)

func _send_frame() -> void:
	if not peer or waiting or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var image := get_viewport().get_texture().get_image()
	if image.get_size() != Vector2i(1280,800):
		image.resize(1280,800)
	image.convert(Image.FORMAT_RGBA8)
	waiting = true
	if peer.put_data(image.get_data()) != OK:
		get_tree().quit()

func _process(_delta: float) -> void:
	if not peer:
		if server.is_connection_available():
			peer = server.take_connection()
			server.stop()
		return
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		get_tree().quit()
		return
	var count := peer.get_available_bytes()
	if count > 0:
		buffer += peer.get_string(count)
		while buffer.contains("\n"):
			var line := buffer.get_slice("\n",0)
			buffer = buffer.substr(line.length()+1)
			if line == "next":
				waiting = false
			else:
				_dispatch(line.split(" "))

func _dispatch(parts: PackedStringArray) -> void:
	if parts.size() < 2:
		return
	var down := parts[1] == "1"
	if parts[0] == "move" and parts.size() == 3:
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(int(parts[1]),int(parts[2]))
		motion.global_position = motion.position
		motion.relative = motion.position - pointer
		motion.button_mask = buttons
		pointer = motion.position
		Input.parse_input_event(motion)
	elif parts[0] in ["leftclick","rightclick"]:
		var click := InputEventMouseButton.new()
		click.position = pointer
		click.global_position = pointer
		click.button_index = MOUSE_BUTTON_LEFT if parts[0] == "leftclick" else MOUSE_BUTTON_RIGHT
		click.pressed = down
		var mask := 1 << (click.button_index-1)
		buttons = (buttons | mask) if down else (buttons & ~mask)
		click.button_mask = buttons
		Input.parse_input_event(click)
	else:
		var key := InputEventKey.new()
		key.keycode = OS.find_keycode_from_string(parts[0])
		key.physical_keycode = key.keycode
		key.pressed = down
		Input.parse_input_event(key)
