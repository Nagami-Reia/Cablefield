class_name Classroom3D
extends Node3D

## Live 3D classroom scene: loads classroom_prototype.glb (with fallback), hides static teacher/cone,
## and drives an animated Teacher Boss, glowing dynamic Vision Cone, and floor cable load strip bar.

const GLB_PATH: String = "res://assets/models/gltf/classroom_prototype.glb"

var camera: Camera3D = null
var tactical_view: bool = false

var fp_pos: Vector3 = Vector3(0.0, 1.48, 3.65)
var fp_target: Vector3 = Vector3(0.0, 1.05, -2.1)

var tac_pos: Vector3 = Vector3(0.75, 5.3, 4.55)
var tac_target: Vector3 = Vector3(0.25, 0.25, -0.45)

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

var glb_loaded: bool = false
var hidden_static_nodes: Array[String] = []
var ceiling_nodes: Array[Node3D] = []
var room_pulse_time: float = 0.0


func _ready() -> void:
	_setup_lighting_and_env()
	_setup_camera()
	_load_classroom_model()
	_build_animated_teacher_boss()
	_build_dynamic_vision_cone()
	_build_dynamic_cable_strip()


func set_tactical_view(flag: bool) -> void:
	tactical_view = flag
	_update_ceiling_visibility()


func toggle_camera_view() -> bool:
	tactical_view = not tactical_view
	_update_ceiling_visibility()
	return tactical_view


func _update_ceiling_visibility() -> void:
	for cn: Node3D in ceiling_nodes:
		if is_instance_valid(cn):
			cn.visible = not tactical_view


func snap_camera_immediate() -> void:
	if camera == null:
		return
	if tactical_view:
		camera.position = tac_pos
		camera.look_at(tac_target, Vector3.UP)
		camera.fov = 52.0
	else:
		camera.position = fp_pos
		camera.look_at(fp_target, Vector3.UP)
		camera.fov = 58.0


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
	if not lower_name.contains("platform"):
		for kw: String in keywords:
			if lower_name.contains(kw):
				if root is Node3D:
					(root as Node3D).visible = false
					hidden_static_nodes.append(root.name)
				return
	for child: Node in root.get_children():
		_hide_static_teacher_nodes(child)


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

	# Smooth camera transition
	if camera != null:
		var target_pos: Vector3 = tac_pos if tactical_view else fp_pos
		var target_look: Vector3 = tac_target if tactical_view else fp_target
		var target_fov: float = 52.0 if tactical_view else 58.0
		camera.position = camera.position.lerp(target_pos, clampf(dt * 5.0, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, target_fov, clampf(dt * 5.0, 0.0, 1.0))
		camera.look_at(target_look, Vector3.UP)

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
