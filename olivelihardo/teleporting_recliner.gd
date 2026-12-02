extends FurnitureEnemy
class_name TeleportingRecliner
## Recliner that stalks the player slowly, then vanishes in a poof, reappears behind
## the player on a valid floor spot (checked against the navmesh, walls and its home
## territory), telegraphs with the footrest popping out and strikes with a short lunge.
## Teleports are limited by a cooldown.

enum Phase { STALK, VANISHING, HIDDEN, APPEARING, TELEGRAPH, STRIKE, RECOVER }

@export var stalk_speed: float = 2.4
## Teleport destinations must lie within this distance of the recliner's home.
@export var teleport_home_range: float = 7.0
@export var teleport_cooldown: float = 3.5
@export var vanish_time: float = 0.35
@export var hidden_time: float = 0.5
@export var appear_time: float = 0.2
@export var appear_distance: float = 2.6
@export var strike_windup: float = 0.5
@export var strike_speed: float = 12.0
@export var strike_duration: float = 0.28
@export var recovery_time: float = 0.9

var _phase: Phase = Phase.STALK
var _phase_time: float = 0.0
var _teleport_timer: float = 0.5
var _destination: Vector3 = Vector3.INF
var _strike_direction: Vector3 = Vector3.ZERO
var _body_shape: CollisionShape3D
var _footrest: Node3D
var _teleport_count: int = 0


func _ready() -> void:
	super._ready()
	_body_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	_footrest = visual_root.find_child("FootrestPivot", true, false) as Node3D
	state_changed.connect(_on_state_changed)


func _process(delta: float) -> void:
	super._process(delta)
	var extended: bool = current_state == State.ATTACKING and (_phase == Phase.TELEGRAPH or _phase == Phase.STRIKE or _phase == Phase.RECOVER)
	if _footrest != null:
		_footrest.rotation.x = lerpf(_footrest.rotation.x, 1.4 if extended else 0.0, minf(delta * 12.0, 1.0))


func reset_to_sleeping() -> void:
	_set_visible_and_solid(true)
	_set_phase(Phase.STALK)
	_teleport_timer = 0.5
	_destination = Vector3.INF
	_teleport_count = 0
	super.reset_to_sleeping()


func execute_attack(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.STALK:
			_tick_stalk(delta)
		Phase.VANISHING:
			_tick_vanishing(delta)
		Phase.HIDDEN:
			_tick_hidden(delta)
		Phase.APPEARING:
			_tick_appearing(delta)
		Phase.TELEGRAPH:
			_tick_telegraph(delta)
		Phase.STRIKE:
			_tick_strike(delta)
		Phase.RECOVER:
			_stop_horizontal_motion(delta * 1.5)
			if _phase_time >= recovery_time:
				_set_phase(Phase.STALK)
				_teleport_timer = maxf(_teleport_timer, 0.4)
				start_cooldown()


func should_apply_gravity() -> bool:
	return _phase != Phase.HIDDEN or current_state != State.ATTACKING


func is_dangerous() -> bool:
	return current_state == State.ATTACKING and _phase == Phase.STRIKE


func is_attack_committed() -> bool:
	return _phase != Phase.STALK


func on_attack_started() -> void:
	_set_visible_and_solid(true)
	_set_phase(Phase.STALK)
	_teleport_timer = minf(_teleport_timer, 0.6)


func on_cooldown_finished() -> void:
	_set_phase(Phase.STALK)


func get_teleport_count() -> int:
	return _teleport_count


func _on_state_changed(_old_state: int, new_state: int) -> void:
	if new_state != State.ATTACKING:
		_set_visible_and_solid(true)


func _set_phase(new_phase: Phase) -> void:
	_phase = new_phase
	_phase_time = 0.0


func _set_visible_and_solid(is_present: bool) -> void:
	if visual_root == null:
		return
	visual_root.visible = is_present
	if _body_shape != null:
		_body_shape.set_deferred("disabled", not is_present)
	if touch_area != null:
		touch_area.set_deferred("monitoring", is_present and not _defused)


# --- phases -----------------------------------------------------------------

func _tick_stalk(delta: float) -> void:
	_move_toward_player(delta, stalk_speed)
	_teleport_timer -= delta
	if not _player_visible or not is_instance_valid(player):
		return
	var distance: float = _horizontal_distance(player.global_position)
	if distance < 2.2:
		_begin_telegraph()
		return
	if _teleport_timer > 0.0 or distance > teleport_home_range + 8.0:
		return
	var spot: Vector3 = find_teleport_spot()
	if spot == Vector3.INF:
		_teleport_timer = 0.5
		return
	_destination = spot
	_set_phase(Phase.VANISHING)
	SoundManager.play_sfx_at(&"teleport", global_position)
	spawn_puff(get_parent(), global_position + Vector3.UP * 0.8, Color(0.7, 0.45, 0.95), 18, 3.5)


func _tick_vanishing(delta: float) -> void:
	_stop_horizontal_motion(delta * 2.0)
	_extra_shake = 0.6
	var shrink: float = 1.0 - clampf(_phase_time / vanish_time, 0.0, 1.0)
	visual_root.scale = _base_visual_scale * maxf(shrink, 0.02)
	if _phase_time >= vanish_time:
		visual_root.visible = false
		if _body_shape != null:
			_body_shape.disabled = true
		touch_area.set_deferred("monitoring", false)
		velocity = Vector3.ZERO
		_set_phase(Phase.HIDDEN)


func _tick_hidden(_delta: float) -> void:
	velocity = Vector3.ZERO
	if _phase_time < hidden_time:
		return
	# The player kept moving while we were gone: pick the final spot now.
	var spot: Vector3 = find_teleport_spot()
	if spot == Vector3.INF:
		spot = _destination
	if spot == Vector3.INF:
		spot = global_position
	global_position = spot + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_teleport_count += 1
	if is_instance_valid(player):
		var to_player: Vector3 = player.global_position - global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.01:
			rotation.y = atan2(-to_player.x, -to_player.z)
	visual_root.scale = _base_visual_scale * 0.02
	visual_root.visible = true
	if _body_shape != null:
		_body_shape.disabled = false
	touch_area.set_deferred("monitoring", true)
	_set_phase(Phase.APPEARING)
	SoundManager.play_sfx_at(&"teleport", global_position)
	spawn_puff(get_parent(), global_position + Vector3.UP * 0.8, Color(0.7, 0.45, 0.95), 18, 3.5)


func _tick_appearing(delta: float) -> void:
	_stop_horizontal_motion(delta)
	var grow: float = clampf(_phase_time / appear_time, 0.0, 1.0)
	visual_root.scale = _base_visual_scale * lerpf(0.02, 1.0, ease(grow, 0.5))
	if _phase_time >= appear_time:
		visual_root.scale = _base_visual_scale
		_begin_telegraph()


func _begin_telegraph() -> void:
	_set_phase(Phase.TELEGRAPH)
	_show_marker("!", strike_windup)
	SoundManager.play_sfx_at(&"alert", global_position)


func _tick_telegraph(delta: float) -> void:
	_stop_horizontal_motion(delta * 2.0)
	_face_toward(get_target_position(), delta * 2.0)
	_extra_shake = 0.6
	if _phase_time < strike_windup:
		return
	var predicted: Vector3 = get_target_position()
	if is_instance_valid(player) and _player_visible:
		predicted += Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.15
	_strike_direction = predicted - global_position
	_strike_direction.y = 0.0
	if _strike_direction.length_squared() < 0.01:
		_strike_direction = -global_transform.basis.z
	_strike_direction = _strike_direction.normalized()
	rotation.y = atan2(-_strike_direction.x, -_strike_direction.z)
	_set_phase(Phase.STRIKE)
	SoundManager.play_sfx_at(&"whoosh", global_position)


func _tick_strike(_delta: float) -> void:
	velocity.x = _strike_direction.x * strike_speed
	velocity.z = _strike_direction.z * strike_speed
	var blocked: bool = false
	for index: int in range(get_slide_collision_count()):
		if absf(get_slide_collision(index).get_normal().y) < 0.5 and _phase_time > 0.06:
			blocked = true
	if _phase_time >= strike_duration or blocked or not _has_ground_ahead(_strike_direction):
		velocity.x = 0.0
		velocity.z = 0.0
		_teleport_timer = teleport_cooldown
		_set_phase(Phase.RECOVER)


# --- teleport destination -----------------------------------------------------

## Finds a spot behind the player that has floor, lies on the navmesh (if there is
## one), is free of geometry, in line of sight of the player and within the home range.
## Returns Vector3.INF if nothing valid exists.
func find_teleport_spot() -> Vector3:
	if not is_instance_valid(player):
		return Vector3.INF
	var behind: Vector3 = -_player_forward()
	var distances: Array[float] = [appear_distance, appear_distance + 1.0, maxf(appear_distance - 0.7, 1.6)]
	var angles: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 120.0, -120.0, 180.0]
	for distance: float in distances:
		for angle: float in angles:
			var direction: Vector3 = behind.rotated(Vector3.UP, deg_to_rad(angle))
			var candidate: Vector3 = player.global_position + direction * distance
			var valid_spot: Vector3 = _validate_spot(candidate)
			if valid_spot != Vector3.INF:
				return valid_spot
	return Vector3.INF


func _player_forward() -> Vector3:
	var flat_velocity: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z)
	if flat_velocity.length() > 0.8:
		return flat_velocity.normalized()
	var visual: Variant = player.get("visual_root")
	if visual is Node3D:
		var yaw: float = (visual as Node3D).rotation.y
		return Vector3(-sin(yaw), 0.0, -cos(yaw))
	var toward_us: Vector3 = global_position - player.global_position
	toward_us.y = 0.0
	if toward_us.length_squared() < 0.01:
		return Vector3.FORWARD
	return toward_us.normalized()


func _validate_spot(candidate: Vector3) -> Vector3:
	if Vector2(candidate.x - home_position.x, candidate.z - home_position.z).length() > minf(teleport_home_range, leash_radius):
		return Vector3.INF
	# Floor beneath the candidate, on the player's level.
	var floor_hit: Dictionary = _raycast_world(candidate + Vector3.UP * 2.0, candidate + Vector3.DOWN * 3.0)
	if floor_hit.is_empty():
		return Vector3.INF
	var floor_point: Vector3 = floor_hit["position"]
	var floor_normal: Vector3 = floor_hit["normal"]
	if floor_normal.y < 0.7 or absf(floor_point.y - player.global_position.y) > 1.5:
		return Vector3.INF
	# On the navmesh (if the level has one).
	if is_navigation_available():
		var map: RID = get_world_3d().navigation_map
		var nav_point: Vector3 = NavigationServer3D.map_get_closest_point(map, floor_point)
		if Vector2(nav_point.x - floor_point.x, nav_point.z - floor_point.z).length() > 0.7:
			return Vector3.INF
	# Not inside walls / furniture.
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 1.5
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, floor_point + Vector3.UP * 0.85)
	query.collision_mask = 1
	query.exclude = [get_rid(), player.get_rid()]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return Vector3.INF
	# Not on the other side of a wall.
	var chest: Vector3 = Vector3.UP * 0.9
	if not _raycast_world(player.global_position + chest, floor_point + chest).is_empty():
		return Vector3.INF
	return floor_point
