extends CharacterBody3D
class_name FurnitureEnemy
## Base class of all furniture enemies.
##
## Life cycle: furniture sleeps "disguised" (golden price tag, no movement) -> notices the
## player (sight / hearing, or an instant ambush when very close) -> wakes up
## (rattle + "!") -> ATTACKING (subclass specific via execute_attack) -> loses the
## player -> SEARCHING (looks around) -> RETURNING (walks home) -> SLEEPING again.
## Optionally enemies PATROL between patrol_points instead of sleeping.
##
## Subclass hooks: execute_attack(), on_player_hit(), on_cooldown_finished(),
## should_apply_gravity(), is_dangerous(), is_attack_committed(), on_attack_started(),
## on_woke(), on_disguise_restored().

signal woke_up
signal player_spotted
signal player_lost
signal state_changed(old_state: int, new_state: int)

const TOON_SHADER: Shader = preload("res://shaders/toon_cel.gdshader")
const GROUP_NAME: StringName = &"furniture_enemies"
const PERCEPTION_INTERVAL: float = 0.1
const REPATH_INTERVAL: float = 0.25
const NAV_CHECK_INTERVAL: float = 0.5
const WAYPOINT_REACH: float = 0.5
const STUCK_WINDOW: float = 1.0
const NORMAL_SIGHT_SCALE: float = 1.0
const CLOSE_SENSE_RADIUS: float = 1.6
const FALL_LIMIT: float = 6.0

enum State { SLEEPING, AWAKENING, ATTACKING, COOLDOWN, SUSPICIOUS, SEARCHING, RETURNING, PATROLLING }
enum SearchPhase { GO_TO_SPOT, LOOK_AROUND }

@export var detection_radius: float = 6.0
@export var move_speed: float = 3.5
@export var attack_cooldown: float = 2.0
@export var leash_radius: float = 18.0

@export_group("Perception")
## Hearing radius = detection_radius * hearing_factor * player noise (0..1.3).
@export var hearing_factor: float = 0.65
## Share of the normal sight range that remains while the player sneaks.
@export_range(0.1, 1.0) var sneak_sight_factor: float = 0.45
## Total field of view of awake/patrolling enemies (sleepers sense in 360 degrees).
@export_range(30.0, 360.0) var vision_cone_degrees: float = 130.0
## Seconds of continuous clear stimulus (at the edge of range) until the enemy wakes.
@export var suspicion_time: float = 0.25
@export var suspicion_decay_time: float = 1.6
## While chasing, enemies see this many times farther than while sleeping.
@export var chase_sight_factor: float = 2.0
@export var lose_sight_time: float = 1.2
@export var eye_height: float = 0.9

@export_group("Behaviour")
@export var wake_time: float = 0.2
@export var alert_radius: float = 8.0
## Sleeping or patrolling enemies wake up instantly when the player gets this close and is in line of sight.
@export var ambush_radius: float = 2.2
@export var search_duration: float = 2.5
## World positions the enemy loops through while awake-idle. Empty = sleeps instead.
@export var patrol_points: Array[Vector3] = []
@export var patrol_speed_factor: float = 0.45
@export var patrol_pause: float = 1.0

@export_group("Disguise")
## Small price tag shown on the sleeping furniture, e.g. "199.-".
@export var price_tag_text: String = ""
## Height of the furniture's top above the origin (places tag and "?"/"!").
## 0 = measured from the visual meshes.
@export var marker_height: float = 0.0

@onready var visual_root: Node3D = $VisualRoot
@onready var touch_area: Area3D = $TouchArea
## Optional "Eyes" node somewhere below VisualRoot: only visible once awake.
@onready var _eyes: Node3D = visual_root.find_child("Eyes", true, false) as Node3D

var current_state: State = State.SLEEPING
var player: CharacterBody3D
var home_position: Vector3 = Vector3.ZERO
## 0..1 build-up before an enemy notices the player.
var suspicion: float = 0.0

var _cooldown_remaining: float = 0.0
var _home_yaw: float = 0.0
var _must_rearm: bool = false
var _defused: bool = false
var _base_visual_scale: Vector3 = Vector3.ONE
var _base_visual_position: Vector3 = Vector3.ZERO
var _wake_tween: Tween
var _tag_tween: Tween
var _state_time: float = 0.0
var _resting_state: State = State.SLEEPING

# Perception
var _perception_timer: float = 0.0
var _stimulus: float = 0.0
var _player_visible: bool = false
var _last_known_position: Vector3 = Vector3.ZERO
var _time_since_sensed: float = 0.0
var _alerted_timer: float = 0.0
var _pending_alert_delay: float = -1.0
var _pending_alert_position: Vector3 = Vector3.ZERO

# Searching / patrolling
var _search_phase: SearchPhase = SearchPhase.GO_TO_SPOT
var _search_time: float = 0.0
var _search_base_yaw: float = 0.0
var _patrol_index: int = 0
var _patrol_pause_left: float = 0.0

# Navigation / steering
var _nav_path: PackedVector3Array = PackedVector3Array()
var _nav_index: int = 0
var _nav_target: Vector3 = Vector3.INF
var _repath_timer: float = 0.0
var _nav_check_timer: float = 0.0
var _nav_available: bool = false
var _steer_side: float = 0.0
var _steer_cache_dir: Vector3 = Vector3.ZERO
var _steer_cache_timer: float = 0.0
var _wants_to_move: bool = false
var _intended_speed: float = 0.0
var _stuck_timer: float = 0.0
var _stuck_reference: Vector3 = Vector3.ZERO
var _stuck_count: int = 0
var _jiggle_timer: float = 0.0
var _jiggle_direction: Vector3 = Vector3.ZERO
var _last_floor_y: float = 0.0

# Feedback visuals
var _marker_label: Label3D
var _tag_label: Label3D
var _tag_base_position: Vector3 = Vector3.ZERO
var _marker_text: String = ""
var _exclaim_time: float = 0.0
var _fx_time: float = 0.0
var _shake_offset: Vector3 = Vector3.ZERO
var _shake_roll: float = 0.0
var _extra_shake: float = 0.0


func _ready() -> void:
	add_to_group(GROUP_NAME)
	player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	home_position = global_position
	_home_yaw = rotation.y
	_base_visual_scale = visual_root.scale
	_base_visual_position = visual_root.position
	_last_floor_y = global_position.y
	_stuck_reference = global_position
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(50.0)
	_apply_toon_materials(visual_root)
	touch_area.body_entered.connect(_on_touch_area_body_entered)
	_perception_timer = randf() * PERCEPTION_INTERVAL
	_create_markers()
	_enter_resting_state()


func _physics_process(delta: float) -> void:
	_state_time += delta
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody3D

	if should_apply_gravity() and not is_on_floor():
		velocity += get_gravity() * delta

	_wants_to_move = false
	_jiggle_timer = maxf(_jiggle_timer - delta, 0.0)
	_alerted_timer = maxf(_alerted_timer - delta, 0.0)
	_time_since_sensed += delta
	_tick_pending_alert(delta)
	_tick_perception(delta)
	_update_suspicion(delta)

	match current_state:
		State.SLEEPING:
			_stop_horizontal_motion(delta)
		State.SUSPICIOUS:
			_tick_suspicious(delta)
		State.AWAKENING:
			_stop_horizontal_motion(delta)
			if _state_time >= wake_time:
				_finish_awakening()
		State.ATTACKING:
			_tick_attacking(delta)
		State.COOLDOWN:
			_tick_cooldown(delta)
		State.SEARCHING:
			_tick_searching(delta)
		State.RETURNING:
			_tick_returning(delta)
		State.PATROLLING:
			_tick_patrolling(delta)

	move_and_slide()
	_post_move(delta)


func _process(delta: float) -> void:
	_update_visual_feedback(delta)


# ---------------------------------------------------------------------------
# Overridable hooks
# ---------------------------------------------------------------------------

func execute_attack(delta: float) -> void:
	_move_toward_player(delta, move_speed)


func on_player_hit() -> void:
	_must_rearm = true
	start_cooldown()


func on_cooldown_finished() -> void:
	pass


func should_apply_gravity() -> bool:
	return true


## True while touching the player should hurt. Subclasses narrow this down.
func is_dangerous() -> bool:
	return current_state == State.ATTACKING


## True while the attack is in a phase that must not be interrupted by losing
## sight of the player or hitting the leash (dashes, dives, teleports...).
func is_attack_committed() -> bool:
	return false


## Called whenever the enemy (re-)enters the ATTACKING state. Reset phases here.
func on_attack_started() -> void:
	pass


## Called once when the enemy finishes waking up from sleep or patrol.
func on_woke() -> void:
	pass


## Called when the enemy is back home and disguised as furniture again.
func on_disguise_restored() -> void:
	pass


## Return false to stop an enemy from picking the chase up again for now (e.g. exhausted).
func can_re_engage() -> bool:
	return true


# ---------------------------------------------------------------------------
# Public helpers
# ---------------------------------------------------------------------------

func start_cooldown() -> void:
	if current_state == State.COOLDOWN or _defused:
		return
	_cooldown_remaining = attack_cooldown
	_set_state(State.COOLDOWN)


func defuse_here() -> void:
	_defused = true
	_set_state(State.SLEEPING)
	velocity = Vector3.ZERO
	touch_area.set_deferred("monitoring", false)
	visual_root.rotation.z = PI * 0.5
	_hide_markers()


## Wakes the enemy up and sends it towards a position (used by alerts and levels).
func alert_to(world_position: Vector3) -> void:
	_last_known_position = world_position
	_time_since_sensed = 0.0
	if current_state == State.SLEEPING or current_state == State.SUSPICIOUS or current_state == State.PATROLLING:
		_begin_awakening()


func get_target_position() -> Vector3:
	if _player_visible and is_instance_valid(player):
		return player.global_position
	return _last_known_position


func can_see_player() -> bool:
	return _player_visible


func is_disguised() -> bool:
	return current_state == State.SLEEPING or (current_state == State.SUSPICIOUS and _resting_state == State.SLEEPING)


func get_state_time() -> float:
	return _state_time


func reset_to_sleeping() -> void:
	_kill_tweens()
	_cooldown_remaining = 0.0
	_must_rearm = true
	_defused = false
	suspicion = 0.0
	_stimulus = 0.0
	_player_visible = false
	_time_since_sensed = 99.0
	_alerted_timer = 0.0
	_pending_alert_delay = -1.0
	_patrol_index = 0
	_patrol_pause_left = 0.0
	_extra_shake = 0.0
	_exclaim_time = 0.0
	_clear_navigation()
	_stuck_count = 0
	_jiggle_timer = 0.0
	global_position = home_position
	rotation.y = _home_yaw
	velocity = Vector3.ZERO
	_last_floor_y = home_position.y
	_stuck_reference = home_position
	visual_root.rotation = Vector3.ZERO
	visual_root.scale = _base_visual_scale
	visual_root.position = _base_visual_position
	_shake_offset = Vector3.ZERO
	_shake_roll = 0.0
	touch_area.set_deferred("monitoring", true)
	_hide_markers()
	_enter_resting_state(true)
	on_cooldown_finished()


# ---------------------------------------------------------------------------
# State machine
# ---------------------------------------------------------------------------

func _set_state(new_state: State) -> void:
	if new_state == current_state:
		return
	var old_state: State = current_state
	current_state = new_state
	_state_time = 0.0
	_stuck_count = 0
	_stuck_timer = 0.0
	_stuck_reference = global_position
	match new_state:
		State.SLEEPING:
			_resting_state = State.SLEEPING
			suspicion = 0.0
			if old_state != State.SUSPICIOUS:
				_restore_price_tag(true)
				on_disguise_restored()
		State.PATROLLING:
			_resting_state = State.PATROLLING
			suspicion = 0.0
			_patrol_pause_left = 0.0
			_hide_price_tag(false)
		State.SUSPICIOUS:
			SoundManager.play_sfx_at(&"alert", global_position)
		State.AWAKENING:
			_start_awakening_fx()
		State.ATTACKING:
			suspicion = 0.0
			_clear_navigation()
			on_attack_started()
		State.SEARCHING:
			_search_phase = SearchPhase.GO_TO_SPOT
			_search_time = 0.0
			_clear_navigation()
		State.RETURNING:
			_clear_navigation()
		State.COOLDOWN:
			_clear_navigation()
	state_changed.emit(old_state, new_state)


func _enter_resting_state(quiet: bool = false) -> void:
	var target_state: State = State.PATROLLING if (not patrol_points.is_empty() and not _defused) else State.SLEEPING
	_resting_state = target_state
	current_state = target_state
	_state_time = 0.0
	if target_state == State.SLEEPING:
		_restore_price_tag(not quiet)
	else:
		_hide_price_tag(false)


func _begin_awakening() -> void:
	_set_state(State.AWAKENING)


func _start_awakening_fx() -> void:
	SoundManager.play_sfx_at(&"aggro", global_position)
	_pop_price_tag()
	_show_marker("!", 1.0)
	_extra_shake = 1.0
	var resting_scale: Vector3 = _base_visual_scale
	if _wake_tween != null and _wake_tween.is_valid():
		_wake_tween.kill()
	_wake_tween = create_tween()
	_wake_tween.tween_property(visual_root, "scale", resting_scale * Vector3(1.12, 0.86, 1.12), 0.12)
	_wake_tween.tween_property(visual_root, "scale", resting_scale * Vector3(0.94, 1.1, 0.94), 0.12)
	_wake_tween.tween_property(visual_root, "scale", resting_scale, 0.1)
	_alert_neighbors()
	woke_up.emit()
	on_woke()


func _finish_awakening() -> void:
	player_spotted.emit()
	SoundManager.play_sfx_at(&"attack", global_position)
	_set_state(State.ATTACKING)


func _resume_chase() -> void:
	suspicion = 0.0
	_show_marker("!", 0.6)
	SoundManager.play_sfx_at(&"alert", global_position)
	player_spotted.emit()
	_set_state(State.ATTACKING)


func _give_up() -> void:
	player_lost.emit()
	_set_state(State.RETURNING)


func _tick_suspicious(delta: float) -> void:
	_stop_horizontal_motion(delta)
	if _resting_state == State.PATROLLING:
		_face_toward(_last_known_position, delta)


func _tick_attacking(delta: float) -> void:
	var committed: bool = is_attack_committed()
	var from_home: float = global_position.distance_to(home_position)
	if from_home > leash_radius and (not committed or from_home > leash_radius * 1.6):
		_give_up()
		return
	if not committed and _time_since_sensed > lose_sight_time:
		player_lost.emit()
		_set_state(State.SEARCHING)
		return
	execute_attack(delta)


func _tick_cooldown(delta: float) -> void:
	_stop_horizontal_motion(delta)
	_cooldown_remaining = maxf(_cooldown_remaining - delta, 0.0)
	if _cooldown_remaining > 0.0:
		return
	on_cooldown_finished()
	if current_state != State.COOLDOWN:
		return
	var distance: float = INF
	if is_instance_valid(player):
		distance = global_position.distance_to(player.global_position)
	if _player_visible and not _must_rearm and can_re_engage() and distance <= detection_radius * 1.5 \
			and global_position.distance_to(home_position) <= leash_radius:
		_resume_chase()
	else:
		_set_state(State.RETURNING)


func _tick_searching(delta: float) -> void:
	if _search_phase == SearchPhase.GO_TO_SPOT:
		var spot_distance: float = _horizontal_distance(_last_known_position)
		if spot_distance < 1.2 or _state_time > 7.0 or _stuck_count >= 3:
			_search_phase = SearchPhase.LOOK_AROUND
			_search_time = 0.0
			_search_base_yaw = rotation.y
			_stop_horizontal_motion(delta)
		else:
			_move_safely_toward(_last_known_position, move_speed * 0.85, delta)
	else:
		_stop_horizontal_motion(delta)
		_search_time += delta
		rotation.y = _search_base_yaw + sin(_search_time * 2.4) * 1.3
		if _search_time >= search_duration:
			_set_state(State.RETURNING)


func _tick_returning(delta: float) -> void:
	var destination: Vector3 = _return_destination()
	var horizontal_offset: float = _horizontal_distance(destination)
	if horizontal_offset < 0.35 and absf(global_position.y - destination.y) < 1.2:
		_settle_at_rest()
		return
	if _stuck_count >= 6:
		_snap_home()
		return
	_move_safely_toward(destination, move_speed * 0.85, delta)
	if horizontal_offset < 2.0 and _resting_state == State.SLEEPING:
		rotation.y = lerp_angle(rotation.y, _home_yaw, minf(6.0 * delta, 1.0))


func _tick_patrolling(delta: float) -> void:
	if patrol_points.is_empty() or _defused:
		_enter_resting_state()
		return
	_patrol_index = clampi(_patrol_index, 0, patrol_points.size() - 1)
	if _patrol_pause_left > 0.0:
		_stop_horizontal_motion(delta)
		_patrol_pause_left -= delta
		rotation.y += sin(_state_time * 2.0) * 0.6 * delta
		if _patrol_pause_left <= 0.0:
			_patrol_index = (_patrol_index + 1) % patrol_points.size()
		return
	var target_point: Vector3 = patrol_points[_patrol_index]
	if _horizontal_distance(target_point) < 0.7 or _stuck_count >= 4:
		_patrol_pause_left = patrol_pause
		_stuck_count = 0
		return
	_move_safely_toward(target_point, move_speed * patrol_speed_factor, delta)


func _return_destination() -> Vector3:
	if _resting_state == State.PATROLLING and not patrol_points.is_empty():
		var best_index: int = 0
		var best_distance: float = INF
		for index: int in range(patrol_points.size()):
			var point_distance: float = global_position.distance_to(patrol_points[index])
			if point_distance < best_distance:
				best_distance = point_distance
				best_index = index
		_patrol_index = best_index
		return patrol_points[best_index]
	return home_position


func _settle_at_rest() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _resting_state == State.PATROLLING and not patrol_points.is_empty():
		_set_state(State.PATROLLING)
	else:
		rotation.y = _home_yaw
		_set_state(State.SLEEPING)


func _snap_home() -> void:
	global_position = home_position
	velocity = Vector3.ZERO
	_clear_navigation()
	_settle_at_rest()


func _post_move(delta: float) -> void:
	if is_on_floor():
		_last_floor_y = global_position.y
	elif global_position.y < _last_floor_y - FALL_LIMIT or global_position.y < home_position.y - 30.0:
		_recover_from_fall()
		return
	_update_stuck(delta)
	if is_dangerous():
		_check_touch()


func _recover_from_fall() -> void:
	global_position = home_position
	velocity = Vector3.ZERO
	_last_floor_y = home_position.y
	_clear_navigation()
	_must_rearm = true
	start_cooldown()


# ---------------------------------------------------------------------------
# Perception
# ---------------------------------------------------------------------------

func _tick_perception(delta: float) -> void:
	if _defused or not is_instance_valid(player):
		_stimulus = 0.0
		_player_visible = false
		return
	_perception_timer -= delta
	if _perception_timer > 0.0:
		return
	_perception_timer = PERCEPTION_INTERVAL
	_run_perception()


func _uses_vision_cone() -> bool:
	match current_state:
		State.PATROLLING, State.SEARCHING, State.RETURNING, State.COOLDOWN:
			return true
		State.SUSPICIOUS:
			return _resting_state == State.PATROLLING
	return false


func _run_perception() -> void:
	var to_player: Vector3 = player.global_position - global_position
	var distance: float = to_player.length()
	if _must_rearm:
		if distance > detection_radius * 1.35:
			_must_rearm = false
		_stimulus = 0.0
		_player_visible = false
		return

	if (current_state == State.SLEEPING or current_state == State.PATROLLING) \
			and distance <= ambush_radius and _has_line_of_sight():
		# Ambush: no build-up, the furniture jumps up right away.
		_player_visible = true
		_stimulus = 0.0
		_last_known_position = player.global_position
		_time_since_sensed = 0.0
		suspicion = 1.0
		_begin_awakening()
		return

	var noise: float = _player_noise()
	var sight_scale: float = sneak_sight_factor if _player_is_sneaking() else NORMAL_SIGHT_SCALE
	var sight_range: float = detection_radius * sight_scale
	var hear_range: float = detection_radius * hearing_factor * noise
	match current_state:
		State.ATTACKING, State.AWAKENING:
			sight_range *= chase_sight_factor
			hear_range *= 1.5
	if _alerted_timer > 0.0:
		sight_range *= 1.6

	var cone_ok: bool = true
	if _uses_vision_cone() and distance > CLOSE_SENSE_RADIUS:
		var flat_to_player: Vector3 = Vector3(to_player.x, 0.0, to_player.z)
		var forward: Vector3 = -global_transform.basis.z
		forward.y = 0.0
		if flat_to_player.length_squared() > 0.0001 and forward.length_squared() > 0.0001:
			cone_ok = forward.angle_to(flat_to_player) <= deg_to_rad(vision_cone_degrees * 0.5)

	var has_line: bool = false
	if distance <= maxf(sight_range, hear_range):
		has_line = _has_line_of_sight()
	var sees: bool = has_line and cone_ok and distance <= sight_range
	var hears: bool = noise > 0.0 and distance <= hear_range * (1.0 if has_line else 0.6)

	_player_visible = sees
	_stimulus = 0.0
	if sees:
		_stimulus = 1.0 + 2.0 * (1.0 - distance / maxf(sight_range, 0.01))
	if hears:
		var hear_strength: float = 0.6 + 1.2 * (1.0 - distance / maxf(hear_range, 0.01))
		_stimulus = maxf(_stimulus, hear_strength)
	if sees or hears:
		_last_known_position = player.global_position
		_time_since_sensed = 0.0


func _has_line_of_sight() -> bool:
	var eye_position: Vector3 = global_position + Vector3.UP * eye_height
	var low_target: float = 0.6 if _player_is_sneaking() else 1.0
	var high_target: float = 1.0 if _player_is_sneaking() else 1.6
	for target_height: float in [low_target, high_target]:
		var target_point: Vector3 = player.global_position + Vector3.UP * target_height
		if _raycast_world(eye_position, target_point).is_empty():
			return true
	return false


func _player_is_sneaking() -> bool:
	if is_instance_valid(player) and player.has_method("is_sneaking"):
		return bool(player.call("is_sneaking"))
	return false


func _player_noise() -> float:
	if is_instance_valid(player) and player.has_method("get_noise_level"):
		return float(player.call("get_noise_level"))
	return 1.0


func _update_suspicion(delta: float) -> void:
	if _defused:
		suspicion = 0.0
		return
	match current_state:
		State.ATTACKING, State.AWAKENING, State.COOLDOWN:
			suspicion = 0.0
			return
	if _stimulus > 0.0:
		var gain: float = _stimulus / maxf(suspicion_time, 0.05)
		if _uses_vision_cone():
			gain *= 2.0
		if _alerted_timer > 0.0:
			gain *= 1.5
		suspicion = minf(suspicion + gain * delta, 1.0)
	elif _alerted_timer > 0.0:
		suspicion = move_toward(suspicion, 0.85, delta * 0.2)
	else:
		suspicion = maxf(suspicion - delta / maxf(suspicion_decay_time, 0.05), 0.0)

	match current_state:
		State.SLEEPING, State.PATROLLING:
			if suspicion > 0.02 and _stimulus > 0.0:
				_set_state(State.SUSPICIOUS)
		State.SUSPICIOUS:
			if suspicion >= 1.0:
				_begin_awakening()
			elif suspicion <= 0.0:
				_set_state(_resting_state)
		State.SEARCHING, State.RETURNING:
			if suspicion >= 1.0 and can_re_engage():
				_resume_chase()


# ---------------------------------------------------------------------------
# Group alert
# ---------------------------------------------------------------------------

func _alert_neighbors() -> void:
	var own_eye: Vector3 = global_position + Vector3.UP * eye_height
	for node: Node in get_tree().get_nodes_in_group(GROUP_NAME):
		var other: FurnitureEnemy = node as FurnitureEnemy
		if other == null or other == self or other._defused:
			continue
		match other.current_state:
			State.SLEEPING, State.SUSPICIOUS, State.PATROLLING:
				pass
			_:
				continue
		var neighbor_distance: float = global_position.distance_to(other.global_position)
		if neighbor_distance > alert_radius:
			continue
		if neighbor_distance > 5.0:
			var other_eye: Vector3 = other.global_position + Vector3.UP * other.eye_height
			if not _raycast_world(own_eye, other_eye).is_empty():
				continue
		other.receive_alert(_last_known_position, randf_range(0.1, 0.5))


## Another enemy woke up nearby: become suspicious after a short delay.
func receive_alert(source_position: Vector3, delay: float) -> void:
	if _defused:
		return
	_pending_alert_delay = delay
	_pending_alert_position = source_position


func _tick_pending_alert(delta: float) -> void:
	if _pending_alert_delay < 0.0:
		return
	_pending_alert_delay -= delta
	if _pending_alert_delay > 0.0:
		return
	_pending_alert_delay = -1.0
	match current_state:
		State.SLEEPING, State.SUSPICIOUS, State.PATROLLING:
			_alerted_timer = 4.0
			suspicion = maxf(suspicion, 0.55)
			_last_known_position = _pending_alert_position
			if current_state != State.SUSPICIOUS:
				_set_state(State.SUSPICIOUS)


# ---------------------------------------------------------------------------
# Navigation and steering
# ---------------------------------------------------------------------------

func is_navigation_available() -> bool:
	if not is_inside_tree():
		return false
	var map: RID = get_world_3d().navigation_map
	if not map.is_valid():
		return false
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	return NavigationServer3D.map_get_regions(map).size() > 0


func _clear_navigation() -> void:
	_nav_path = PackedVector3Array()
	_nav_index = 0
	_nav_target = Vector3.INF
	_repath_timer = 0.0
	_steer_cache_timer = 0.0


func _move_toward_player(delta: float, speed: float) -> void:
	if not is_instance_valid(player):
		_stop_horizontal_motion(delta)
		return
	_move_safely_toward(get_target_position(), speed, delta)


func _player_direction() -> Vector3:
	var direction: Vector3 = get_target_position() - global_position
	direction.y = 0.0
	return direction.normalized()


func _move_safely_toward(target_position: Vector3, speed: float, delta: float) -> void:
	var movement_direction: Vector3 = _desired_direction(target_position, delta)
	if movement_direction == Vector3.ZERO:
		_stop_horizontal_motion(delta)
		return
	_face_direction(movement_direction, delta)
	_move_horizontally(movement_direction, speed, delta)
	_wants_to_move = true
	_intended_speed = speed


## Horizontal unit direction towards a target following the navmesh (or local
## steering when no navmesh exists). Vector3.ZERO means "nothing to do".
func _desired_direction(target_position: Vector3, delta: float) -> Vector3:
	var flat_offset: Vector3 = target_position - global_position
	flat_offset.y = 0.0
	if flat_offset.length_squared() <= 0.0025:
		return Vector3.ZERO
	if _jiggle_timer > 0.0:
		return _jiggle_direction

	_nav_check_timer -= delta
	if _nav_check_timer <= 0.0:
		_nav_check_timer = NAV_CHECK_INTERVAL
		_nav_available = is_navigation_available()
	if _nav_available:
		var steer_point: Vector3 = _navigation_steer_point(target_position, delta)
		if steer_point != Vector3.INF:
			var path_offset: Vector3 = steer_point - global_position
			path_offset.y = 0.0
			if path_offset.length_squared() > 0.0004:
				return path_offset.normalized()
			return Vector3.ZERO
	return _fallback_direction(flat_offset.normalized(), target_position, delta)


func _navigation_steer_point(target_position: Vector3, delta: float) -> Vector3:
	_repath_timer -= delta
	if _repath_timer <= 0.0 or _nav_target.distance_to(target_position) > 3.0:
		_request_path(target_position)
	if _nav_path.size() < 2:
		return Vector3.INF
	while _nav_index < _nav_path.size() - 1 and _horizontal_distance(_nav_path[_nav_index]) < WAYPOINT_REACH:
		_nav_index += 1
	var waypoint: Vector3 = _nav_path[_nav_index]
	if _nav_index >= _nav_path.size() - 1 and _horizontal_distance(waypoint) < 0.4:
		# End of the path: finish the last metres straight at the real target.
		if _horizontal_distance(target_position) < 2.5:
			return target_position
		return global_position
	return waypoint


func _request_path(target_position: Vector3) -> void:
	_repath_timer = REPATH_INTERVAL + randf() * 0.05
	_nav_target = target_position
	var map: RID = get_world_3d().navigation_map
	var goal: Vector3 = NavigationServer3D.map_get_closest_point(map, target_position)
	var new_path: PackedVector3Array = NavigationServer3D.map_get_path(map, global_position, goal, true)
	if new_path.size() < 2:
		_nav_path = PackedVector3Array()
		_nav_index = 0
		return
	_nav_path = new_path
	_nav_index = 1


func _fallback_direction(desired_direction: Vector3, target_position: Vector3, delta: float) -> Vector3:
	_steer_cache_timer -= delta
	if _steer_cache_timer <= 0.0:
		_steer_cache_timer = 0.12
		_steer_cache_dir = _choose_safe_direction(desired_direction, target_position)
	return _steer_cache_dir


func _choose_safe_direction(desired_direction: Vector3, target_position: Vector3) -> Vector3:
	var angles: Array[float] = [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0, PI * 3.0 / 4.0, -PI * 3.0 / 4.0, PI]
	var best_direction: Vector3 = Vector3.ZERO
	var best_angle: float = 0.0
	var best_score: float = -INF
	for angle: float in angles:
		var candidate: Vector3 = desired_direction.rotated(Vector3.UP, angle).normalized()
		if not _has_ground_ahead(candidate) or _has_wall_ahead(candidate):
			continue
		var next_position: Vector3 = global_position + candidate * 1.5
		var score: float = global_position.distance_to(target_position) - next_position.distance_to(target_position)
		# Stick to the side we already slide along to avoid dithering at corners.
		if _steer_side != 0.0 and angle != 0.0 and signf(angle) != _steer_side:
			score -= 0.45
		if score > best_score:
			best_score = score
			best_direction = candidate
			best_angle = angle
	if best_direction != Vector3.ZERO:
		if best_angle == 0.0:
			_steer_side = 0.0
		else:
			_steer_side = signf(best_angle)
	return best_direction


func _has_ground_ahead(direction: Vector3) -> bool:
	var ray_start: Vector3 = global_position + direction * 0.9 + Vector3.UP * 1.25
	return not _raycast_world(ray_start, ray_start + Vector3.DOWN * 2.5).is_empty()


func _has_wall_ahead(direction: Vector3) -> bool:
	var sideways: Vector3 = Vector3(-direction.z, 0.0, direction.x) * 0.35
	for lateral: Vector3 in [Vector3.ZERO, sideways, -sideways]:
		var ray_start: Vector3 = global_position + Vector3.UP * 0.8 + lateral
		if not _raycast_world(ray_start, ray_start + direction * 1.25).is_empty():
			return true
	return false


func _raycast_world(ray_start: Vector3, ray_end: Vector3) -> Dictionary:
	var excluded_bodies: Array[RID] = [get_rid()]
	if is_instance_valid(player):
		excluded_bodies.append(player.get_rid())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		ray_start,
		ray_end,
		collision_mask,
		excluded_bodies
	)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _update_stuck(delta: float) -> void:
	if not _wants_to_move:
		_stuck_timer = 0.0
		_stuck_reference = global_position
		return
	_stuck_timer += delta
	if _stuck_timer < STUCK_WINDOW:
		return
	_stuck_timer = 0.0
	var moved: float = Vector2(global_position.x - _stuck_reference.x, global_position.z - _stuck_reference.z).length()
	_stuck_reference = global_position
	var expected: float = _intended_speed * STUCK_WINDOW
	var near_target: bool = false
	if is_instance_valid(player) and current_state == State.ATTACKING:
		near_target = _horizontal_distance(player.global_position) < 1.8
	if moved < maxf(0.2, expected * 0.18) and not near_target:
		_on_stuck()
	elif moved > expected * 0.5:
		_stuck_count = 0


func _on_stuck() -> void:
	_stuck_count += 1
	_clear_navigation()
	_steer_cache_timer = 0.0
	_steer_side = -_steer_side
	var heading: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if heading.length_squared() < 0.01:
		heading = -global_transform.basis.z
	heading.y = 0.0
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var sideways: Vector3 = Vector3(-heading.z, 0.0, heading.x).normalized() * side
	_jiggle_direction = (sideways * 1.0 - heading.normalized() * 0.35).normalized()
	_jiggle_timer = 0.5
	if _stuck_count >= 4 and current_state == State.ATTACKING and not is_attack_committed():
		_give_up()


func _horizontal_distance(point: Vector3) -> float:
	return Vector2(global_position.x - point.x, global_position.z - point.z).length()


func _is_at_home() -> bool:
	var horizontal_offset: Vector2 = Vector2(global_position.x - home_position.x, global_position.z - home_position.z)
	return horizontal_offset.length() < 0.3 and absf(global_position.y - home_position.y) < 0.6


func _face_direction(direction: Vector3, delta: float) -> void:
	if direction.length_squared() <= 0.001:
		return
	var target_yaw: float = atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(8.0 * delta, 1.0))


func _face_toward(world_point: Vector3, delta: float) -> void:
	var direction: Vector3 = world_point - global_position
	direction.y = 0.0
	_face_direction(direction, delta)


func _move_horizontally(direction: Vector3, speed: float, delta: float) -> void:
	velocity.x = move_toward(velocity.x, direction.x * speed, speed * 6.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, speed * 6.0 * delta)


func _stop_horizontal_motion(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, move_speed * 6.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, move_speed * 6.0 * delta)


# ---------------------------------------------------------------------------
# Touching the player
# ---------------------------------------------------------------------------

func _check_touch() -> void:
	if not touch_area.monitoring:
		return
	for body: Node3D in touch_area.get_overlapping_bodies():
		if body.is_in_group("player"):
			_hit_player(body)
			return


func _on_touch_area_body_entered(body: Node3D) -> void:
	if not is_dangerous() or not body.is_in_group("player"):
		return
	_hit_player(body)


func _hit_player(body: Node3D) -> void:
	if body.has_method("take_damage"):
		body.call("take_damage", 1)
	on_player_hit()


# ---------------------------------------------------------------------------
# Visuals: toon materials, markers, price tag, shaking
# ---------------------------------------------------------------------------

static func make_toon_material(source: StandardMaterial3D) -> ShaderMaterial:
	var toon_material: ShaderMaterial = ShaderMaterial.new()
	toon_material.shader = TOON_SHADER
	toon_material.set_shader_parameter("albedo_color", source.albedo_color)
	toon_material.set_shader_parameter("use_albedo_texture", source.albedo_texture != null)
	toon_material.set_shader_parameter(
		"texture_scale",
		Vector2(source.uv1_scale.x, source.uv1_scale.y)
	)
	if source.albedo_texture != null:
		toon_material.set_shader_parameter("albedo_texture", source.albedo_texture)
	return toon_material


## One-shot dust/feather burst used for poofs, landings and cushion impacts.
static func spawn_puff(parent: Node, world_position: Vector3, color: Color, amount: int = 14, speed: float = 3.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var particles: CPUParticles3D = CPUParticles3D.new()
	var puff_mesh: SphereMesh = SphereMesh.new()
	puff_mesh.radius = 0.11
	puff_mesh.height = 0.22
	puff_mesh.radial_segments = 6
	puff_mesh.rings = 3
	var puff_material: StandardMaterial3D = StandardMaterial3D.new()
	puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_material.albedo_color = color
	puff_mesh.material = puff_material
	particles.mesh = puff_mesh
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = 0.7
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = speed * 0.4
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0.0, -2.5, 0.0)
	particles.damping_min = 2.0
	particles.damping_max = 4.0
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	particles.scale_amount_curve = shrink
	parent.add_child(particles)
	particles.global_position = world_position
	particles.emitting = true
	parent.get_tree().create_timer(1.2).timeout.connect(particles.queue_free)


static func convert_to_toon(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance.material_override is StandardMaterial3D:
			mesh_instance.material_override = make_toon_material(
				mesh_instance.material_override as StandardMaterial3D
			)
		elif mesh_instance.mesh != null:
			for surface_index: int in range(mesh_instance.mesh.get_surface_count()):
				var source_material: Material = mesh_instance.get_surface_override_material(surface_index)
				if source_material == null:
					source_material = mesh_instance.mesh.surface_get_material(surface_index)
				if source_material is StandardMaterial3D:
					mesh_instance.set_surface_override_material(
						surface_index,
						make_toon_material(source_material as StandardMaterial3D)
					)
	for child: Node in node.get_children():
		convert_to_toon(child)


func _apply_toon_materials(node: Node) -> void:
	convert_to_toon(node)


func _make_toon_material(source: StandardMaterial3D) -> ShaderMaterial:
	return make_toon_material(source)


func _measure_visual_top() -> float:
	var top: float = 0.0
	var inverse: Transform3D = global_transform.affine_inverse()
	var pending: Array[Node] = [visual_root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		pending.append_array(node.get_children())
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var local_box: AABB = (inverse * mesh_instance.global_transform) * mesh_instance.get_aabb()
		top = maxf(top, local_box.end.y)
	return top if top > 0.3 else 1.6


func _create_markers() -> void:
	var top: float = marker_height if marker_height > 0.0 else _measure_visual_top()
	var tag_height: float = top + 0.25
	var question_height: float = top + 0.35
	if price_tag_text != "":
		question_height = tag_height + 0.55
	_marker_label = _make_label("?", Color(1.0, 0.86, 0.2), Color(0.18, 0.06, 0.0), 96, 0.008)
	_marker_label.position = Vector3(0.0, question_height, 0.0)
	_marker_label.visible = false
	add_child(_marker_label)
	if price_tag_text != "":
		_tag_label = _make_price_tag_label(price_tag_text)
		_tag_base_position = Vector3(0.0, tag_height, 0.0)
		_tag_label.position = _tag_base_position
		add_child(_tag_label)


func _make_label(text_value: String, color: Color, outline_color: Color, font_size_value: int, pixel: float) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text_value
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = font_size_value
	label.pixel_size = pixel
	label.outline_size = maxi(int(font_size_value / 5.0), 6)
	label.modulate = color
	label.outline_modulate = outline_color
	label.shaded = false
	label.double_sided = true
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	return label


## Golden price tag: same size and placement as the shop tags, but gold instead of cream.
## Faces the enemy's forward direction (-Z) like the shop tags face the aisle.
func _make_price_tag_label(text_value: String) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text_value
	label.font_size = 72
	label.pixel_size = 0.004
	label.outline_size = 12
	label.modulate = Color(0.9, 0.66, 0.12)
	label.outline_modulate = Color(0.25, 0.17, 0.02)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.rotation.y = PI
	label.shaded = false
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	return label


func _show_marker(text_value: String, duration: float) -> void:
	_exclaim_time = duration
	_set_marker_text(text_value)
	_marker_label.visible = true
	_marker_label.modulate = Color(1.0, 0.35, 0.2) if text_value == "!" else Color(1.0, 0.86, 0.2)
	_marker_label.scale = Vector3.ONE * 1.5


func _set_marker_text(text_value: String) -> void:
	if _marker_text != text_value:
		_marker_text = text_value
		_marker_label.text = text_value


func _hide_markers() -> void:
	_exclaim_time = 0.0
	if _marker_label != null:
		_marker_label.visible = false


func _pop_price_tag() -> void:
	if _tag_label == null or not _tag_label.visible:
		return
	if _tag_tween != null and _tag_tween.is_valid():
		_tag_tween.kill()
	_tag_tween = create_tween()
	_tag_tween.tween_property(_tag_label, "scale", Vector3.ONE * 1.5, 0.08)
	_tag_tween.set_parallel(true)
	_tag_tween.tween_property(_tag_label, "position:y", _tag_base_position.y + 0.9, 0.4).set_delay(0.08)
	_tag_tween.tween_property(_tag_label, "modulate:a", 0.0, 0.3).set_delay(0.18)
	_tag_tween.set_parallel(false)
	_tag_tween.tween_callback(_hide_price_tag.bind(false))


func _hide_price_tag(kill_tween: bool = true) -> void:
	if _tag_label == null:
		return
	if kill_tween and _tag_tween != null and _tag_tween.is_valid():
		_tag_tween.kill()
	_tag_label.visible = false


func _restore_price_tag(animate: bool) -> void:
	if _tag_label == null:
		return
	if _tag_tween != null and _tag_tween.is_valid():
		_tag_tween.kill()
	_tag_label.visible = true
	_tag_label.position = _tag_base_position
	var color: Color = _tag_label.modulate
	color.a = 1.0
	_tag_label.modulate = color
	if animate:
		_tag_label.scale = Vector3.ONE * 0.01
		_tag_tween = create_tween()
		_tag_tween.tween_property(_tag_label, "scale", Vector3.ONE, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tag_label.scale = Vector3.ONE


func _kill_tweens() -> void:
	if _wake_tween != null and _wake_tween.is_valid():
		_wake_tween.kill()
	if _tag_tween != null and _tag_tween.is_valid():
		_tag_tween.kill()


func _set_shake(offset: Vector3, roll: float) -> void:
	visual_root.position += offset - _shake_offset
	visual_root.rotation.z += roll - _shake_roll
	_shake_offset = offset
	_shake_roll = roll


func _update_visual_feedback(delta: float) -> void:
	if not is_inside_tree() or _marker_label == null:
		return
	_fx_time += delta
	_extra_shake = move_toward(_extra_shake, 0.0, delta * 2.2)
	# Eyes only appear once awake, so sleeping furniture looks like regular furniture.
	if _eyes != null:
		_eyes.visible = not is_disguised()

	# No shaking or "?" while disguised: the golden price tag is the only tell.
	var shake_amount: float = 0.0
	var show_question: bool = current_state == State.SEARCHING
	if current_state == State.SUSPICIOUS and not is_disguised():
		shake_amount = suspicion * 0.45
	shake_amount += _extra_shake
	var shake_position: Vector3 = Vector3(sin(_fx_time * 53.0), 0.0, cos(_fx_time * 47.0)) * 0.05 * shake_amount
	var shake_roll: float = sin(_fx_time * 41.0) * 0.12 * shake_amount
	_set_shake(shake_position, shake_roll)

	if _exclaim_time > 0.0:
		_exclaim_time -= delta
		_marker_label.scale = _marker_label.scale.lerp(Vector3.ONE, minf(delta * 10.0, 1.0))
		if _exclaim_time <= 0.0:
			_marker_label.visible = false
	elif show_question:
		_set_marker_text("?")
		_marker_label.visible = true
		var strength: float = 1.0 if current_state == State.SEARCHING else clampf(suspicion, 0.0, 1.0)
		_marker_label.scale = Vector3.ONE * (0.55 + 0.55 * strength + sin(_fx_time * 10.0) * 0.05)
		_marker_label.modulate = Color(1.0, 0.9, 0.25).lerp(Color(1.0, 0.45, 0.15), strength)
	else:
		_marker_label.visible = false
