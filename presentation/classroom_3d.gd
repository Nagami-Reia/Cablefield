class_name Classroom3D
extends Node3D

## Live 3D classroom scene: loads classroom_prototype.glb (with fallback), hides static teacher/cone,
## and drives an animated Teacher Boss, glowing dynamic Vision Cone, and floor cable load strip bar.

const GLB_PATH: String = "res://assets/models/gltf/classroom_prototype.glb"

var camera: Camera3D = null
var view_mode: String = "desk" # "desk", "laptop_focus", "drawer", "tactical"
var tactical_view: bool = false

# 4 Camera Modes — TRUE 3D Spatial Placement!
var fp_pos: Vector3 = Vector3(0.0, 1.18, 3.52)
var fp_target: Vector3 = Vector3(0.0, 0.90, 2.55)
var fp_fov: float = 52.0

var focus_pos: Vector3 = Vector3(0.0, 0.96, 3.30)
var focus_target: Vector3 = Vector3(0.0, 0.87, 2.86)
var focus_fov: float = 40.0

var drawer_pos: Vector3 = Vector3(0.0, 0.72, 3.60)
var drawer_target: Vector3 = Vector3(0.02, 0.54, 3.12)
var drawer_fov: float = 54.0

var tac_pos: Vector3 = Vector3(0.75, 5.3, 4.55)
var tac_target: Vector3 = Vector3(0.25, 0.25, -0.45)
var tac_fov: float = 52.0

# Smooth WASD camera look / peek / pan offsets
var look_input_enabled: bool = false
var look_yaw_deg: float = 0.0
var look_pitch_deg: float = 0.0
var tac_pan_xz: Vector2 = Vector2.ZERO

# Physical 3D Device Nodes
var hero_macbook_3d: Node3D = null
var laptop_screen_mesh: MeshInstance3D = null
var laptop_screen_mat: StandardMaterial3D = null
const LAPTOP_SCREEN_W: float = 0.336
const LAPTOP_SCREEN_H: float = 0.210

var drawer_phone_3d: Node3D = null
var phone_screen_mesh: MeshInstance3D = null
var phone_screen_mat: StandardMaterial3D = null
const PHONE_SCREEN_W: float = 0.110
const PHONE_SCREEN_H: float = 0.226

var teacher_rig: Node3D = null
var teacher_left_arm: Node3D = null
var teacher_right_arm: Node3D = null
var teacher_left_leg: Node3D = null
var teacher_right_leg: Node3D = null
var teacher_stun_ring: MeshInstance3D = null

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
		look_yaw_deg = clampf(yaw_deg, -58.0, 58.0)
		look_pitch_deg = clampf(pitch_deg, -42.0, 30.0)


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
		look_yaw_deg = clampf(look_yaw_deg + ix * 82.0 * dt, -58.0, 58.0)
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
		var x_lean: float = clampf(look_yaw_deg / 58.0, -1.0, 1.0) * 0.20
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
	env.background_color = Color(0.11, 0.16, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.85, 0.88)
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	# Warm classroom sunlight coming from left window side
	var sun := DirectionalLight3D.new()
	sun.name = "ClassroomSun"
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 0.62
	sun.rotation_degrees = Vector3(-42.0, -52.0, 0.0)
	sun.shadow_enabled = false
	add_child(sun)

	# Overhead ceiling fill light so interior never looks dark under gl_compatibility
	var fill := OmniLight3D.new()
	fill.name = "CeilingFillLight"
	fill.position = Vector3(0.0, 2.75, -0.2)
	fill.light_color = Color(0.96, 0.97, 1.0)
	fill.light_energy = 0.52
	fill.omni_range = 14.0
	add_child(fill)

	var fill_back := OmniLight3D.new()
	fill_back.name = "FrontBoardLight"
	fill_back.position = Vector3(0.0, 2.55, -2.5)
	fill_back.light_color = Color(1.0, 0.95, 0.86)
	fill_back.light_energy = 0.36
	fill_back.omni_range = 10.0
	add_child(fill_back)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.near = 0.08
	camera.far = 80.0
	add_child(camera)
	snap_camera_immediate()


func _load_classroom_model() -> void:
	# 1. Try standard imported resource if present
	if ResourceLoader.exists(GLB_PATH):
		var res: Resource = load(GLB_PATH)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			inst.name = "ClassroomGLB"
			add_child(inst)
			_hide_static_teacher_nodes(inst)
			glb_loaded = true
			print("CLASSROOM_GLB loaded via ResourceLoader; hidden=%s" % [str(hidden_static_nodes)])
			return

	# 2. Fallback: load raw .glb directly with GLTFDocument at runtime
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
				_hide_static_teacher_nodes(gen_root)
				glb_loaded = true
				print("CLASSROOM_GLB loaded via GLTFDocument; hidden=%s" % [str(hidden_static_nodes)])
				return
		else:
			push_warning("GLTFDocument failed err=%d for %s" % [err, abs_path])

	print("CLASSROOM_GLB fallback to procedural classroom")
	_build_fallback_classroom()


func _hide_static_teacher_nodes(root: Node) -> void:
	var keywords: Array[String] = ["teacher", "visioncone", "vision_cone", "patrolcone", "patrol_cone", "clipboard", "pointer"]
	var lower_name: String = root.name.to_lower()
	if lower_name.contains("ceiling") or lower_name.contains("roof") or lower_name.contains("lamp") or lower_name.contains("fixture"):
		if root is Node3D:
			ceiling_nodes.append(root as Node3D)
	if lower_name.contains("herolaptop") or lower_name.contains("herophone") or lower_name.contains("herochair") or lower_name.contains("hero_laptop") or lower_name.contains("hero_phone"):
		if root is Node3D:
			hero_baked_nodes.append(root as Node3D)
			(root as Node3D).visible = false
	if not lower_name.contains("platform"):
		for kw: String in keywords:
			if lower_name.contains(kw):
				if root is Node3D:
					(root as Node3D).visible = false
					hidden_static_nodes.append(root.name)
				return
	for child: Node in root.get_children():
		_hide_static_teacher_nodes(child)


func _build_drawer_and_legs_rig() -> void:
	drawer_and_legs_rig = Node3D.new()
	drawer_and_legs_rig.name = "DrawerAndLegsRig"
	# Centered accurately at the Hero Desk seat (Godot Y-up: X=0.0, Z~3.0)
	drawer_and_legs_rig.position = Vector3(0.0, 0.0, 3.0)
	add_child(drawer_and_legs_rig)

	# --- Materials ---
	var wood_dark := StandardMaterial3D.new()
	wood_dark.albedo_color = Color(0.28, 0.21, 0.14)
	wood_dark.roughness = 0.72
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.20, 0.22, 0.26)
	steel_mat.metallic = 0.55
	steel_mat.roughness = 0.45
	var navy_pants := StandardMaterial3D.new()
	navy_pants.albedo_color = Color("1E293B")
	navy_pants.roughness = 0.94
	navy_pants.metallic = 0.0
	var navy_crease := StandardMaterial3D.new()
	navy_crease.albedo_color = Color("243146")
	navy_crease.roughness = 0.94
	navy_crease.metallic = 0.0
	var sneaker_mat := StandardMaterial3D.new()
	sneaker_mat.albedo_color = Color(0.24, 0.26, 0.30)
	sneaker_mat.roughness = 0.78
	var sole_mat := StandardMaterial3D.new()
	sole_mat.albedo_color = Color(0.86, 0.87, 0.89)
	sole_mat.roughness = 0.7
	var book_cover := StandardMaterial3D.new()
	book_cover.albedo_color = Color(0.18, 0.36, 0.52)
	var page_mat := StandardMaterial3D.new()
	page_mat.albedo_color = Color(0.92, 0.90, 0.84)
	var note_cover := StandardMaterial3D.new()
	note_cover.albedo_color = Color(0.68, 0.48, 0.24)
	var orange_cable := StandardMaterial3D.new()
	orange_cable.albedo_color = Color(0.94, 0.48, 0.14)
	orange_cable.emission_enabled = true
	orange_cable.emission = Color(0.94, 0.48, 0.14)
	orange_cable.emission_energy_multiplier = 0.35

	# --- Under-Desk Open Drawer Cubby (Y ~ 0.54..0.72) ---
	var drawer := Node3D.new()
	drawer.name = "UnderDeskDrawer"
	drawer_and_legs_rig.add_child(drawer)

	# Bottom shelf, left/right steel walls, back plate, front lip rim
	_add_box_child(drawer, "DrawerTrayBottom", Vector3(0.0, 0.56, -0.02), Vector3(0.84, 0.02, 0.46), wood_dark)
	_add_box_child(drawer, "DrawerSideL", Vector3(-0.42, 0.635, -0.02), Vector3(0.02, 0.14, 0.46), steel_mat)
	_add_box_child(drawer, "DrawerSideR", Vector3(0.42, 0.635, -0.02), Vector3(0.02, 0.14, 0.46), steel_mat)
	_add_box_child(drawer, "DrawerBack", Vector3(0.0, 0.635, -0.24), Vector3(0.84, 0.14, 0.02), steel_mat)
	_add_box_child(drawer, "DeskLipFront", Vector3(0.0, 0.725, 0.18), Vector3(0.92, 0.04, 0.05), wood_dark)
	# Desk steel legs framing the open floor & sneakers
	_add_box_child(drawer, "DeskLegL", Vector3(-0.46, 0.36, -0.18), Vector3(0.04, 0.72, 0.04), steel_mat)
	_add_box_child(drawer, "DeskLegR", Vector3(0.46, 0.36, -0.18), Vector3(0.04, 0.72, 0.04), steel_mat)

	# Tilted school textbook & notebook + pen inside left side of drawer tray
	var book := _add_box_child(drawer, "Textbook", Vector3(-0.27, 0.59, 0.02), Vector3(0.22, 0.032, 0.29), book_cover)
	book.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	var pages := _add_box_child(drawer, "TextbookPages", Vector3(-0.27, 0.59, 0.028), Vector3(0.208, 0.024, 0.28), page_mat)
	pages.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	var notebook := _add_box_child(drawer, "Notebook", Vector3(-0.22, 0.612, -0.04), Vector3(0.17, 0.016, 0.23), note_cover)
	notebook.rotation_degrees = Vector3(0.0, -9.0, 0.0)
	var pen := _add_box_child(drawer, "Pen", Vector3(0.28, 0.582, 0.05), Vector3(0.012, 0.012, 0.16), steel_mat)
	pen.rotation_degrees = Vector3(0.0, 26.0, 0.0)

	# --- Seated Student Thighs, Knees & Lower Legs (StudentLegsRig) ---
	var legs := Node3D.new()
	legs.name = "StudentLegsRig"
	drawer_and_legs_rig.add_child(legs)

	for side: float in [-1.0, 1.0]:
		var lx: float = side * 0.22
		# Smooth CapsuleMesh thigh extending far back behind camera hip point (no flat end cap!)
		var thigh := MeshInstance3D.new()
		var t_mesh := CapsuleMesh.new()
		t_mesh.radius = 0.098
		t_mesh.height = 0.86
		t_mesh.radial_segments = 24
		t_mesh.rings = 10
		thigh.mesh = t_mesh
		thigh.position = Vector3(lx, 0.40, 0.56)
		thigh.rotation_degrees = Vector3(93.0, -side * 5.0, 0.0)
		thigh.material_override = navy_pants
		legs.add_child(thigh)

		# Knee cap (subtle matte cloth shading)
		var knee := MeshInstance3D.new()
		var k_mesh := SphereMesh.new()
		k_mesh.radius = 0.094
		k_mesh.height = 0.188
		knee.mesh = k_mesh
		knee.position = Vector3(lx + side * 0.014, 0.39, 0.14)
		knee.material_override = navy_crease
		legs.add_child(knee)

		# Calf descending cleanly to floor
		var calf := MeshInstance3D.new()
		var c_mesh := CapsuleMesh.new()
		c_mesh.radius = 0.068
		c_mesh.height = 0.42
		calf.mesh = c_mesh
		calf.position = Vector3(lx + side * 0.016, 0.21, 0.11)
		calf.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
		calf.material_override = navy_pants
		legs.add_child(calf)

		# Dark-gray canvas sneaker with white sole resting cleanly at Y=0.0
		_add_box_child(legs, "ShoeSole", Vector3(lx + side * 0.018, 0.016, 0.04), Vector3(0.115, 0.032, 0.25), sole_mat)
		_add_box_child(legs, "ShoeBody", Vector3(lx + side * 0.018, 0.056, 0.05), Vector3(0.105, 0.058, 0.22), sneaker_mat)

	# Visible unauthorized orange floor power cable snaking right under desk past right sneaker on REAL oak floor
	var cable_seg1 := _add_box_child(drawer_and_legs_rig, "HeroCable1", Vector3(0.18, 0.015, -0.18), Vector3(0.024, 0.024, 0.85), orange_cable)
	cable_seg1.rotation_degrees = Vector3(0.0, 32.0, 0.0)
	var cable_seg2 := _add_box_child(drawer_and_legs_rig, "HeroCable2", Vector3(-0.08, 0.015, -0.34), Vector3(0.024, 0.024, 0.56), orange_cable)
	cable_seg2.rotation_degrees = Vector3(0.0, -48.0, 0.0)

	# Soft subtle warm under-desk fill light (no blown-out white floor!)
	under_desk_light = OmniLight3D.new()
	under_desk_light.name = "UnderDeskFillLight"
	under_desk_light.position = Vector3(0.0, 0.48, 0.36)
	under_desk_light.light_color = Color(1.0, 0.93, 0.84)
	under_desk_light.light_energy = 0.45
	under_desk_light.omni_range = 2.0
	under_desk_light.visible = false
	drawer_and_legs_rig.add_child(under_desk_light)


func _build_hero_macbook_3d() -> void:
	# Physical 3D MacBook Pro 14" Space Black sitting squarely ON the wooden classroom desk!
	hero_macbook_3d = Node3D.new()
	hero_macbook_3d.name = "HeroMacBook3D"
	hero_macbook_3d.position = Vector3(0.0, 0.76, 2.98)
	add_child(hero_macbook_3d)

	var space_black := StandardMaterial3D.new()
	space_black.albedo_color = Color("1D2127")
	space_black.metallic = 0.72
	space_black.roughness = 0.34
	var key_dark := StandardMaterial3D.new()
	key_dark.albedo_color = Color("0B0D10")
	key_dark.roughness = 0.65
	var trackpad_mat := StandardMaterial3D.new()
	trackpad_mat.albedo_color = Color("16191E")
	trackpad_mat.metallic = 0.45
	trackpad_mat.roughness = 0.30
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color("2A2E35")
	cord_mat.roughness = 0.78

	# Base deck
	_add_box_child(hero_macbook_3d, "BaseDeck", Vector3(0.0, 0.006, 0.01), Vector3(0.35, 0.012, 0.24), space_black)
	_add_box_child(hero_macbook_3d, "KeyboardWell", Vector3(0.0, 0.0125, -0.025), Vector3(0.30, 0.002, 0.115), key_dark)
	_add_box_child(hero_macbook_3d, "Trackpad", Vector3(0.0, 0.0125, 0.072), Vector3(0.115, 0.002, 0.074), trackpad_mat)
	# Subtle thumb scoop on front lip
	_add_box_child(hero_macbook_3d, "ThumbScoop", Vector3(0.0, 0.007, 0.13), Vector3(0.068, 0.005, 0.006), key_dark)
	# USB-C power cord leading off left edge
	_add_box_child(hero_macbook_3d, "MagSafeCord", Vector3(-0.22, 0.005, -0.04), Vector3(0.11, 0.006, 0.008), cord_mat)

	# Hinged Display Lid angled ~102° open facing the seated student (+Z)
	var lid_pivot := Node3D.new()
	lid_pivot.name = "LidPivot"
	lid_pivot.position = Vector3(0.0, 0.012, -0.108)
	lid_pivot.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	hero_macbook_3d.add_child(lid_pivot)

	# Lid aluminum back & black bezel
	_add_box_child(lid_pivot, "LidShell", Vector3(0.0, 0.116, -0.003), Vector3(0.352, 0.228, 0.006), space_black)
	_add_box_child(lid_pivot, "Bezel", Vector3(0.0, 0.116, 0.0005), Vector3(0.344, 0.220, 0.002), key_dark)

	# Front-facing emissive QuadMesh screen mapped with live MacOSDesktop ViewportTexture!
	laptop_screen_mesh = MeshInstance3D.new()
	laptop_screen_mesh.name = "MacBookScreenQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(LAPTOP_SCREEN_W, LAPTOP_SCREEN_H)
	laptop_screen_mesh.mesh = qm
	laptop_screen_mesh.position = Vector3(0.0, 0.118, 0.0022)
	laptop_screen_mat = StandardMaterial3D.new()
	laptop_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	laptop_screen_mat.albedo_color = Color(1.0, 1.0, 1.0)
	laptop_screen_mat.cull_mode = BaseMaterial3D.CULL_BACK
	laptop_screen_mesh.material_override = laptop_screen_mat
	lid_pivot.add_child(laptop_screen_mesh)

	# Centered 3D Camera Notch + green LED right on top edge of screen
	_add_box_child(lid_pivot, "CameraNotch", Vector3(0.0, 0.219, 0.0032), Vector3(0.042, 0.011, 0.002), key_dark)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color("45D882")
	led_mat.emission_enabled = true
	led_mat.emission = Color("45D882")
	led_mat.emission_energy_multiplier = 2.0
	_add_box_child(lid_pivot, "CamLED", Vector3(0.011, 0.219, 0.0044), Vector3(0.003, 0.003, 0.001), led_mat)


func _build_drawer_phone_3d() -> void:
	# Physical 3D iPhone 16 Pro Black Titanium resting cleanly INSIDE the open wooden desk drawer!
	drawer_phone_3d = Node3D.new()
	drawer_phone_3d.name = "DrawerPhone3D"
	# Positioned cleanly inside the open drawer mouth beside blue/tan textbooks, 100% visible below desk lip!
	drawer_phone_3d.position = Vector3(0.02, 0.595, 3.25)
	drawer_phone_3d.rotation_degrees = Vector3(-42.0, -2.0, 0.0)
	drawer_phone_3d.scale = Vector3(0.84, 0.84, 0.84)
	add_child(drawer_phone_3d)

	var ti_mat := StandardMaterial3D.new()
	ti_mat.albedo_color = Color("252930")
	ti_mat.metallic = 0.78
	ti_mat.roughness = 0.30
	var glass_dark := StandardMaterial3D.new()
	glass_dark.albedo_color = Color("040507")
	glass_dark.roughness = 0.25

	# Titanium chassis & thin bezel
	_add_box_child(drawer_phone_3d, "PhoneBody", Vector3(0.0, 0.0, -0.005), Vector3(0.118, 0.236, 0.010), ti_mat)
	_add_box_child(drawer_phone_3d, "PhoneBezel", Vector3(0.0, 0.0, 0.0006), Vector3(0.113, 0.230, 0.002), glass_dark)
	# Side buttons
	_add_box_child(drawer_phone_3d, "ActionBtn", Vector3(-0.060, 0.065, -0.004), Vector3(0.003, 0.016, 0.004), ti_mat)
	_add_box_child(drawer_phone_3d, "VolUp", Vector3(-0.060, 0.036, -0.004), Vector3(0.003, 0.022, 0.004), ti_mat)
	_add_box_child(drawer_phone_3d, "PowerBtn", Vector3(0.060, 0.042, -0.004), Vector3(0.003, 0.028, 0.004), ti_mat)

	# Front-facing emissive QuadMesh screen mapped with live PhoneNeonSnake ViewportTexture!
	phone_screen_mesh = MeshInstance3D.new()
	phone_screen_mesh.name = "PhoneScreenQuad"
	var pq := QuadMesh.new()
	pq.size = Vector2(PHONE_SCREEN_W, PHONE_SCREEN_H)
	phone_screen_mesh.mesh = pq
	phone_screen_mesh.position = Vector3(0.0, 0.0, 0.0022)
	phone_screen_mat = StandardMaterial3D.new()
	phone_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	phone_screen_mat.albedo_color = Color(1.0, 1.0, 1.0)
	phone_screen_mat.cull_mode = BaseMaterial3D.CULL_BACK
	phone_screen_mesh.material_override = phone_screen_mat
	drawer_phone_3d.add_child(phone_screen_mesh)

	# Dynamic Island pill
	_add_box_child(drawer_phone_3d, "DynamicIsland", Vector3(0.0, 0.100, 0.0032), Vector3(0.032, 0.009, 0.0015), glass_dark)


func set_laptop_viewport_tex(tex: Texture2D) -> void:
	if laptop_screen_mat != null:
		laptop_screen_mat.albedo_texture = tex


func set_phone_viewport_tex(tex: Texture2D) -> void:
	if phone_screen_mat != null:
		phone_screen_mat.albedo_texture = tex


func is_laptop_facing_camera() -> bool:
	if view_mode != "desk" and view_mode != "laptop_focus":
		return false
	return absf(look_yaw_deg) < 22.0 and absf(look_pitch_deg) < 18.0


func project_laptop_subrect(norm_rect: Rect2) -> Rect2:
	if camera == null or laptop_screen_mesh == null:
		return Rect2()
	var hw: float = LAPTOP_SCREEN_W * 0.5
	var hh: float = LAPTOP_SCREEN_H * 0.5
	# Convert normalized [0..1] top-left UV rect into QuadMesh local coordinates (+Y up, -X left)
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

	# Floor
	var floor_mesh := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(10.0, 0.1, 10.0)
	floor_mesh.mesh = fbox
	floor_mesh.position = Vector3(0.0, -0.05, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.56, 0.44, 0.30)
	floor_mesh.material_override = fmat
	room.add_child(floor_mesh)

	# Back/front walls
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.84, 0.83, 0.78)

	var front_wall := MeshInstance3D.new()
	var fw := BoxMesh.new()
	fw.size = Vector3(10.0, 3.6, 0.2)
	front_wall.mesh = fw
	front_wall.position = Vector3(0.0, 1.8, -4.1)
	front_wall.material_override = wmat
	room.add_child(front_wall)

	# Blackboard
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4.8, 1.4, 0.08)
	board.mesh = bm
	board.position = Vector3(0.0, 1.75, -3.95)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.11, 0.24, 0.18)
	board.material_override = bmat
	room.add_child(board)


func _build_animated_teacher_boss() -> void:
	teacher_rig = Node3D.new()
	teacher_rig.name = "AnimatedTeacherBoss"
	teacher_rig.position = Vector3(1.15, 0.0, -1.35)
	add_child(teacher_rig)

	var blazer_mat := StandardMaterial3D.new()
	blazer_mat.albedo_color = Color(0.18, 0.28, 0.46)
	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = Color(0.95, 0.96, 0.98)
	var tie_mat := StandardMaterial3D.new()
	tie_mat.albedo_color = Color(0.86, 0.18, 0.20)
	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.24, 0.26, 0.30)
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.90, 0.75, 0.62)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.09, 0.11)
	var clip_mat := StandardMaterial3D.new()
	clip_mat.albedo_color = Color(0.82, 0.85, 0.88)

	# Legs
	teacher_left_leg = _add_box_pivot(teacher_rig, "LeftLeg", Vector3(-0.12, 0.78, 0.0), Vector3(0.16, 0.78, 0.16), Vector3(0, -0.39, 0), pants_mat)
	teacher_right_leg = _add_box_pivot(teacher_rig, "RightLeg", Vector3(0.12, 0.78, 0.0), Vector3(0.16, 0.78, 0.16), Vector3(0, -0.39, 0), pants_mat)

	# Torso blazer
	_add_box_child(teacher_rig, "Torso", Vector3(0.0, 1.12, 0.0), Vector3(0.50, 0.68, 0.26), blazer_mat)
	_add_box_child(teacher_rig, "ShirtFront", Vector3(0.0, 1.17, 0.132), Vector3(0.18, 0.44, 0.02), shirt_mat)
	_add_box_child(teacher_rig, "Tie", Vector3(0.0, 1.14, 0.145), Vector3(0.06, 0.38, 0.02), tie_mat)

	# Head + glasses
	_add_box_child(teacher_rig, "Head", Vector3(0.0, 1.66, 0.0), Vector3(0.32, 0.34, 0.30), skin_mat)
	_add_box_child(teacher_rig, "Hair", Vector3(0.0, 1.81, -0.01), Vector3(0.34, 0.10, 0.32), glass_mat)
	_add_box_child(teacher_rig, "Glasses", Vector3(0.0, 1.68, 0.16), Vector3(0.26, 0.07, 0.03), glass_mat)

	# Arms with clipboard (right) & pointer (left)
	teacher_left_arm = _add_box_pivot(teacher_rig, "LeftArm", Vector3(-0.32, 1.38, 0.0), Vector3(0.13, 0.56, 0.13), Vector3(0, -0.24, 0), blazer_mat)
	teacher_right_arm = _add_box_pivot(teacher_rig, "RightArm", Vector3(0.32, 1.38, 0.0), Vector3(0.13, 0.56, 0.13), Vector3(0, -0.24, 0), blazer_mat)
	_add_box_child(teacher_right_arm, "Clipboard", Vector3(0.0, -0.45, 0.14), Vector3(0.24, 0.30, 0.03), clip_mat)
	_add_box_child(teacher_left_arm, "Pointer", Vector3(0.0, -0.46, 0.28), Vector3(0.03, 0.03, 0.56), tie_mat)

	# Stun ring (visible only when stunned)
	teacher_stun_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.32
	teacher_stun_ring.mesh = torus
	teacher_stun_ring.position = Vector3(0.0, 2.02, 0.0)
	var stun_mat := StandardMaterial3D.new()
	stun_mat.albedo_color = Color(0.0, 0.90, 1.0)
	stun_mat.emission_enabled = true
	stun_mat.emission = Color(0.0, 0.90, 1.0)
	stun_mat.emission_energy_multiplier = 2.6
	teacher_stun_ring.material_override = stun_mat
	teacher_stun_ring.visible = false
	teacher_rig.add_child(teacher_stun_ring)


func _build_dynamic_vision_cone() -> void:
	vision_cone_mesh = MeshInstance3D.new()
	vision_cone_mesh.name = "DynamicVisionCone"
	vision_cone_mat = StandardMaterial3D.new()
	vision_cone_mat.albedo_color = Color(1.0, 0.55, 0.18, 0.36)
	vision_cone_mat.emission_enabled = true
	vision_cone_mat.emission = Color(1.0, 0.50, 0.12)
	vision_cone_mat.emission_energy_multiplier = 0.9
	vision_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vision_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vision_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vision_cone_mesh.material_override = vision_cone_mat
	vision_cone_mesh.position = Vector3(0.0, 0.06, 0.0)
	teacher_rig.add_child(vision_cone_mesh)
	_rebuild_cone_geometry(3.2, 28.0)


func _rebuild_cone_geometry(range_m: float, half_angle_deg: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 18
	var half_rad: float = deg_to_rad(half_angle_deg)
	var apex := Vector3.ZERO
	for i in range(segs):
		var a0: float = lerpf(-half_rad, half_rad, float(i) / float(segs))
		var a1: float = lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
		var p0 := Vector3(sin(a0) * range_m, 0.0, cos(a0) * range_m)
		var p1 := Vector3(sin(a1) * range_m, 0.0, cos(a1) * range_m)
		st.add_vertex(apex)
		st.add_vertex(p0)
		st.add_vertex(p1)
	vision_cone_mesh.mesh = st.commit()


func _build_dynamic_cable_strip() -> void:
	cable_strip_bar = MeshInstance3D.new()
	cable_strip_bar.name = "DynamicFloorCableStrip"
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.06, 2.35)
	cable_strip_bar.mesh = box
	cable_strip_bar.position = Vector3(1.25, 0.05, 1.35)
	cable_strip_mat = StandardMaterial3D.new()
	cable_strip_mat.albedo_color = Color(0.06, 0.85, 0.56)
	cable_strip_mat.emission_enabled = true
	cable_strip_mat.emission = Color(0.06, 0.85, 0.56)
	cable_strip_mat.emission_energy_multiplier = 1.8
	cable_strip_bar.material_override = cable_strip_mat
	add_child(cable_strip_bar)

	cable_glow_light = OmniLight3D.new()
	cable_glow_light.position = Vector3(1.25, 0.35, 1.35)
	cable_glow_light.omni_range = 3.2
	cable_glow_light.light_energy = 1.1
	cable_glow_light.light_color = Color(0.06, 0.85, 0.56)
	add_child(cable_glow_light)


func sync_from_controller(ctrl: RoundController, dt: float) -> void:
	room_pulse_time += dt

	# Real-time WASD head look / peek / tactical pan when PLAYING
	if look_input_enabled:
		apply_wasd_step(
			dt,
			Input.is_key_pressed(KEY_W),
			Input.is_key_pressed(KEY_A),
			Input.is_key_pressed(KEY_S),
			Input.is_key_pressed(KEY_D)
		)

	# Smooth camera transition across 3 immersion modes
	if camera != null:
		var pose: Dictionary = _compute_camera_pose()
		camera.position = camera.position.lerp(Vector3(pose["pos"]), clampf(dt * 8.0, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, float(pose["fov"]), clampf(dt * 8.0, 0.0, 1.0))
		camera.look_at(Vector3(pose["target"]), Vector3.UP)

	# Sync Teacher Boss
	var t_sim: TeacherAISim = ctrl.teacher_sim
	if teacher_rig != null:
		teacher_rig.position = Vector3(t_sim.pos_xz.x, 0.0, t_sim.pos_xz.y)
		teacher_rig.rotation.y = t_sim.yaw
		var swing: float = sin(t_sim.walk_phase) * 0.32 if t_sim.stun_timer <= 0.0 else 0.0
		teacher_left_leg.rotation.x = swing
		teacher_right_leg.rotation.x = -swing
		teacher_left_arm.rotation.x = -swing * 0.65 - 0.15
		teacher_right_arm.rotation.x = swing * 0.35 - 0.45
		teacher_stun_ring.visible = t_sim.stun_timer > 0.0
		if teacher_stun_ring.visible:
			teacher_stun_ring.rotation.y += dt * 6.0

		# Update vision cone geometry/color
		if vision_cone_mesh != null:
			vision_cone_mesh.visible = t_sim.stun_timer <= 0.0
			_rebuild_cone_geometry(t_sim.vision_range, t_sim.vision_half_angle_deg)
			if t_sim.seeing_player or t_sim.suspicion >= 55.0:
				var pulse: float = 0.45 + 0.18 * sin(room_pulse_time * 12.0)
				vision_cone_mat.albedo_color = Color(0.98, 0.20, 0.18, pulse)
				vision_cone_mat.emission = Color(1.0, 0.18, 0.14)
			elif t_sim.suspicion >= 20.0:
				vision_cone_mat.albedo_color = Color(1.0, 0.72, 0.14, 0.38)
				vision_cone_mat.emission = Color(1.0, 0.68, 0.10)
			else:
				vision_cone_mat.albedo_color = Color(1.0, 0.56, 0.22, 0.28)
				vision_cone_mat.emission = Color(1.0, 0.50, 0.16)

	# Sync floor cable strip glow
	var p_sim: PowerGridSim = ctrl.power_sim
	if cable_strip_mat != null:
		var col := Color(0.06, 0.85, 0.56)
		var energy: float = 1.6
		if p_sim.tripped or not p_sim.strip_connected:
			col = Color(0.18, 0.22, 0.26)
			energy = 0.15
		elif p_sim.warning:
			var blink: float = 0.5 + 0.5 * sin(room_pulse_time * 14.0)
			col = Color(0.98, 0.26, 0.22)
			energy = 1.2 + blink * 2.4
		elif p_sim.load_ratio >= 0.62:
			col = Color(0.98, 0.64, 0.08)
			energy = 1.9
		cable_strip_mat.albedo_color = col
		cable_strip_mat.emission = col
		cable_strip_mat.emission_energy_multiplier = energy
		cable_glow_light.light_color = col
		cable_glow_light.light_energy = energy * 0.55


func _add_box_child(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_box_pivot(parent: Node3D, node_name: String, pivot_pos: Vector3, sz: Vector3, mesh_offset: Vector3, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_add_box_child(pivot, node_name + "_Mesh", mesh_offset, sz, mat)
	return pivot
