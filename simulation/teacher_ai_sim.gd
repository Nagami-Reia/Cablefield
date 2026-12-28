class_name TeacherAISim
extends RefCounted

## Pure simulation of the patrolling Teacher Boss: waypoints, vision cone, suspicion, stun, and strip-unplugging.

const STRIP_WORLD_XZ: Vector2 = Vector2(1.25, 0.65)
const UNPLUG_DISTANCE: float = 1.35
const UNPLUG_COOLDOWN: float = 8.0
const STUN_DURATION: float = 1.6

var teacher_name: String = "Mr. Chen"
var max_hp: float = 100.0
var hp: float = 100.0
var patrol_speed: float = 1.45
var vision_range: float = 3.2
var vision_half_angle_deg: float = 28.0
var suspicion_rate: float = 34.0
var unplugs_strip: bool = false
var privacy_level: int = 0

var waypoints: Array[Vector2] = []
var current_waypoint_idx: int = 0
var pos_xz: Vector2 = Vector2(1.15, -1.35)
var yaw: float = 0.0 # radians; forward = (sin(yaw), cos(yaw)) in XZ (+Z is toward player desk)
var walk_phase: float = 0.0

var suspicion: float = 0.0
var seeing_player: bool = false
var stun_timer: float = 0.0
var unplug_cd: float = 0.0
var alert_state: String = "PATROL" # "PATROL", "SUSPICIOUS", "STUNNED"


func configure(round_cfg: Dictionary, upgrades: Dictionary) -> void:
	teacher_name = String(round_cfg.get("teacher_name", "Mr. Chen"))
	max_hp = float(round_cfg.get("teacher_hp", 100.0))
	hp = max_hp
	patrol_speed = float(round_cfg.get("patrol_speed", 1.45))
	vision_range = float(round_cfg.get("vision_range", 3.2))
	vision_half_angle_deg = float(round_cfg.get("vision_half_angle_deg", 28.0))
	suspicion_rate = float(round_cfg.get("suspicion_rate", 34.0))
	unplugs_strip = bool(round_cfg.get("unplugs_strip", false))
	privacy_level = int(upgrades.get("privacy_screen", 0))

	waypoints.clear()
	var raw_wps: Variant = round_cfg.get("waypoints", [])
	if raw_wps is Array:
		for wp in raw_wps:
			if wp is Vector2:
				waypoints.append(wp)
	if waypoints.is_empty():
		waypoints = [Vector2(-1.4, -1.5), Vector2(1.4, -1.5), Vector2(1.25, 0.35)]

	current_waypoint_idx = 0
	pos_xz = waypoints[0]
	yaw = 0.0
	walk_phase = 0.0
	suspicion = 0.0
	seeing_player = false
	stun_timer = 0.0
	unplug_cd = 0.0
	alert_state = "PATROL"


func get_forward_xz() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


func take_damage(amount: float) -> void:
	hp = maxf(0.0, hp - maxf(0.0, amount))
	stun_timer = STUN_DURATION
	seeing_player = false
	alert_state = "STUNNED"
	suspicion = maxf(0.0, suspicion - 18.0)


func is_player_in_vision_cone(player_pos_xz: Vector2) -> bool:
	var to_player: Vector2 = player_pos_xz - pos_xz
	var dist: float = to_player.length()
	if dist > vision_range:
		return false
	if dist < 0.001:
		return true
	var fwd: Vector2 = get_forward_xz()
	var dot_val: float = clampf(fwd.dot(to_player / dist), -1.0, 1.0)
	var half_rad: float = deg_to_rad(vision_half_angle_deg)
	return dot_val >= cos(half_rad)


func step(
	dt: float,
	active_device: String,
	hidden: bool,
	strip_connected: bool,
	player_pos_xz: Vector2
) -> Dictionary:
	var unplugged_strip: bool = false

	if unplug_cd > 0.0:
		unplug_cd = maxf(0.0, unplug_cd - dt)

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - dt)
		seeing_player = false
		suspicion = maxf(0.0, suspicion - 16.0 * dt)
		alert_state = "STUNNED"
		return {
			"caught": false,
			"eliminated": hp <= 0.0,
			"unplugged_strip": false,
			"seeing_player": false,
			"suspicion": suspicion,
		}

	# Patrol movement
	var target: Vector2 = waypoints[current_waypoint_idx]
	var to_target: Vector2 = target - pos_xz
	var dist: float = to_target.length()
	if dist < 0.14:
		current_waypoint_idx = (current_waypoint_idx + 1) % waypoints.size()
		target = waypoints[current_waypoint_idx]
		to_target = target - pos_xz
		dist = to_target.length()

	if dist > 0.001:
		var move_dir: Vector2 = to_target / dist
		var step_dist: float = minf(dist, patrol_speed * dt)
		pos_xz += move_dir * step_dist
		walk_phase += dt * patrol_speed * 4.5
		# Smooth facing yaw
		var desired_yaw: float = atan2(move_dir.x, move_dir.y)
		# Bias teacher slightly toward the classroom center/front while moving across aisles
		var diff: float = wrapf(desired_yaw - yaw, -PI, PI)
		yaw = wrapf(yaw + clampf(diff, -dt * 3.8, dt * 3.8), -PI, PI)

	# Check vision cone against player desk
	var in_cone: bool = is_player_in_vision_cone(player_pos_xz)
	seeing_player = in_cone and not hidden

	if hidden:
		suspicion = maxf(0.0, suspicion - 34.0 * dt)
		alert_state = "PATROL"
	elif in_cone:
		var dev_mult: float = 0.40 if active_device == "phone" else 1.0
		var privacy_mult: float = pow(0.72, float(privacy_level))
		suspicion = minf(100.0, suspicion + suspicion_rate * dev_mult * privacy_mult * dt)
		alert_state = "SUSPICIOUS"
	else:
		suspicion = maxf(0.0, suspicion - 12.5 * dt)
		alert_state = "PATROL" if suspicion < 20.0 else "SUSPICIOUS"

	# Round 2+ mechanic: unplug energized floor strip when passing nearby
	if unplugs_strip and strip_connected and unplug_cd <= 0.0:
		if pos_xz.distance_to(STRIP_WORLD_XZ) <= UNPLUG_DISTANCE:
			unplugged_strip = true
			unplug_cd = UNPLUG_COOLDOWN

	return {
		"caught": suspicion >= 100.0,
		"eliminated": hp <= 0.0,
		"unplugged_strip": unplugged_strip,
		"seeing_player": seeing_player,
		"suspicion": suspicion,
	}
