class_name TeacherAISim
extends RefCounted

## Multi-state tactical Teacher Boss AI:
## - LECTURE: pauses at front podium sweeping eyes across class
## - AISLE_PATROL: dynamically chooses left/right aisle with desk-check stops
## - FAKE_OUT: walks away then snaps 180 deg back to catch early un-hiders!
## - REAR_FLANK: sneaks behind player's chair (z ~ 4.16) and pauses to peek over shoulder
## - STRIP_SABOTAGE: detours to floor conduit, crouches down, and unplugs energized strip
## - INVESTIGATE: breaks routine to stride toward player when suspicion spikes
## - STUNNED: hit knockback recoil + stagger pose + dizzy recovery

const STRIP_WORLD_XZ: Vector2 = Vector2(1.25, 1.55)
const UNPLUG_DISTANCE: float = 1.45
const UNPLUG_COOLDOWN: float = 9.0
const STUN_DURATION: float = 2.4

var teacher_name: String = "Mr. Chen"
var max_hp: float = 100.0
var hp: float = 100.0
var patrol_speed: float = 1.65
var vision_range: float = 3.4
var vision_half_angle_deg: float = 30.0
var suspicion_rate: float = 34.0
var unplugs_strip: bool = false
var flank_pause_sec: float = 1.1
var privacy_level: int = 0
var round_index: int = 0

var waypoints: Array[Vector2] = []
var current_waypoint_idx: int = 0
var pos_xz: Vector2 = Vector2(0.0, -2.45)
var yaw: float = 0.0 # radians; forward = (sin(yaw), cos(yaw)) in XZ (+Z toward player, -Z toward board)
var walk_phase: float = 0.0

var suspicion: float = 0.0
var seeing_player: bool = false
var is_flanking_behind: bool = false
var is_crouching: bool = false
var is_moving: bool = false
var rear_proximity_m: float = 99.0
var rear_side: String = ""
var stun_timer: float = 0.0
var hit_flash_timer: float = 0.0
var last_damage_taken: float = 0.0
var attack_event_seq: int = 0
var unplug_cd: float = 0.0

# Tactical behavior state machine
var behavior_state: String = "LECTURE" # "LECTURE", "AISLE_PATROL", "FAKE_OUT", "REAR_FLANK", "STRIP_SABOTAGE", "INVESTIGATE", "STUNNED"
var alert_state: String = "PATROL" # "PATROL", "FLANK", "SUSPICIOUS", "STUNNED"
var state_timer: float = 0.0
var pause_timer: float = 0.0
var sabotage_windup: float = 0.0
var fakeout_done: bool = false
var active_route: Array[Vector2] = []
var route_idx: int = 0
var preferred_side: float = 1.0 # +1.0 right aisle, -1.0 left aisle
var action_cycle: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func configure(round_cfg: Dictionary, upgrades: Dictionary) -> void:
	round_index = int(round_cfg.get("index", 0))
	teacher_name = String(round_cfg.get("teacher_name", "Mr. Chen"))
	max_hp = float(round_cfg.get("teacher_hp", 100.0))
	hp = max_hp
	patrol_speed = float(round_cfg.get("patrol_speed", 1.65))
	vision_range = float(round_cfg.get("vision_range", 3.4))
	vision_half_angle_deg = float(round_cfg.get("vision_half_angle_deg", 30.0))
	suspicion_rate = float(round_cfg.get("suspicion_rate", 34.0))
	unplugs_strip = bool(round_cfg.get("unplugs_strip", false))
	flank_pause_sec = float(round_cfg.get("flank_pause_sec", 1.1))
	privacy_level = int(upgrades.get("privacy_screen", 0))

	waypoints.clear()
	var raw_wps: Variant = round_cfg.get("waypoints", [])
	if raw_wps is Array:
		for wp in raw_wps:
			if wp is Vector2:
				waypoints.append(wp)
	if waypoints.is_empty():
		waypoints = [
			Vector2(-1.25, -2.45),
			Vector2(1.25, -2.45),
			Vector2(1.25, 4.12),
			Vector2(0.0, 4.16),
			Vector2(-1.25, 4.12),
		]

	rng.seed = 4201 + round_index * 97
	current_waypoint_idx = 0
	pos_xz = Vector2(-1.15 if (round_index % 2 == 0) else 1.15, -2.45)
	yaw = 0.0
	walk_phase = 0.0
	suspicion = 0.0
	seeing_player = false
	is_flanking_behind = false
	is_crouching = false
	is_moving = false
	rear_proximity_m = 99.0
	rear_side = ""
	stun_timer = 0.0
	hit_flash_timer = 0.0
	last_damage_taken = 0.0
	unplug_cd = 0.0
	sabotage_windup = 0.0
	fakeout_done = false
	preferred_side = -1.0 if round_index == 2 else 1.0
	action_cycle = 0
	alert_state = "PATROL"
	_enter_lecture(1.4)


func get_forward_xz() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


func take_damage(amount: float, source_xz: Vector2 = Vector2(0.0, 2.86)) -> void:
	var dmg: float = maxf(0.0, amount)
	hp = maxf(0.0, hp - dmg)
	last_damage_taken = dmg
	attack_event_seq += 1
	stun_timer = STUN_DURATION
	hit_flash_timer = 0.60
	sabotage_windup = 0.0
	is_crouching = false
	is_moving = false
	seeing_player = false
	behavior_state = "STUNNED"
	alert_state = "STUNNED"
	suspicion = maxf(0.0, suspicion - 24.0)

	# Physical knockback away from the player's desk (clamped safely inside walkable classroom bounds)
	var away: Vector2 = pos_xz - source_xz
	if away.length_squared() < 0.01:
		away = Vector2(0.0, -1.0)
	else:
		away = away.normalized()
	pos_xz.x = clampf(pos_xz.x + away.x * 0.42, -1.40, 1.40)
	pos_xz.y = clampf(pos_xz.y + away.y * 0.48, -2.65, 4.35)
	# Snap teacher to face the blast direction briefly so recoil animation reads unmistakably!
	yaw = atan2(-away.x, -away.y)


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


func _enter_lecture(duration_sec: float) -> void:
	behavior_state = "LECTURE"
	is_crouching = false
	var podium_x: float = rng.randf_range(-0.45, 0.45)
	active_route = [Vector2(podium_x, -2.50)]
	route_idx = 0
	pause_timer = 0.0
	state_timer = -duration_sec # negative stores pending lecture hold duration until reaching podium


func _enter_rear_flank(side: float) -> void:
	behavior_state = "REAR_FLANK"
	is_crouching = false
	var sx: float = 1.25 if side >= 0.0 else -1.25
	var ox: float = -sx
	active_route = [
		Vector2(sx, -2.35),
		Vector2(sx, 1.40),
		Vector2(sx, 4.14),
		Vector2(0.0, 4.18),
		Vector2(ox, 4.12),
		Vector2(ox, 0.60),
	]
	route_idx = 0
	pause_timer = 0.0
	state_timer = 0.0


func _enter_aisle_patrol(side: float) -> void:
	behavior_state = "AISLE_PATROL"
	is_crouching = false
	var sx: float = 1.25 if side >= 0.0 else -1.25
	var stop_z: float = rng.randf_range(0.65, 2.55)
	active_route = [
		Vector2(sx, -2.35),
		Vector2(sx, stop_z),
		Vector2(sx, -0.40),
	]
	route_idx = 0
	pause_timer = 0.0
	state_timer = 0.0


func _enter_fake_out(side: float) -> void:
	behavior_state = "FAKE_OUT"
	is_crouching = false
	fakeout_done = false
	var sx: float = 1.25 if side >= 0.0 else -1.25
	active_route = [
		Vector2(sx, 2.25),
		Vector2(sx, -0.15),
		Vector2(sx, -2.35),
	]
	route_idx = 0
	pause_timer = 0.0
	state_timer = 0.0


func _enter_strip_sabotage() -> void:
	behavior_state = "STRIP_SABOTAGE"
	is_crouching = false
	sabotage_windup = 0.0
	active_route = [
		Vector2(1.25, clampf(pos_xz.y, -2.35, 3.80)),
		STRIP_WORLD_XZ,
	]
	route_idx = 0
	pause_timer = 0.0
	state_timer = 0.0


func _enter_investigate(player_pos_xz: Vector2) -> void:
	behavior_state = "INVESTIGATE"
	is_crouching = false
	var sx: float = 1.25 if pos_xz.x >= 0.0 else -1.25
	var dest: Vector2 = Vector2(0.0, 4.14) if pos_xz.y > 2.0 else Vector2(sx, clampf(player_pos_xz.y + 0.85, 2.4, 4.12))
	active_route = [
		Vector2(sx, clampf(pos_xz.y, -2.35, 4.12)),
		dest,
	]
	route_idx = 0
	pause_timer = 1.65
	state_timer = 0.0


func _choose_next_tactical_action(strip_connected: bool) -> void:
	action_cycle += 1
	preferred_side = -preferred_side if (rng.randf() < 0.65) else preferred_side

	# Round 2 & 4: deliberately detour to crouch and unplug the floor strip when energized!
	if unplugs_strip and strip_connected and unplug_cd <= 0.0 and (action_cycle % 2 == 0):
		_enter_strip_sabotage()
		return

	# Ensure early & frequent flanking mixed with lectures, fake-outs, and aisle patrols (never mindless circles!)
	var mod: int = action_cycle % 4
	if mod == 1:
		_enter_rear_flank(preferred_side)
	elif mod == 2:
		if round_index >= 1 or rng.randf() < 0.55:
			_enter_fake_out(preferred_side)
		else:
			_enter_aisle_patrol(preferred_side)
	elif mod == 3:
		_enter_lecture(rng.randf_range(2.0, 3.3))
	else:
		_enter_rear_flank(-preferred_side)


func step(
	dt: float,
	active_device: String,
	hidden: bool,
	strip_connected: bool,
	player_pos_xz: Vector2
) -> Dictionary:
	var unplugged_strip: bool = false
	var just_started_flank: bool = false

	if unplug_cd > 0.0:
		unplug_cd = maxf(0.0, unplug_cd - dt)
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - dt)

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - dt)
		seeing_player = false
		is_moving = false
		is_crouching = false
		suspicion = maxf(0.0, suspicion - 16.0 * dt)
		alert_state = "STUNNED"
		behavior_state = "STUNNED"
		if stun_timer <= 0.0:
			# After recovering from EMP stun, immediately re-plan a fresh tactical move!
			_choose_next_tactical_action(strip_connected)
		return {
			"caught": false,
			"eliminated": hp <= 0.0,
			"unplugged_strip": false,
			"seeing_player": false,
			"flanking_behind": is_flanking_behind,
			"just_started_flank": false,
			"behavior_state": behavior_state,
			"suspicion": suspicion,
		}

	state_timer += dt
	var prev_flank: bool = is_flanking_behind
	var to_player_vec: Vector2 = player_pos_xz - pos_xz
	var dist_to_player: float = to_player_vec.length()

	# If teacher catches a glimpse of suspicious activity while patrolling, break pattern and investigate!
	if suspicion >= 32.0 and not hidden and behavior_state != "INVESTIGATE" and behavior_state != "REAR_FLANK":
		_enter_investigate(player_pos_xz)

	is_flanking_behind = pos_xz.y > (player_pos_xz.y + 0.30)
	rear_proximity_m = dist_to_player
	if pos_xz.y > player_pos_xz.y - 0.55 and dist_to_player < 3.6:
		rear_side = "LEFT" if pos_xz.x < -0.45 else ("RIGHT" if pos_xz.x > 0.45 else "CENTER")
	else:
		rear_side = ""
	if is_flanking_behind and not prev_flank:
		just_started_flank = true

	# Execute active tactical state
	is_moving = false
	is_crouching = false

	if behavior_state == "STRIP_SABOTAGE" and sabotage_windup > 0.0:
		# Crouch down and yank the energized floor strip!
		is_crouching = true
		sabotage_windup -= dt
		var to_strip: Vector2 = STRIP_WORLD_XZ - pos_xz
		if to_strip.length() > 0.02:
			yaw = lerp_angle(yaw, atan2(to_strip.x, to_strip.y), clampf(dt * 7.0, 0.0, 1.0))
		if sabotage_windup <= 0.0:
			is_crouching = false
			if strip_connected and unplug_cd <= 0.0:
				unplugged_strip = true
				unplug_cd = UNPLUG_COOLDOWN
			_enter_rear_flank(1.0)
	elif pause_timer > 0.0 and route_idx >= active_route.size():
		# Holding a deliberate tactical pause (lecturing, fake-out snap stare, rear shoulder-peek, or investigation)
		pause_timer -= dt
		if behavior_state == "LECTURE":
			# Sweep head slowly across the classroom while lecturing at the podium
			var sweep_yaw: float = sin(state_timer * 1.15) * 0.65
			yaw = lerp_angle(yaw, sweep_yaw, clampf(dt * 4.0, 0.0, 1.0))
		else:
			# Stare directly at the player's desk during shoulder-peek / fake-out / investigation!
			if dist_to_player > 0.01:
				var stare_yaw: float = atan2(to_player_vec.x, to_player_vec.y)
				yaw = lerp_angle(yaw, stare_yaw, clampf(dt * 8.5, 0.0, 1.0))
		if pause_timer <= 0.0:
			_choose_next_tactical_action(strip_connected)
	else:
		# Move along current tactical route
		if active_route.is_empty():
			_choose_next_tactical_action(strip_connected)
		if route_idx < active_route.size():
			var target: Vector2 = active_route[route_idx]
			var to_target: Vector2 = target - pos_xz
			var dist: float = to_target.length()
			if pause_timer > 0.0:
				# Mid-route special pause (Rear shoulder-peek / Fake-out snap-turn / Desk check)
				pause_timer -= dt
				if dist_to_player > 0.01:
					var stare_yaw: float = atan2(to_player_vec.x, to_player_vec.y)
					yaw = lerp_angle(yaw, stare_yaw, clampf(dt * 9.5, 0.0, 1.0))
			elif dist < 0.16:
				# Reached a route node — check for special tactical stops!
				if behavior_state == "REAR_FLANK" and route_idx == 3 and flank_pause_sec > 0.0:
					# Right behind the player's chair — pause and peer over their shoulder!
					route_idx += 1
					pause_timer = flank_pause_sec
				elif behavior_state == "FAKE_OUT" and route_idx == 1 and not fakeout_done:
					# 杀回马枪! Appeared to leave up the aisle, then suddenly snaps 180° back toward player!
					fakeout_done = true
					route_idx += 1
					pause_timer = 1.25
				elif behavior_state == "AISLE_PATROL" and route_idx == 1:
					# Desk-check stop midway down the aisle
					route_idx += 1
					pause_timer = 1.05
				elif behavior_state == "STRIP_SABOTAGE" and route_idx == active_route.size() - 1:
					sabotage_windup = 0.85
					route_idx += 1
				elif behavior_state == "LECTURE" and route_idx == active_route.size() - 1:
					route_idx += 1
					pause_timer = clampf(absf(state_timer), 1.4, 3.4) if state_timer < 0.0 else 2.2
					state_timer = 0.0
				else:
					route_idx += 1
					if route_idx >= active_route.size() and pause_timer <= 0.0:
						_choose_next_tactical_action(strip_connected)
			else:
				var move_speed: float = patrol_speed
				if behavior_state == "INVESTIGATE":
					move_speed *= 1.18
				elif behavior_state == "REAR_FLANK" and is_flanking_behind:
					move_speed *= 0.86 # Quiet deliberate footsteps behind your chair
				var move_dir: Vector2 = to_target / dist
				var step_dist: float = minf(dist, move_speed * dt)
				pos_xz += move_dir * step_dist
				is_moving = true
				walk_phase += dt * move_speed * 4.5
				var desired_yaw: float = atan2(move_dir.x, move_dir.y)
				if is_flanking_behind and dist_to_player < 2.6:
					var look_player_yaw: float = atan2(to_player_vec.x, to_player_vec.y)
					desired_yaw = lerp_angle(desired_yaw, look_player_yaw, 0.72)
				var diff: float = wrapf(desired_yaw - yaw, -PI, PI)
				yaw = wrapf(yaw + clampf(diff, -dt * 5.2, dt * 5.2), -PI, PI)

	# Opportunistic strip unplug whenever passing right beside energized floor strip in Round 2/4
	if unplugs_strip and strip_connected and unplug_cd <= 0.0 and sabotage_windup <= 0.0:
		if pos_xz.distance_to(STRIP_WORLD_XZ) <= UNPLUG_DISTANCE:
			unplugged_strip = true
			unplug_cd = UNPLUG_COOLDOWN

	# Vision cone & suspicion logic
	var in_cone: bool = is_player_in_vision_cone(player_pos_xz)
	seeing_player = in_cone and not hidden

	if hidden:
		suspicion = maxf(0.0, suspicion - 34.0 * dt)
		alert_state = "FLANK" if is_flanking_behind else "PATROL"
	elif in_cone:
		var dev_mult: float = 0.40 if active_device == "phone" else 1.0
		var privacy_mult: float = 1.0 if is_flanking_behind else pow(0.72, float(privacy_level))
		var flank_mult: float = 1.35 if is_flanking_behind else 1.0
		suspicion = minf(100.0, suspicion + suspicion_rate * dev_mult * privacy_mult * flank_mult * dt)
		alert_state = "SUSPICIOUS"
	else:
		suspicion = maxf(0.0, suspicion - 12.5 * dt)
		alert_state = "FLANK" if is_flanking_behind else ("PATROL" if suspicion < 20.0 else "SUSPICIOUS")

	return {
		"caught": suspicion >= 100.0,
		"eliminated": hp <= 0.0,
		"unplugged_strip": unplugged_strip,
		"seeing_player": seeing_player,
		"flanking_behind": is_flanking_behind,
		"just_started_flank": just_started_flank,
		"behavior_state": behavior_state,
		"suspicion": suspicion,
	}
