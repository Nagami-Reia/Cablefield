class_name Classroom3D
extends Node3D

## Neon-Rebuilt 3D Classroom Scene:
## - Strips over-bright imported Blender Watt lights & applies balanced ACES afternoon lighting.
## - Places a sculpted 3D MacBook Pro 14" Space Black physically ON the wooden desk.
## - Places a rounded 3D iPhone 16 Pro Black Titanium physically INSIDE the wooden desk drawer
##   above realistic matte seated trousers and the real oak classroom floor.
## - Animates a sculpted stylized 3D Teacher Boss + soft translucent floor Vision Cone.

const GLB_PATH: String = "res://assets/models/gltf/classroom_prototype.glb"

var camera: Camera3D = null
var view_mode: String = "desk" # "desk", "laptop_focus", "drawer", "tactical"
var tactical_view: bool = false

# 4 Camera Modes — True 3D Spatial Placement
var fp_pos: Vector3 = Vector3(0.0, 1.15, 3.46)
var fp_target: Vector3 = Vector3(0.0, 0.90, 2.50)
var fp_fov: float = 52.0

# Focus camera aligned 0.0° perpendicular to the MacBook Pro screen normal (zero trapezoid skew!)
var focus_pos: Vector3 = Vector3(0.036, 0.962, 3.278)
var focus_target: Vector3 = Vector3(0.036, 0.879, 2.851)
var focus_fov: float = 40.5

var drawer_pos: Vector3 = Vector3(0.0, 0.72, 3.54)
var drawer_target: Vector3 = Vector3(0.02, 0.54, 3.04)
var drawer_fov: float = 52.0

var tac_pos: Vector3 = Vector3(0.65, 5.25, 4.45)
var tac_target: Vector3 = Vector3(0.20, 0.25, -0.45)
var tac_fov: float = 50.0

# Smooth WASD / Right-Drag camera look / peek / pan offsets
var look_input_enabled: bool = false
var look_yaw_deg: float = 0.0
var look_pitch_deg: float = 0.0
var tac_pan_xz: Vector2 = Vector2.ZERO

# Physical 3D Device Nodes
var hero_macbook_3d: Node3D = null
var laptop_screen_mesh: MeshInstance3D = null
var laptop_screen_mat: StandardMaterial3D = null
const LAPTOP_SCREEN_W: float = 0.336
const LAPTOP_SCREEN_H: float = LAPTOP_SCREEN_W * 0.65

var drawer_phone_3d: Node3D = null
var phone_screen_mesh: MeshInstance3D = null
var phone_screen_mat: StandardMaterial3D = null
const PHONE_SCREEN_W: float = 0.104
const PHONE_SCREEN_H: float = 0.214

var teacher_rig: Node3D = null
var teacher_left_arm: Node3D = null
var teacher_right_arm: Node3D = null
var teacher_left_leg: Node3D = null
var teacher_right_leg: Node3D = null
var teacher_head_pivot: Node3D = null
var teacher_stun_ring: MeshInstance3D = null
var teacher_stun_ring_2: MeshInstance3D = null
var teacher_blazer_mat: StandardMaterial3D = null
var last_seen_attack_seq: int = 0

# 3D Overclock EMP Shockwave VFX
var emp_vfx_timer: float = 0.0
var emp_arc_mesh: MeshInstance3D = null
var emp_arc_mat: StandardMaterial3D = null
var emp_ring_mesh: MeshInstance3D = null
var emp_ring_mat: StandardMaterial3D = null
var emp_flash_light: OmniLight3D = null
var emp_dmg_label: Label3D = null
var emp_sparks: Array[MeshInstance3D] = []
var emp_spark_vels: Array[Vector3] = []
var emp_impact_pos: Vector3 = Vector3.ZERO
var camera_shake_timer: float = 0.0
var camera_settled: bool = true

var vision_cone_mesh: MeshInstance3D = null
var vision_cone_mat: StandardMaterial3D = null

var cable_strip_bar: MeshInstance3D = null
var cable_strip_mat: StandardMaterial3D = null
var cable_glow_light: OmniLight3D = null

var drawer_and_legs_rig: Node3D = null
var under_desk_light: OmniLight3D = null

var glb_loaded: bool = false
var hidden_static_nodes: Array[String] = []
var ceiling_nodes: Array[Node3D] = []
var hero_baked_nodes: Array[Node3D] = []
var room_pulse_time: float = 0.0


func _ready() -> void:
	_setup_lighting_and_env()
	_setup_camera()
	_load_classroom_model()
	_build_drawer_and_legs_rig()
	_build_hero_macbook_3d()
	_build_drawer_phone_3d()
	_build_animated_teacher_boss()
	_build_overclock_emp_vfx()
	_build_dynamic_vision_cone()
	_build_dynamic_cable_strip()
	_apply_mode_visibility()


func set_view_mode(mode: String) -> void:
	var m: String = mode
	if m == "desk_laptop":
		m = "desk"
	elif m == "drawer_phone":
		m = "drawer"
	if m != "desk" and m != "laptop_focus" and m != "drawer" and m != "tactical":
		return
	if view_mode != m:
		look_yaw_deg = 0.0
		look_pitch_deg = 0.0
		tac_pan_xz = Vector2.ZERO
	view_mode = m
	tactical_view = (m == "tactical")
	_apply_mode_visibility()


func set_look_enabled(flag: bool) -> void:
	look_input_enabled = flag


func set_look_offsets(yaw_deg: float, pitch_deg: float) -> void:
	if view_mode == "drawer":
		look_yaw_deg = clampf(yaw_deg, -34.0, 34.0)
		look_pitch_deg = clampf(pitch_deg, -20.0, 32.0)
	elif view_mode == "laptop_focus":
		look_yaw_deg = clampf(yaw_deg, -26.0, 26.0)
		look_pitch_deg = clampf(pitch_deg, -18.0, 18.0)
	else:
		# Allow full over-the-shoulder rear check (±148°) so you can catch teachers flanking behind your chair!
		look_yaw_deg = clampf(yaw_deg, -148.0, 148.0)
		look_pitch_deg = clampf(pitch_deg, -42.0, 30.0)


func add_mouse_look(delta_px: Vector2) -> void:
	set_look_offsets(look_yaw_deg + delta_px.x * 0.22, look_pitch_deg - delta_px.y * 0.18)


func reset_look() -> void:
	look_yaw_deg = 0.0
	look_pitch_deg = 0.0
	tac_pan_xz = Vector2.ZERO


func apply_wasd_step(dt: float, w: bool, a: bool, s: bool, d: bool) -> void:
	var ix: float = (1.0 if d else 0.0) - (1.0 if a else 0.0)
	var iy: float = (1.0 if w else 0.0) - (1.0 if s else 0.0)
	if view_mode == "tactical":
		tac_pan_xz.x = clampf(tac_pan_xz.x + ix * 3.2 * dt, -2.4, 2.4)
		tac_pan_xz.y = clampf(tac_pan_xz.y - iy * 3.2 * dt, -2.2, 2.2)
	elif view_mode == "drawer":
		look_yaw_deg = clampf(look_yaw_deg + ix * 68.0 * dt, -34.0, 34.0)
		look_pitch_deg = clampf(look_pitch_deg + iy * 56.0 * dt, -20.0, 32.0)
	elif view_mode == "laptop_focus":
		look_yaw_deg = clampf(look_yaw_deg + ix * 52.0 * dt, -26.0, 26.0)
		look_pitch_deg = clampf(look_pitch_deg + iy * 44.0 * dt, -18.0, 18.0)
	else:
		look_yaw_deg = clampf(look_yaw_deg + ix * 145.0 * dt, -148.0, 148.0)
		look_pitch_deg = clampf(look_pitch_deg + iy * 64.0 * dt, -42.0, 30.0)


func _compute_camera_pose() -> Dictionary:
	if view_mode == "tactical":
		var pan := Vector3(tac_pan_xz.x, 0.0, tac_pan_xz.y)
		return {"pos": tac_pos + pan, "target": tac_target + pan, "fov": tac_fov}
	elif view_mode == "drawer":
		var bd: Vector3 = (drawer_target - drawer_pos).normalized()
		var rd: Vector3 = bd.rotated(Vector3.UP, deg_to_rad(-look_yaw_deg))
		var ra: Vector3 = rd.cross(Vector3.UP).normalized()
		if ra.length_squared() < 0.001:
			ra = Vector3.RIGHT
		rd = rd.rotated(ra, deg_to_rad(look_pitch_deg))
		return {"pos": drawer_pos, "target": drawer_pos + rd * 2.0, "fov": drawer_fov}
	elif view_mode == "laptop_focus":
		var bdf: Vector3 = (focus_target - focus_pos).normalized()
		var rdf: Vector3 = bdf.rotated(Vector3.UP, deg_to_rad(-look_yaw_deg))
		var raf: Vector3 = rdf.cross(Vector3.UP).normalized()
		if raf.length_squared() < 0.001:
			raf = Vector3.RIGHT
		rdf = rdf.rotated(raf, deg_to_rad(look_pitch_deg))
		return {"pos": focus_pos, "target": focus_pos + rdf * 2.0, "fov": focus_fov}
	else:
		var x_lean: float = clampf(look_yaw_deg / 90.0, -1.0, 1.0) * 0.24
		var y_peek: float = clampf(look_pitch_deg / 30.0, 0.0, 1.0) * 0.14
		var p: Vector3 = fp_pos + Vector3(x_lean, y_peek, 0.0)
		var bds: Vector3 = (fp_target - fp_pos).normalized()
		var rds: Vector3 = bds.rotated(Vector3.UP, deg_to_rad(-look_yaw_deg))
		var ras: Vector3 = rds.cross(Vector3.UP).normalized()
		if ras.length_squared() < 0.001:
			ras = Vector3.RIGHT
		rds = rds.rotated(ras, deg_to_rad(look_pitch_deg))
		return {"pos": p, "target": p + rds * 4.0, "fov": fp_fov}


func set_tactical_view(flag: bool) -> void:
	set_view_mode("tactical" if flag else "desk")


func toggle_camera_view() -> bool:
	if view_mode == "tactical":
		set_view_mode("desk")
	else:
		set_view_mode("tactical")
	return tactical_view


func _apply_mode_visibility() -> void:
	for cn: Node3D in ceiling_nodes:
		if is_instance_valid(cn):
			cn.visible = (view_mode != "tactical")
	if drawer_and_legs_rig != null:
		drawer_and_legs_rig.visible = (view_mode != "tactical")
	if under_desk_light != null:
		under_desk_light.visible = (view_mode == "drawer") or (view_mode == "desk" and look_pitch_deg < -18.0)
	if hero_macbook_3d != null:
		hero_macbook_3d.visible = true
	if drawer_phone_3d != null:
		drawer_phone_3d.visible = (view_mode != "tactical")
	for hn: Node3D in hero_baked_nodes:
		if is_instance_valid(hn):
			hn.visible = false


func snap_camera_immediate() -> void:
	if camera == null:
		return
	var pose: Dictionary = _compute_camera_pose()
	camera.position = Vector3(pose["pos"])
	camera.fov = float(pose["fov"])
	camera.look_at(Vector3(pose["target"]), Vector3.UP)


func _setup_lighting_and_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.12, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.75, 0.84)
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	# Warm late-afternoon sunlight angled from left classroom windows with real soft shadows!
	var sun := DirectionalLight3D.new()
	sun.name = "ClassroomSun"
	sun.light_color = Color(1.0, 0.90, 0.74)
	sun.light_energy = 1.08
	sun.rotation_degrees = Vector3(-36.0, -56.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.03
	sun.shadow_opacity = 0.58
	add_child(sun)

	# Gentle neutral-cool sky bounce fill so shaded walls/desks stay rich and readable (never bleached!)
	var fill := OmniLight3D.new()
	fill.name = "CeilingFillLight"
	fill.position = Vector3(0.4, 2.65, -1.6)
	fill.light_color = Color(0.86, 0.91, 1.0)
	fill.light_energy = 0.17
	fill.omni_range = 13.0
	add_child(fill)
	var rear := fill.duplicate() as OmniLight3D
	rear.name="RearFillLight"
	rear.position.z=2.4
	add_child(rear)

	var board_fill := OmniLight3D.new()
	board_fill.name = "FrontBoardLight"
	board_fill.position = Vector3(0.0, 2.45, -2.8)
	board_fill.light_color = Color(0.98, 0.95, 0.88)
	board_fill.light_energy = 0.24
	board_fill.omni_range = 9.0
	add_child(board_fill)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.near = 0.06
	camera.far = 80.0
	add_child(camera)
	snap_camera_immediate()


func _load_classroom_model() -> void:
	if ResourceLoader.exists(GLB_PATH):
		var res: Resource = load(GLB_PATH)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			inst.name = "ClassroomGLB"
			add_child(inst)
			_prepare_glb_scene(inst)
			glb_loaded = true
			return

	var abs_path: String = ProjectSettings.globalize_path(GLB_PATH)
	if FileAccess.file_exists(abs_path):
		var gltf_doc := GLTFDocument.new()
		var gltf_state := GLTFState.new()
		var err: Error = gltf_doc.append_from_file(abs_path, gltf_state)
		if err == OK:
			var gen_root: Node = gltf_doc.generate_scene(gltf_state)
			if gen_root != null:
				gen_root.name = "ClassroomGLB_Runtime"
				add_child(gen_root)
				_prepare_glb_scene(gen_root)
				glb_loaded = true
				return
		else:
			push_warning("GLTFDocument failed err=%d for %s" % [err, abs_path])

	_build_fallback_classroom()


func _prepare_glb_scene(root: Node) -> void:
	# CRITICAL FIX: Strip imported Blender Cycles Watt lights (140W/45W) that blew out the floor to #FFFFFF!
	if root is Light3D:
		(root as Light3D).visible = false
		(root as Light3D).light_energy = 0.0
		hidden_static_nodes.append(root.name)
	elif root is Camera3D:
		(root as Camera3D).current = false

	var lower_name: String = root.name.to_lower()
	if lower_name.contains("ceiling") or lower_name.contains("roof") or lower_name.contains("lamp") or lower_name.contains("fixture"):
		if root is Node3D:
			ceiling_nodes.append(root as Node3D)

	# Hide ALL baked hero-desk clutter & original under-desk shelf so NOTHING clips our MacBook or Drawer iPhone!
	var hero_hide_keys: Array[String] = [
		"herolaptop", "herophone", "herochair", "heropower", "herobrick",
		"heronotebook", "heropen", "herostrip", "herotape", "herocable",
		"hero_laptop", "hero_phone", "hero_power", "hero_strip",
		"desk_0_3_shelf", "hero_shelf", "herodesk_shelf", "shelf_0_3"
	]
	for hk: String in hero_hide_keys:
		if lower_name.contains(hk):
			if root is Node3D:
				hero_baked_nodes.append(root as Node3D)
				(root as Node3D).visible = false
			break

	# Hide baked static Teacher Boss & Vision Cone meshes (keep TeacherPlatform!)
	var teacher_keys: Array[String] = ["teacher", "visioncone", "vision_cone", "patrolcone", "patrol_cone", "clipboard", "pointer"]
	if not lower_name.contains("platform"):
		for kw: String in teacher_keys:
			if lower_name.contains(kw):
				if root is Node3D:
					(root as Node3D).visible = false
					hidden_static_nodes.append(root.name)
				return

	# Restore rich warm architectural materials lost during Blender procedural->glTF export (eliminates pure #FFFFFF white blow-out!)
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if lower_name.contains("shelf") and mi.global_position.distance_to(Vector3(0.0, 0.58, 3.0)) < 0.85:
			hero_baked_nodes.append(mi)
			mi.visible = false
		elif lower_name.contains("floor"):
			mi.material_override = _make_oak_plank_material()
		elif lower_name.contains("platform"):
			var pmat := StandardMaterial3D.new()
			pmat.albedo_color = Color("7A5D41")
			pmat.roughness = 0.78
			mi.material_override = pmat
		elif lower_name.contains("top") or lower_name.contains("seat") or lower_name.contains("backrest") or (lower_name.contains("desk") and not lower_name.contains("leg") and not lower_name.contains("frame") and not lower_name.contains("shelf")):
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color("B8966B")
			bmat.roughness = 0.74
			mi.material_override = bmat
		elif lower_name.contains("wainscot"):
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color("6D8D8B")
			smat.roughness = 0.86
			mi.material_override = smat
		elif lower_name.contains("wall"):
			var wmat := StandardMaterial3D.new()
			wmat.albedo_color = Color("C9C3B4")
			wmat.roughness = 0.90
			mi.material_override = wmat

	for child: Node in root.get_children():
		_prepare_glb_scene(child)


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


func _build_drawer_and_legs_rig() -> void:
	drawer_and_legs_rig = Node3D.new()
	drawer_and_legs_rig.name = "DrawerAndLegsRig"
	drawer_and_legs_rig.position = Vector3(0.0, 0.0, 3.0)
	add_child(drawer_and_legs_rig)

	# Rich realistic materials (matte cloth, walnut drawer, brushed steel)
	var wood_walnut := StandardMaterial3D.new()
	wood_walnut.albedo_color = Color(0.24, 0.17, 0.11)
	wood_walnut.roughness = 0.78
	var wood_shelf := StandardMaterial3D.new()
	wood_shelf.albedo_color = Color(0.31, 0.23, 0.15)
	wood_shelf.roughness = 0.80
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.18, 0.20, 0.24)
	steel_mat.metallic = 0.50
	steel_mat.roughness = 0.48
	# Matte woven cotton trousers — zero plastic glare!
	var navy_cloth := StandardMaterial3D.new()
	navy_cloth.albedo_color = Color("162030")
	navy_cloth.roughness = 0.98
	navy_cloth.metallic = 0.0
	navy_cloth.metallic_specular = 0.08
	var navy_fold := StandardMaterial3D.new()
	navy_fold.albedo_color = Color("1B273A")
	navy_fold.roughness = 0.98
	navy_fold.metallic = 0.0
	navy_fold.metallic_specular = 0.06
	var sneaker_mat := StandardMaterial3D.new()
	sneaker_mat.albedo_color = Color(0.20, 0.22, 0.26)
	sneaker_mat.roughness = 0.86
	var sole_mat := StandardMaterial3D.new()
	sole_mat.albedo_color = Color(0.80, 0.81, 0.84)
	sole_mat.roughness = 0.78
	var book_blue := StandardMaterial3D.new()
	book_blue.albedo_color = Color(0.15, 0.30, 0.45)
	book_blue.roughness = 0.74
	var page_mat := StandardMaterial3D.new()
	page_mat.albedo_color = Color(0.88, 0.85, 0.79)
	page_mat.roughness = 0.90
	var note_tan := StandardMaterial3D.new()
	note_tan.albedo_color = Color(0.58, 0.41, 0.22)
	note_tan.roughness = 0.78
	var orange_cable := StandardMaterial3D.new()
	orange_cable.albedo_color = Color(0.92, 0.44, 0.12)
	orange_cable.roughness = 0.38

	# --- Under-Desk Open Drawer Cubby (Y ~ 0.53..0.73) ---
	var drawer := Node3D.new()
	drawer.name = "UnderDeskDrawer"
	drawer_and_legs_rig.add_child(drawer)

	_add_box_child(drawer, "DrawerTrayBottom", Vector3(0.0, 0.530, -0.02), Vector3(0.82, 0.018, 0.46), wood_shelf)
	_add_box_child(drawer, "DrawerSideL", Vector3(-0.41, 0.625, -0.02), Vector3(0.018, 0.18, 0.46), steel_mat)
	_add_box_child(drawer, "DrawerSideR", Vector3(0.41, 0.625, -0.02), Vector3(0.018, 0.18, 0.46), steel_mat)
	_add_box_child(drawer, "DrawerBack", Vector3(0.0, 0.625, -0.24), Vector3(0.82, 0.18, 0.018), steel_mat)
	_add_box_child(drawer, "DeskLipFront", Vector3(0.0, 0.735, 0.19), Vector3(0.90, 0.036, 0.046), wood_walnut)
	_add_box_child(drawer, "DeskLegL", Vector3(-0.45, 0.36, -0.18), Vector3(0.036, 0.72, 0.036), steel_mat)
	_add_box_child(drawer, "DeskLegR", Vector3(0.45, 0.36, -0.18), Vector3(0.036, 0.72, 0.036), steel_mat)

	# Stacked textbook, notebook & pen neatly tucked left inside the drawer
	var book := _add_box_child(drawer, "Textbook", Vector3(-0.25, 0.555, 0.01), Vector3(0.21, 0.028, 0.28), book_blue)
	book.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	var pages := _add_box_child(drawer, "TextbookPages", Vector3(-0.25, 0.555, 0.018), Vector3(0.198, 0.022, 0.27), page_mat)
	pages.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	var notebook := _add_box_child(drawer, "Notebook", Vector3(-0.21, 0.577, -0.03), Vector3(0.16, 0.014, 0.22), note_tan)
	notebook.rotation_degrees = Vector3(0.0, -8.0, 0.0)
	var pen := _add_box_child(drawer, "Pen", Vector3(0.26, 0.548, 0.04), Vector3(0.010, 0.010, 0.15), steel_mat)
	pen.rotation_degrees = Vector3(0.0, 24.0, 0.0)

	# --- Realistic Slim Seated Student Thighs, Knees & Sneakers ---
	var legs := Node3D.new()
	legs.name = "StudentLegsRig"
	drawer_and_legs_rig.add_child(legs)

	for side: float in [-1.0, 1.0]:
		var lx: float = side * 0.205
		var thigh := MeshInstance3D.new()
		var t_mesh := CapsuleMesh.new()
		t_mesh.radius = 0.078
		t_mesh.height = 0.84
		t_mesh.radial_segments = 24
		t_mesh.rings = 10
		thigh.mesh = t_mesh
		thigh.position = Vector3(lx, 0.385, 0.54)
		thigh.rotation_degrees = Vector3(92.0, -side * 4.5, 0.0)
		thigh.material_override = navy_cloth
		legs.add_child(thigh)

		var knee := MeshInstance3D.new()
		var k_mesh := SphereMesh.new()
		k_mesh.radius = 0.076
		k_mesh.height = 0.152
		knee.mesh = k_mesh
		knee.position = Vector3(lx + side * 0.010, 0.375, 0.13)
		knee.material_override = navy_fold
		legs.add_child(knee)

		var calf := MeshInstance3D.new()
		var c_mesh := CapsuleMesh.new()
		c_mesh.radius = 0.058
		c_mesh.height = 0.40
		calf.mesh = c_mesh
		calf.position = Vector3(lx + side * 0.012, 0.20, 0.11)
		calf.rotation_degrees = Vector3(-5.0, 0.0, 0.0)
		calf.material_override = navy_cloth
		legs.add_child(calf)

		_add_box_child(legs, "ShoeSole", Vector3(lx + side * 0.014, 0.015, 0.04), Vector3(0.105, 0.030, 0.24), sole_mat)
		_add_box_child(legs, "ShoeBody", Vector3(lx + side * 0.014, 0.052, 0.05), Vector3(0.096, 0.054, 0.21), sneaker_mat)

	# Grounded orange power cable snaking cleanly on the oak floor near your right sneaker
	var cable_seg1 := _add_box_child(drawer_and_legs_rig, "HeroCable1", Vector3(0.18, 0.012, -0.15), Vector3(0.018, 0.016, 0.80), orange_cable)
	cable_seg1.rotation_degrees = Vector3(0.0, 30.0, 0.0)
	var cable_seg2 := _add_box_child(drawer_and_legs_rig, "HeroCable2", Vector3(-0.06, 0.012, -0.32), Vector3(0.018, 0.016, 0.52), orange_cable)
	cable_seg2.rotation_degrees = Vector3(0.0, -46.0, 0.0)

	# Subtle warm under-desk shadow fill (never washes out the oak floor!)
	under_desk_light = OmniLight3D.new()
	under_desk_light.name = "UnderDeskFillLight"
	under_desk_light.position = Vector3(0.0, 0.50, 0.28)
	under_desk_light.light_color = Color(1.0, 0.91, 0.78)
	under_desk_light.light_energy = 0.28
	under_desk_light.omni_range = 1.8
	under_desk_light.visible = false
	drawer_and_legs_rig.add_child(under_desk_light)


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

	# High-res 1280x800 MacOSDesktop ViewportTexture QuadMesh!
	laptop_screen_mesh = MeshInstance3D.new()
	laptop_screen_mesh.name = "MacBookScreenQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(LAPTOP_SCREEN_W, LAPTOP_SCREEN_H)
	laptop_screen_mesh.mesh = qm
	laptop_screen_mesh.position = Vector3(0.0, 0.117, 0.0020)
	laptop_screen_mat = StandardMaterial3D.new()
	laptop_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	laptop_screen_mat.albedo_color = Color(1.0, 1.0, 1.0)
	laptop_screen_mat.cull_mode = BaseMaterial3D.CULL_BACK
	laptop_screen_mesh.material_override = laptop_screen_mat
	lid_pivot.add_child(laptop_screen_mesh)

	# Centered 3D Camera Notch + green active LED
	_add_box_child(lid_pivot, "CameraNotch", Vector3(0.0, 0.221, 0.0028), Vector3(0.042, 0.010, 0.0016), key_well)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color("45D882")
	led_mat.emission_enabled = true
	led_mat.emission = Color("45D882")
	led_mat.emission_energy_multiplier = 1.6
	_add_box_child(lid_pivot, "CamLED", Vector3(0.011, 0.221, 0.0038), Vector3(0.0026, 0.0026, 0.0008), led_mat)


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

	# Emissive OLED screen QuadMesh mapped with PhoneViewport (iOS 27 status + Signal Snake)
	phone_screen_mesh = MeshInstance3D.new()
	phone_screen_mesh.name = "PhoneScreenQuad"
	var pq := QuadMesh.new()
	pq.size = Vector2(PHONE_SCREEN_W, PHONE_SCREEN_H)
	phone_screen_mesh.mesh = pq
	phone_screen_mesh.position = Vector3(0.0, 0.0, 0.0002)
	phone_screen_mat = StandardMaterial3D.new()
	phone_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	phone_screen_mat.albedo_color = Color(1.0, 1.0, 1.0)
	phone_screen_mat.cull_mode = BaseMaterial3D.CULL_BACK
	phone_screen_mesh.material_override = phone_screen_mat
	drawer_phone_3d.add_child(phone_screen_mesh)

	# 1:1 Alpha-masked rounded iPhone 16 Pro Black Titanium bezel overlay (real curved corners + Dynamic Island + antenna bands!)
	var frame_tex: Texture2D = HudTheme.load_icon_tex("device_phone_frame.png")
	if frame_tex != null:
		var bezel_quad := MeshInstance3D.new()
		bezel_quad.name = "PhoneBezelOverlay"
		var bq := QuadMesh.new()
		bq.size = Vector2(PHONE_SCREEN_W * 1.113, PHONE_SCREEN_H * 1.055)
		bezel_quad.mesh = bq
		bezel_quad.position = Vector3(0.0, 0.0, 0.0014)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_texture = frame_tex
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.cull_mode = BaseMaterial3D.CULL_BACK
		bezel_quad.material_override = bmat
		drawer_phone_3d.add_child(bezel_quad)
	else:
		_add_box_child(drawer_phone_3d, "DynamicIsland", Vector3(0.0, 0.095, 0.0014), Vector3(0.030, 0.008, 0.0012), glass_dark)


func fit_macbook(profile: Dictionary) -> void:
	var scale_factor := float(profile.width_mm) / 352.0
	hero_macbook_3d.scale = Vector3.ONE * scale_factor
	var center := laptop_screen_mesh.global_position
	var normal := laptop_screen_mesh.global_basis.z.normalized()
	focus_target = center
	focus_pos = center + normal * (LAPTOP_SCREEN_H * scale_factor * 0.5 / (tan(deg_to_rad(focus_fov * 0.5)) * 0.78))


func set_laptop_viewport_tex(tex: Texture2D) -> void:
	if laptop_screen_mat != null:
		laptop_screen_mat.albedo_texture = tex


func set_phone_viewport_tex(tex: Texture2D) -> void:
	if phone_screen_mat != null:
		phone_screen_mat.albedo_texture = tex


func is_laptop_facing_camera() -> bool:
	if view_mode != "desk" and view_mode != "laptop_focus":
		return false
	# Only show flat 2D WebView2 when looking squarely straight-on & camera is settled;
	# the instant you rotate head (>1.2 deg), 3D MacBook screen renders live texture in true 3D perspective!
	return absf(look_yaw_deg) < 1.2 and absf(look_pitch_deg) < 1.2 and camera_settled


func project_laptop_subrect(norm_rect: Rect2) -> Rect2:
	if camera == null or laptop_screen_mesh == null:
		return Rect2()
	var hw: float = LAPTOP_SCREEN_W * 0.5
	var hh: float = LAPTOP_SCREEN_H * 0.5
	var x0: float = -hw + norm_rect.position.x * LAPTOP_SCREEN_W
	var x1: float = -hw + (norm_rect.position.x + norm_rect.size.x) * LAPTOP_SCREEN_W
	var y0: float = hh - norm_rect.position.y * LAPTOP_SCREEN_H
	var y1: float = hh - (norm_rect.position.y + norm_rect.size.y) * LAPTOP_SCREEN_H
	var tf: Transform3D = laptop_screen_mesh.global_transform
	var p_tl: Vector2 = camera.unproject_position(tf * Vector3(x0, y0, 0.0))
	var p_tr: Vector2 = camera.unproject_position(tf * Vector3(x1, y0, 0.0))
	var p_bl: Vector2 = camera.unproject_position(tf * Vector3(x0, y1, 0.0))
	var p_br: Vector2 = camera.unproject_position(tf * Vector3(x1, y1, 0.0))
	var min_x: float = minf(minf(p_tl.x, p_tr.x), minf(p_bl.x, p_br.x))
	var max_x: float = maxf(maxf(p_tl.x, p_tr.x), maxf(p_bl.x, p_br.x))
	var min_y: float = minf(minf(p_tl.y, p_tr.y), minf(p_bl.y, p_br.y))
	var max_y: float = maxf(maxf(p_tl.y, p_tr.y), maxf(p_bl.y, p_br.y))
	return Rect2(min_x, min_y, maxf(0.0, max_x - min_x), maxf(0.0, max_y - min_y))


func raycast_laptop_screen(screen_pos: Vector2) -> Vector2:
	return _raycast_quad_uv(screen_pos, laptop_screen_mesh, LAPTOP_SCREEN_W, LAPTOP_SCREEN_H)


func raycast_phone_screen(screen_pos: Vector2) -> Vector2:
	return _raycast_quad_uv(screen_pos, phone_screen_mesh, PHONE_SCREEN_W, PHONE_SCREEN_H)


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


func _build_fallback_classroom() -> void:
	var room := Node3D.new()
	room.name = "ProceduralClassroomFallback"
	add_child(room)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.46, 0.35, 0.24)
	fmat.roughness = 0.78
	_add_box_child(room, "Floor", Vector3(0.0, -0.05, 0.0), Vector3(10.0, 0.1, 10.0), fmat)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.76, 0.75, 0.70)
	wmat.roughness = 0.88
	_add_box_child(room, "FrontWall", Vector3(0.0, 1.8, -4.1), Vector3(10.0, 3.6, 0.2), wmat)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.11, 0.23, 0.17)
	bmat.roughness = 0.82
	_add_box_child(room, "Blackboard", Vector3(0.0, 1.75, -3.95), Vector3(4.8, 1.4, 0.08), bmat)


func _build_animated_teacher_boss() -> void:
	# Sculpted stylized 3D Teacher Boss (smooth CapsuleMesh limbs, sculpted head, glasses, blazer, clipboard & pointer)
	teacher_rig = Node3D.new()
	teacher_rig.name = "AnimatedTeacherBoss"
	teacher_rig.position = Vector3(1.15, 0.0, -1.35)
	add_child(teacher_rig)

	var blazer_mat := StandardMaterial3D.new()
	blazer_mat.albedo_color = Color("24344D")
	blazer_mat.roughness = 0.82
	teacher_blazer_mat = blazer_mat
	var lapel_mat := StandardMaterial3D.new()
	lapel_mat.albedo_color = Color("1B283C")
	lapel_mat.roughness = 0.76
	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = Color("ECEFF3")
	shirt_mat.roughness = 0.78
	var tie_mat := StandardMaterial3D.new()
	tie_mat.albedo_color = Color("B91C26")
	tie_mat.roughness = 0.65
	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color("1F242C")
	pants_mat.roughness = 0.88
	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color("12151A")
	shoe_mat.roughness = 0.42
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.89, 0.74, 0.62)
	skin_mat.roughness = 0.76
	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color("1D1F24")
	hair_mat.roughness = 0.80
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color("101318")
	frame_mat.metallic = 0.65
	frame_mat.roughness = 0.25
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.18, 0.26, 0.34, 0.65)
	lens_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lens_mat.roughness = 0.12
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.42, 0.28, 0.16)
	board_mat.roughness = 0.72
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.92, 0.91, 0.87)
	paper_mat.roughness = 0.86

	# Articulated smooth CapsuleMesh legs + dress shoes
	teacher_left_leg = _add_capsule_pivot(teacher_rig, "LeftLeg", Vector3(-0.11, 0.78, 0.0), 0.072, 0.74, Vector3(0, -0.37, 0), pants_mat)
	_add_box_child(teacher_left_leg, "ShoeL", Vector3(0.0, -0.74, 0.04), Vector3(0.11, 0.07, 0.22), shoe_mat)
	teacher_right_leg = _add_capsule_pivot(teacher_rig, "RightLeg", Vector3(0.11, 0.78, 0.0), 0.072, 0.74, Vector3(0, -0.37, 0), pants_mat)
	_add_box_child(teacher_right_leg, "ShoeR", Vector3(0.0, -0.74, 0.04), Vector3(0.11, 0.07, 0.22), shoe_mat)

	# Tailored torso blazer + shoulder caps + shirt V + crimson tie
	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.205
	tm.height = 0.72
	torso.mesh = tm
	torso.scale = Vector3(1.12, 1.0, 0.66)
	torso.position = Vector3(0.0, 1.12, 0.0)
	torso.material_override = blazer_mat
	teacher_rig.add_child(torso)

	_add_box_child(teacher_rig, "ShirtFront", Vector3(0.0, 1.19, 0.130), Vector3(0.14, 0.36, 0.025), shirt_mat)
	_add_box_child(teacher_rig, "Tie", Vector3(0.0, 1.16, 0.145), Vector3(0.046, 0.32, 0.016), tie_mat)
	var lapel_l := _add_box_child(teacher_rig, "LapelL", Vector3(-0.085, 1.24, 0.132), Vector3(0.06, 0.24, 0.022), lapel_mat)
	lapel_l.rotation_degrees = Vector3(0, 0, -14)
	var lapel_r := _add_box_child(teacher_rig, "LapelR", Vector3(0.085, 1.24, 0.132), Vector3(0.06, 0.24, 0.022), lapel_mat)
	lapel_r.rotation_degrees = Vector3(0, 0, 14)

	# Neck & sculpted head pivot (for subtle patrol glance!)
	teacher_head_pivot = Node3D.new()
	teacher_head_pivot.name = "HeadPivot"
	teacher_head_pivot.position = Vector3(0.0, 1.48, 0.0)
	teacher_rig.add_child(teacher_head_pivot)

	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.056
	nm.bottom_radius = 0.064
	nm.height = 0.11
	neck.mesh = nm
	neck.position = Vector3(0.0, 0.04, 0.0)
	neck.material_override = skin_mat
	teacher_head_pivot.add_child(neck)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.145
	hm.height = 0.31
	head.mesh = hm
	head.scale = Vector3(0.94, 1.04, 0.96)
	head.position = Vector3(0.0, 0.19, 0.0)
	head.material_override = skin_mat
	teacher_head_pivot.add_child(head)

	# Swept hair dome + sideburns
	var hair := MeshInstance3D.new()
	var hrm := SphereMesh.new()
	hrm.radius = 0.152
	hrm.height = 0.22
	hair.mesh = hrm
	hair.scale = Vector3(0.98, 0.88, 1.02)
	hair.position = Vector3(0.0, 0.25, -0.02)
	hair.material_override = hair_mat
	teacher_head_pivot.add_child(hair)

	# Twin framed rectangular glasses + stern eyebrows
	for gs: float in [-1.0, 1.0]:
		_add_box_child(teacher_head_pivot, "GlassFrame", Vector3(gs * 0.054, 0.20, 0.132), Vector3(0.078, 0.046, 0.012), frame_mat)
		_add_box_child(teacher_head_pivot, "GlassLens", Vector3(gs * 0.054, 0.20, 0.136), Vector3(0.064, 0.032, 0.006), lens_mat)
		var brow := _add_box_child(teacher_head_pivot, "Brow", Vector3(gs * 0.052, 0.242, 0.130), Vector3(0.066, 0.014, 0.012), hair_mat)
		brow.rotation_degrees = Vector3(0, 0, -gs * 8.0)
	_add_box_child(teacher_head_pivot, "GlassBridge", Vector3(0.0, 0.206, 0.134), Vector3(0.034, 0.010, 0.010), frame_mat)

	# Smooth CapsuleMesh arms holding pointer (left) & clipboard (right)
	teacher_left_arm = _add_capsule_pivot(teacher_rig, "LeftArm", Vector3(-0.26, 1.38, 0.0), 0.056, 0.54, Vector3(0, -0.24, 0), blazer_mat)
	var hand_l := MeshInstance3D.new()
	var hlm := SphereMesh.new()
	hlm.radius = 0.046
	hlm.height = 0.092
	hand_l.mesh = hlm
	hand_l.position = Vector3(0.0, -0.50, 0.02)
	hand_l.material_override = skin_mat
	teacher_left_arm.add_child(hand_l)
	var ptr_mat := StandardMaterial3D.new()
	ptr_mat.albedo_color = Color("B91C26")
	ptr_mat.roughness = 0.45
	var ptr := _add_box_child(teacher_left_arm, "Pointer", Vector3(0.0, -0.50, 0.26), Vector3(0.018, 0.018, 0.54), ptr_mat)
	ptr.rotation_degrees = Vector3(14.0, 0.0, 0.0)

	teacher_right_arm = _add_capsule_pivot(teacher_rig, "RightArm", Vector3(0.26, 1.38, 0.0), 0.056, 0.54, Vector3(0, -0.24, 0), blazer_mat)
	var clip := _add_box_child(teacher_right_arm, "Clipboard", Vector3(-0.02, -0.44, 0.17), Vector3(0.21, 0.28, 0.016), board_mat)
	clip.rotation_degrees = Vector3(-28.0, -14.0, 0.0)
	var sheet := _add_box_child(teacher_right_arm, "ClipSheet", Vector3(-0.02, -0.435, 0.180), Vector3(0.18, 0.24, 0.006), paper_mat)
	sheet.rotation_degrees = Vector3(-28.0, -14.0, 0.0)

	# Double counter-rotating electric stun rings (visible when hit by Overclock Attack)
	teacher_stun_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.22
	torus.outer_radius = 0.27
	teacher_stun_ring.mesh = torus
	teacher_stun_ring.position = Vector3(0.0, 1.94, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("FFB41E")
	smat.emission_enabled = true
	smat.emission = Color("FFB41E")
	smat.emission_energy_multiplier = 2.6
	teacher_stun_ring.material_override = smat
	teacher_stun_ring.visible = false
	teacher_rig.add_child(teacher_stun_ring)

	teacher_stun_ring_2 = MeshInstance3D.new()
	var torus2 := TorusMesh.new()
	torus2.inner_radius = 0.30
	torus2.outer_radius = 0.335
	teacher_stun_ring_2.mesh = torus2
	teacher_stun_ring_2.position = Vector3(0.0, 1.92, 0.0)
	teacher_stun_ring_2.rotation_degrees = Vector3(24.0, 0.0, 18.0)
	var smat2 := StandardMaterial3D.new()
	smat2.albedo_color = Color("5CE1FF")
	smat2.emission_enabled = true
	smat2.emission = Color("5CE1FF")
	smat2.emission_energy_multiplier = 2.8
	teacher_stun_ring_2.material_override = smat2
	teacher_stun_ring_2.visible = false
	teacher_rig.add_child(teacher_stun_ring_2)


func _build_overclock_emp_vfx() -> void:
	# 1. Jagged 3D EMP discharge arc from desk/strip to teacher
	emp_arc_mesh = MeshInstance3D.new()
	emp_arc_mesh.name = "OverclockEMPArc"
	emp_arc_mat = StandardMaterial3D.new()
	emp_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emp_arc_mat.albedo_color = Color("7CF6FF")
	emp_arc_mat.emission_enabled = true
	emp_arc_mat.emission = Color("5CE1FF")
	emp_arc_mat.emission_energy_multiplier = 4.5
	emp_arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	emp_arc_mesh.material_override = emp_arc_mat
	emp_arc_mesh.visible = false
	add_child(emp_arc_mesh)

	# 2. Expanding floor EMP shockwave torus ring
	emp_ring_mesh = MeshInstance3D.new()
	emp_ring_mesh.name = "OverclockEMPRing"
	var rt := TorusMesh.new()
	rt.inner_radius = 0.88
	rt.outer_radius = 1.0
	emp_ring_mesh.mesh = rt
	emp_ring_mat = StandardMaterial3D.new()
	emp_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emp_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	emp_ring_mat.albedo_color = Color(0.38, 0.90, 1.0, 0.92)
	emp_ring_mat.emission_enabled = true
	emp_ring_mat.emission = Color("FFB41E")
	emp_ring_mat.emission_energy_multiplier = 3.2
	emp_ring_mesh.material_override = emp_ring_mat
	emp_ring_mesh.visible = false
	add_child(emp_ring_mesh)

	# 3. Impact flash light illuminating the aisle
	emp_flash_light = OmniLight3D.new()
	emp_flash_light.name = "OverclockFlashLight"
	emp_flash_light.light_color = Color("7CF6FF")
	emp_flash_light.light_energy = 0.0
	emp_flash_light.omni_range = 6.5
	emp_flash_light.visible = false
	add_child(emp_flash_light)

	# 4. 16 exploding glowing 3D electric sparks
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color("FFE066")
	spark_mat.emission_enabled = true
	spark_mat.emission = Color("FFB41E")
	spark_mat.emission_energy_multiplier = 4.0
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.055, 0.055, 0.14)
	emp_sparks.clear()
	emp_spark_vels.clear()
	for i in range(16):
		var sp := MeshInstance3D.new()
		sp.mesh = sbox
		sp.material_override = spark_mat
		sp.visible = false
		add_child(sp)
		emp_sparks.append(sp)
		emp_spark_vels.append(Vector3.ZERO)

	# 5. Crisp 3D floating damage + stun popup right above teacher's head
	emp_dmg_label = Label3D.new()
	emp_dmg_label.name = "OverclockDamagePopup3D"
	emp_dmg_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	emp_dmg_label.no_depth_test = true
	emp_dmg_label.font_size = 56
	emp_dmg_label.pixel_size = 0.0042
	emp_dmg_label.modulate = Color("FFB41E")
	emp_dmg_label.outline_modulate = Color("050608")
	emp_dmg_label.outline_size = 10
	emp_dmg_label.visible = false
	add_child(emp_dmg_label)


func trigger_overclock_vfx(teacher_pos_xz: Vector2, dmg: float) -> void:
	emp_vfx_timer = 1.25
	camera_shake_timer = 0.30
	emp_impact_pos = Vector3(teacher_pos_xz.x, 1.18, teacher_pos_xz.y)
	if emp_ring_mesh != null:
		emp_ring_mesh.position = Vector3(teacher_pos_xz.x, 0.08, teacher_pos_xz.y)
		emp_ring_mesh.scale = Vector3(0.25, 1.0, 0.25)
		emp_ring_mesh.visible = true
	if emp_flash_light != null:
		emp_flash_light.position = emp_impact_pos + Vector3(0.0, 0.3, 0.0)
		emp_flash_light.light_energy = 5.5
		emp_flash_light.visible = true
	if emp_dmg_label != null:
		emp_dmg_label.text = "⚡ -%d HP · 过载眩晕!" % int(round(dmg))
		emp_dmg_label.position = Vector3(teacher_pos_xz.x, 2.20, teacher_pos_xz.y)
		emp_dmg_label.visible = true
	for i in range(emp_sparks.size()):
		var a: float = (TAU * float(i)) / float(emp_sparks.size()) + 0.17 * float(i % 3)
		var spd: float = 2.6 + float(i % 4) * 0.85
		emp_sparks[i].position = emp_impact_pos
		emp_sparks[i].visible = true
		emp_spark_vels[i] = Vector3(cos(a) * spd, 1.8 + float(i % 3) * 0.9, sin(a) * spd)
	_rebuild_emp_arc_mesh(Vector3(0.0, 0.88, 2.86), emp_impact_pos)


func _rebuild_emp_arc_mesh(start_p: Vector3, end_p: Vector3) -> void:
	if emp_arc_mesh == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 12
	var pts: Array[Vector3] = []
	for i in range(segs + 1):
		var u: float = float(i) / float(segs)
		var base_p: Vector3 = start_p.lerp(end_p, u)
		if i > 0 and i < segs:
			var jitter: float = 0.14 * sin(u * PI)
			base_p.x += sin(room_pulse_time * 47.0 + float(i) * 2.3) * jitter
			base_p.y += cos(room_pulse_time * 53.0 + float(i) * 1.9) * jitter
		pts.append(base_p)
	var half_w: float = 0.028
	for i in range(segs):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var up_v := Vector3(0.0, half_w, 0.0)
		var side_v := Vector3(half_w, 0.0, 0.0)
		st.add_vertex(p0 - up_v); st.add_vertex(p0 + up_v); st.add_vertex(p1 + up_v)
		st.add_vertex(p0 - up_v); st.add_vertex(p1 + up_v); st.add_vertex(p1 - up_v)
		st.add_vertex(p0 - side_v); st.add_vertex(p0 + side_v); st.add_vertex(p1 + side_v)
		st.add_vertex(p0 - side_v); st.add_vertex(p1 + side_v); st.add_vertex(p1 - side_v)
	emp_arc_mesh.mesh = st.commit()
	emp_arc_mesh.visible = true


func _build_dynamic_vision_cone() -> void:
	vision_cone_mesh = MeshInstance3D.new()
	vision_cone_mesh.name = "DynamicVisionCone"
	vision_cone_mesh.position = Vector3(1.15, 0.012, -1.35)

	vision_cone_mat = StandardMaterial3D.new()
	vision_cone_mat.albedo_color = Color(0.88, 0.20, 0.16, 0.24)
	vision_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vision_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vision_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vision_cone_mesh.material_override = vision_cone_mat
	add_child(vision_cone_mesh)
	_rebuild_vision_cone_geometry(3.4, 28.0)


func _rebuild_vision_cone_geometry(cone_range: float, half_angle_deg: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 20
	var start_a: float = deg_to_rad(-half_angle_deg)
	var end_a: float = deg_to_rad(half_angle_deg)
	for i in range(segs):
		var a0: float = lerpf(start_a, end_a, float(i) / float(segs))
		var a1: float = lerpf(start_a, end_a, float(i + 1) / float(segs))
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a0) * cone_range, 0.0, cos(a0) * cone_range))
		st.add_vertex(Vector3(sin(a1) * cone_range, 0.0, cos(a1) * cone_range))
	vision_cone_mesh.mesh = st.commit()


func _build_dynamic_cable_strip() -> void:
	# Sleek, grounded 1.6cm conduit indicator line along the right aisle (replaces ugly giant floating plank!)
	cable_strip_bar = MeshInstance3D.new()
	cable_strip_bar.name = "FloorCableStatusLine"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.022, 0.010, 2.45)
	cable_strip_bar.mesh = bm
	cable_strip_bar.position = Vector3(1.18, 0.008, 1.55)
	cable_strip_bar.rotation_degrees = Vector3(0.0, -20.0, 0.0)

	cable_strip_mat = StandardMaterial3D.new()
	cable_strip_mat.albedo_color = Color("45D882")
	cable_strip_mat.emission_enabled = true
	cable_strip_mat.emission = Color("45D882")
	cable_strip_mat.emission_energy_multiplier = 0.75
	cable_strip_bar.material_override = cable_strip_mat
	add_child(cable_strip_bar)

	cable_glow_light = OmniLight3D.new()
	cable_glow_light.position = Vector3(1.18, 0.14, 1.55)
	cable_glow_light.light_color = Color("45D882")
	cable_glow_light.light_energy = 0.18
	cable_glow_light.omni_range = 1.6
	add_child(cable_glow_light)


func sync_from_controller(ctrl: RoundController, dt: float) -> void:
	room_pulse_time += dt
	$CeilingFillLight.visible=ctrl.power_sim.output(1)
	$RearFillLight.visible=ctrl.power_sim.output(2)
	$FrontBoardLight.visible=ctrl.power_sim.output(3)

	if look_input_enabled:
		var w: bool = Input.is_key_pressed(KEY_W)
		var a: bool = Input.is_key_pressed(KEY_A)
		var s: bool = Input.is_key_pressed(KEY_S)
		var d: bool = Input.is_key_pressed(KEY_D)
		if w or a or s or d:
			apply_wasd_step(dt, w, a, s, d)

	if under_desk_light != null:
		under_desk_light.visible = (view_mode == "drawer") or (view_mode == "desk" and look_pitch_deg < -18.0)

	if camera != null:
		var pose: Dictionary = _compute_camera_pose()
		var target_pos: Vector3 = Vector3(pose["pos"])
		var target_look: Vector3 = Vector3(pose["target"])
		var target_fov: float = float(pose["fov"])
		var lerp_t: float = clampf(dt * 11.0, 0.0, 1.0)
		camera.position = camera.position.lerp(target_pos, lerp_t)
		camera.fov = lerpf(camera.fov, target_fov, lerp_t)
		var desired_xform: Transform3D = camera.global_transform.looking_at(target_look, Vector3.UP)
		camera.global_transform = camera.global_transform.interpolate_with(desired_xform, lerp_t)

		var pos_err: float = camera.position.distance_to(target_pos)
		var dir_dot: float = (-camera.global_transform.basis.z).dot((-desired_xform.basis.z))
		camera_settled = (pos_err < 0.015 and dir_dot > 0.9994 and camera_shake_timer <= 0.0)

		if camera_shake_timer > 0.0:
			camera_shake_timer = maxf(0.0, camera_shake_timer - dt)
			var amp: float = 0.022 * (camera_shake_timer / 0.30)
			camera.position += Vector3(
				sin(room_pulse_time * 68.0) * amp,
				cos(room_pulse_time * 82.0) * amp * 0.7,
				0.0
			)

	var t: TeacherAISim = ctrl.teacher_sim
	if t.attack_event_seq != last_seen_attack_seq:
		last_seen_attack_seq = t.attack_event_seq
		trigger_overclock_vfx(t.pos_xz, t.last_damage_taken)

	# Step 3D EMP shockwave arc, ring, sparks, flash light & floating damage popup
	if emp_vfx_timer > 0.0:
		emp_vfx_timer = maxf(0.0, emp_vfx_timer - dt)
		var u: float = 1.0 - (emp_vfx_timer / 1.25)
		if emp_arc_mesh != null:
			if u < 0.42:
				_rebuild_emp_arc_mesh(Vector3(0.0, 0.88, 2.86), Vector3(t.pos_xz.x, 1.18, t.pos_xz.y))
			else:
				emp_arc_mesh.visible = false
		if emp_ring_mesh != null and emp_ring_mat != null:
			var ring_u: float = clampf(u * 1.8, 0.0, 1.0)
			var rad: float = lerpf(0.28, 2.35, ring_u)
			emp_ring_mesh.scale = Vector3(rad, 1.0, rad)
			emp_ring_mat.albedo_color = Color(0.38, 0.90, 1.0, maxf(0.0, 0.92 * (1.0 - ring_u)))
			emp_ring_mesh.visible = ring_u < 0.98
		if emp_flash_light != null:
			emp_flash_light.light_energy = maxf(0.0, 5.5 * (1.0 - u * 2.4))
			emp_flash_light.visible = emp_flash_light.light_energy > 0.05
		if emp_dmg_label != null:
			emp_dmg_label.position = Vector3(t.pos_xz.x, 2.15 + u * 0.65, t.pos_xz.y)
			emp_dmg_label.modulate = Color(1.0, 0.72, 0.14, clampf(1.3 - u, 0.0, 1.0))
			emp_dmg_label.visible = emp_vfx_timer > 0.05
		for i in range(emp_sparks.size()):
			emp_spark_vels[i].y -= 7.8 * dt
			emp_sparks[i].position += emp_spark_vels[i] * dt
			emp_sparks[i].rotation += Vector3(7.0, 9.0, 5.0) * dt
			emp_sparks[i].visible = emp_vfx_timer > 0.35 and emp_sparks[i].position.y > 0.02
	else:
		if emp_arc_mesh != null:
			emp_arc_mesh.visible = false
		if emp_ring_mesh != null:
			emp_ring_mesh.visible = false
		if emp_flash_light != null:
			emp_flash_light.visible = false
		if emp_dmg_label != null:
			emp_dmg_label.visible = false
		for sp: MeshInstance3D in emp_sparks:
			sp.visible = false

	if teacher_rig != null:
		teacher_rig.rotation.y = t.yaw
		if teacher_blazer_mat != null:
			if t.hit_flash_timer > 0.0:
				var f_pulse: float = 0.5 + 0.5 * sin(room_pulse_time * 42.0)
				teacher_blazer_mat.emission_enabled = true
				teacher_blazer_mat.emission = Color("7CF6FF") if f_pulse > 0.5 else Color("FFB41E")
				teacher_blazer_mat.emission_energy_multiplier = 2.8 * (t.hit_flash_timer / 0.60)
			else:
				teacher_blazer_mat.emission_enabled = false

		if t.stun_timer > 0.0:
			# Dramatic hit-recoil & dizzy stagger pose: leans back, knees buckle, BOTH arms throw up to clutch head!
			var sway: float = sin(room_pulse_time * 13.0)
			teacher_rig.position = Vector3(t.pos_xz.x, -0.10 + absf(sway) * 0.03, t.pos_xz.y)
			teacher_rig.rotation.x = -0.22 + sway * 0.09
			teacher_rig.rotation.z = sway * 0.14
			if teacher_left_leg != null:
				teacher_left_leg.rotation.x = -0.25
			if teacher_right_leg != null:
				teacher_right_leg.rotation.x = 0.25
			if teacher_left_arm != null:
				teacher_left_arm.rotation.x = -2.15 + sway * 0.25
			if teacher_right_arm != null:
				teacher_right_arm.rotation.x = -2.05 - sway * 0.25
			if teacher_head_pivot != null:
				teacher_head_pivot.rotation.y = sin(room_pulse_time * 22.0) * 0.52
		elif t.is_crouching:
			# Bending down to yank the energized floor power strip!
			teacher_rig.position = Vector3(t.pos_xz.x, -0.26, t.pos_xz.y)
			teacher_rig.rotation.x = 0.34
			teacher_rig.rotation.z = 0.0
			if teacher_left_leg != null:
				teacher_left_leg.rotation.x = -0.35
			if teacher_right_leg != null:
				teacher_right_leg.rotation.x = 0.35
			if teacher_left_arm != null:
				teacher_left_arm.rotation.x = -0.65
			if teacher_right_arm != null:
				teacher_right_arm.rotation.x = -1.15 + sin(room_pulse_time * 12.0) * 0.18
			if teacher_head_pivot != null:
				teacher_head_pivot.rotation.y = 0.0
		else:
			teacher_rig.position = Vector3(t.pos_xz.x, 0.0, t.pos_xz.y)
			teacher_rig.rotation.x = 0.0
			teacher_rig.rotation.z = 0.0
			var stride: float = sin(t.walk_phase) * 0.44 if (ctrl.state == RoundController.State.PLAYING and t.is_moving) else 0.0
			if teacher_left_leg != null:
				teacher_left_leg.rotation.x = stride
			if teacher_right_leg != null:
				teacher_right_leg.rotation.x = -stride
			if teacher_left_arm != null:
				# Gesture with pointer while lecturing!
				teacher_left_arm.rotation.x = (-0.55 + sin(room_pulse_time * 3.2) * 0.22) if (t.behavior_state == "LECTURE" and not t.is_moving) else (-stride * 0.45)
			if teacher_right_arm != null:
				teacher_right_arm.rotation.x = stride * 0.25 - 0.14
			if teacher_head_pivot != null:
				teacher_head_pivot.rotation.y = sin(room_pulse_time * 1.4) * (0.28 if t.behavior_state == "LECTURE" else 0.12)

		if teacher_stun_ring != null:
			teacher_stun_ring.visible = t.stun_timer > 0.0
			if t.stun_timer > 0.0:
				teacher_stun_ring.rotation.y += dt * 5.8
		if teacher_stun_ring_2 != null:
			teacher_stun_ring_2.visible = t.stun_timer > 0.0
			if t.stun_timer > 0.0:
				teacher_stun_ring_2.rotation.y -= dt * 7.2

	if vision_cone_mesh != null:
		vision_cone_mesh.position = Vector3(t.pos_xz.x, 0.012, t.pos_xz.y)
		vision_cone_mesh.rotation.y = t.yaw
		_rebuild_vision_cone_geometry(t.vision_range, t.vision_half_angle_deg)
		var alert_alpha: float = 0.36 if t.seeing_player else 0.19
		var col: Color = Color(0.92, 0.12, 0.14, alert_alpha) if t.seeing_player else Color(0.94, 0.48, 0.14, alert_alpha)
		vision_cone_mat.albedo_color = col

	var p: PowerGridSim = ctrl.power_sim
	if cable_strip_mat != null and cable_glow_light != null:
		var pulse: float = 0.72 + 0.28 * sin(room_pulse_time * 5.0)
		var c: Color = Color("2A323C")
		var e: float = 0.08
		if p.trip_index in [0,5] or p.relay_open:
			c = Color("E2001A")
			e = 1.6 * pulse
		elif not p.power_supplied:
			c = Color("363E4A")
			e = 0.06
		elif p.warning:
			c = Color("FFB41E")
			e = 1.1 * pulse
		else:
			c = Color("45D882")
			e = 0.65
		cable_strip_mat.albedo_color = c
		cable_strip_mat.emission = c
		cable_strip_mat.emission_energy_multiplier = e
		cable_glow_light.light_color = c
		cable_glow_light.light_energy = e * 0.16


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


func _add_capsule_pivot(parent: Node3D, node_name: String, pivot_pos: Vector3, rad: float, h: float, offset: Vector3, mat: Material) -> Node3D:
	var piv := Node3D.new()
	piv.name = node_name
	piv.position = pivot_pos
	parent.add_child(piv)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = rad
	cm.height = h
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = offset
	mi.material_override = mat
	piv.add_child(mi)
	return piv
