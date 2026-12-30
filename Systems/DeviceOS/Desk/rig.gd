extends Node3D

var camera: Camera3D

var hero_macbook_3d: Node3D

var drawer_phone_3d: Node3D

func _add_box_child(parent: Node3D, node_name: String, pos: Vector3, box_size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _raycast_quad_uv(screen_pos: Vector2, mesh_node: MeshInstance3D, w: float, h: float) -> Vector2:
	if camera == null or mesh_node == null or not mesh_node.is_visible_in_tree():
		return Vector2(-1.0, -1.0)
	var ray_o: Vector3 = camera.project_ray_origin(screen_pos)
	var ray_d: Vector3 = camera.project_ray_normal(screen_pos)
	var inv_tf: Transform3D = mesh_node.global_transform.affine_inverse()
	var lo: Vector3 = inv_tf * ray_o
	var ld: Vector3 = (inv_tf.basis * ray_d)
	if absf(ld.z) < 0.0001:
		return Vector2(-1.0, -1.0)
	var t: float = -lo.z / ld.z
	if t <= 0.0:
		return Vector2(-1.0, -1.0)
	var hit: Vector3 = lo + ld * t
	if absf(hit.x) <= w * 0.5 and absf(hit.y) <= h * 0.5:
		var u: float = (hit.x / w) + 0.5
		var v: float = 0.5 - (hit.y / h)
		return Vector2(clampf(u, 0.0, 1.0), clampf(v, 0.0, 1.0))
	return Vector2(-1.0, -1.0)

func _make_oak_plank_material() -> StandardMaterial3D:
	# Procedural crisp oak wood plank texture so the classroom floor has genuine wood warmth & depth!
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in range(256):
		var plank_row: int = y / 32
		var row_edge: bool = (y % 32 == 0) or (y % 32 == 31)
		var shift: int = (plank_row * 73) % 128
		for x in range(256):
			var seam: bool = ((x + shift) % 128 == 0)
			var grain: float = sin(float(x) * 0.14 + float(plank_row) * 2.1 + sin(float(y) * 0.45) * 1.4) * 0.045
			var plank_var: float = sin(float(plank_row * 3 + ((x + shift) / 128)) * 1.9) * 0.05
			var shade: float = 0.48 + grain + plank_var
			if row_edge or seam:
				shade *= 0.62
			img.set_pixel(x, y, Color(shade * 1.02, shade * 0.76, shade * 0.50))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(7.5, 7.5, 1.0)
	mat.roughness = 0.76
	return mat

func _build_hero_macbook_3d() -> void:
	# Sculpted 3D MacBook Pro 14" Space Black sitting squarely ON the birchwood classroom desk
	hero_macbook_3d = Node3D.new()
	hero_macbook_3d.name = "HeroMacBook3D"
	hero_macbook_3d.position = Vector3(0.0, 0.752, 2.98)
	add_child(hero_macbook_3d)

	var space_black := StandardMaterial3D.new()
	space_black.albedo_color = Color("22262C")
	space_black.metallic = 0.76
	space_black.roughness = 0.32
	var alum_chamfer := StandardMaterial3D.new()
	alum_chamfer.albedo_color = Color("434A54")
	alum_chamfer.metallic = 0.84
	alum_chamfer.roughness = 0.24
	var key_well := StandardMaterial3D.new()
	key_well.albedo_color = Color("0B0D10")
	key_well.roughness = 0.72
	var keycap_mat := StandardMaterial3D.new()
	keycap_mat.albedo_color = Color("171A1F")
	keycap_mat.roughness = 0.58
	var trackpad_mat := StandardMaterial3D.new()
	trackpad_mat.albedo_color = Color("1A1E24")
	trackpad_mat.metallic = 0.42
	trackpad_mat.roughness = 0.26
	var speaker_mat := StandardMaterial3D.new()
	speaker_mat.albedo_color = Color("13161B")
	speaker_mat.roughness = 0.85
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color("282D34")
	cord_mat.roughness = 0.74

	# Unibody Space Black base deck + top chamfer edge
	_add_box_child(hero_macbook_3d, "BaseDeck", Vector3(0.0, 0.0055, 0.01), Vector3(0.352, 0.011, 0.242), space_black)
	_add_box_child(hero_macbook_3d, "BaseRim", Vector3(0.0, 0.0112, 0.01), Vector3(0.350, 0.0008, 0.240), alum_chamfer)
	# Keyboard well + 5 sculpted keycap rows + speaker grilles
	_add_box_child(hero_macbook_3d, "KeyboardWell", Vector3(0.0, 0.0118, -0.024), Vector3(0.284, 0.0014, 0.112), key_well)
	for row_i in range(5):
		var kz: float = -0.068 + float(row_i) * 0.021
		_add_box_child(hero_macbook_3d, "KeyRow_%d" % row_i, Vector3(0.0, 0.0130, kz), Vector3(0.274, 0.0016, 0.015), keycap_mat)
	_add_box_child(hero_macbook_3d, "SpeakerL", Vector3(-0.158, 0.0118, -0.024), Vector3(0.022, 0.001, 0.108), speaker_mat)
	_add_box_child(hero_macbook_3d, "SpeakerR", Vector3(0.158, 0.0118, -0.024), Vector3(0.022, 0.001, 0.108), speaker_mat)
	# Force Touch trackpad & front thumb scoop
	_add_box_child(hero_macbook_3d, "Trackpad", Vector3(0.0, 0.0119, 0.072), Vector3(0.122, 0.0012, 0.076), trackpad_mat)
	_add_box_child(hero_macbook_3d, "ThumbScoop", Vector3(0.0, 0.007, 0.130), Vector3(0.068, 0.004, 0.005), key_well)
	# Dual-clutch hinge barrel + braided MagSafe cord
	_add_box_child(hero_macbook_3d, "HingeBarrel", Vector3(0.0, 0.012, -0.106), Vector3(0.256, 0.008, 0.012), key_well)
	_add_box_child(hero_macbook_3d, "MagSafePlug", Vector3(-0.184, 0.006, -0.055), Vector3(0.018, 0.005, 0.012), alum_chamfer)
	_add_box_child(hero_macbook_3d, "MagSafeCord", Vector3(-0.245, 0.005, -0.055), Vector3(0.110, 0.005, 0.007), cord_mat)

	# Hinged Display Lid angled naturally toward the seated student
	var lid_pivot := Node3D.new()
	lid_pivot.name = "LidPivot"
	lid_pivot.position = Vector3(0.0, 0.012, -0.108)
	lid_pivot.rotation_degrees = Vector3(-11.0, 0.0, 0.0)
	hero_macbook_3d.add_child(lid_pivot)

	_add_box_child(lid_pivot, "LidShell", Vector3(0.0, 0.116, -0.003), Vector3(0.352, 0.228, 0.005), space_black)
	_add_box_child(lid_pivot, "LidChamfer", Vector3(0.0, 0.116, -0.0002), Vector3(0.353, 0.229, 0.001), alum_chamfer)
	_add_box_child(lid_pivot, "Bezel", Vector3(0.0, 0.116, 0.0006), Vector3(0.346, 0.222, 0.0018), key_well)


func _build_drawer_phone_3d() -> void:
	# Rounded 3D iPhone 16 Pro Black Titanium resting cleanly ON TOP of the wooden drawer tray (zero clipping!)
	drawer_phone_3d = Node3D.new()
	drawer_phone_3d.name = "DrawerPhone3D"
	drawer_phone_3d.position = Vector3(0.045, 0.608, 3.12)
	drawer_phone_3d.rotation_degrees = Vector3(-56.0, -3.0, 0.0)
	drawer_phone_3d.scale = Vector3(0.92, 0.92, 0.92)
	add_child(drawer_phone_3d)

	var ti_mat := StandardMaterial3D.new()
	ti_mat.albedo_color = Color("262A31")
	ti_mat.metallic = 0.82
	ti_mat.roughness = 0.28
	var glass_dark := StandardMaterial3D.new()
	glass_dark.albedo_color = Color("050608")
	glass_dark.roughness = 0.18

	# Slim titanium back chassis (slightly inset so our alpha-masked 1:1 rounded titanium frame defines the outer silhouette!)
	_add_box_child(drawer_phone_3d, "PhoneCoreBack", Vector3(0.0, 0.0, -0.0045), Vector3(0.104, 0.212, 0.007), ti_mat)
	# Physical titanium side buttons
	_add_box_child(drawer_phone_3d, "ActionBtn", Vector3(-0.056, 0.062, -0.003), Vector3(0.003, 0.014, 0.0035), ti_mat)
	_add_box_child(drawer_phone_3d, "VolUp", Vector3(-0.056, 0.036, -0.003), Vector3(0.003, 0.020, 0.0035), ti_mat)
	_add_box_child(drawer_phone_3d, "VolDown", Vector3(-0.056, 0.008, -0.003), Vector3(0.003, 0.020, 0.0035), ti_mat)
	_add_box_child(drawer_phone_3d, "PowerBtn", Vector3(0.056, 0.040, -0.003), Vector3(0.003, 0.026, 0.0035), ti_mat)
