extends FurnitureEnemy
class_name FlyingArmchair
## Armchair that flaps its pillow "wings", lifts off, hovers above the player while
## predicting where they run, shakes (telegraph) and then dives on a locked target.
## After the crash landing it is stunned for attack_cooldown seconds.

enum FlightPhase { READY, LIFTING, HOVERING, TELEGRAPH, DIVING }

@export var lift_height: float = 4.0
@export var hover_speed: float = 4.8
@export var hover_time: float = 2.6
@export var pause_duration: float = 0.55
@export var dive_speed: float = 16.0
@export var dive_horizontal_speed: float = 11.0
## How many seconds ahead the armchair leads the player while hovering.
@export var prediction_time: float = 0.55
## Distance to the predicted spot at which the armchair stops tracking and dives.
@export var dive_trigger_distance: float = 1.4

var _flight_phase: FlightPhase = FlightPhase.READY
var _phase_time: float = 0.0
var _hover_y: float = 0.0
var _dive_horizontal_velocity: Vector3 = Vector3.ZERO
var _wing_left: Node3D
var _wing_right: Node3D
var _landing_tween: Tween


func _ready() -> void:
	super._ready()
	_wing_left = visual_root.get_node_or_null("LeftWing") as Node3D
	_wing_right = visual_root.get_node_or_null("RightWing") as Node3D


func _process(delta: float) -> void:
	super._process(delta)
	var airborne: bool = current_state == State.ATTACKING and _flight_phase != FlightPhase.READY \
			and _flight_phase != FlightPhase.DIVING
	var flap: float = sin(Time.get_ticks_msec() * 0.001 * 20.0) * 0.55 if airborne else 0.0
	if _wing_left != null:
		_wing_left.rotation.z = lerpf(_wing_left.rotation.z, -flap + (0.0 if airborne else 0.35), minf(delta * 20.0, 1.0))
	if _wing_right != null:
		_wing_right.rotation.z = lerpf(_wing_right.rotation.z, flap - (0.0 if airborne else 0.35), minf(delta * 20.0, 1.0))


func reset_to_sleeping() -> void:
	_kill_landing_tween()
	_flight_phase = FlightPhase.READY
	_phase_time = 0.0
	super.reset_to_sleeping()


func execute_attack(delta: float) -> void:
	_phase_time += delta
	match _flight_phase:
		FlightPhase.READY:
			_begin_flight()
		FlightPhase.LIFTING:
			_tick_lifting(delta)
		FlightPhase.HOVERING:
			_tick_hovering(delta)
		FlightPhase.TELEGRAPH:
			_tick_telegraph(delta)
		FlightPhase.DIVING:
			_tick_diving(delta)


func should_apply_gravity() -> bool:
	if current_state != State.ATTACKING:
		return true
	return _flight_phase == FlightPhase.READY or _flight_phase == FlightPhase.DIVING


func is_dangerous() -> bool:
	return current_state == State.ATTACKING and _flight_phase == FlightPhase.DIVING


func is_attack_committed() -> bool:
	return _flight_phase == FlightPhase.TELEGRAPH or _flight_phase == FlightPhase.DIVING


func on_attack_started() -> void:
	_kill_landing_tween()
	visual_root.rotation.x = 0.0
	_set_flight_phase(FlightPhase.READY)


func on_cooldown_finished() -> void:
	_set_flight_phase(FlightPhase.READY)


func _set_flight_phase(new_phase: FlightPhase) -> void:
	_flight_phase = new_phase
	_phase_time = 0.0


func _begin_flight() -> void:
	var ceiling_hit: Dictionary = _raycast_world(
		global_position + Vector3.UP * 1.0,
		global_position + Vector3.UP * (lift_height + 1.6)
	)
	var available: float = lift_height
	if not ceiling_hit.is_empty():
		var ceiling_point: Vector3 = ceiling_hit["position"]
		available = clampf(ceiling_point.y - global_position.y - 1.9, 1.2, lift_height)
	_hover_y = global_position.y + available
	_set_flight_phase(FlightPhase.LIFTING)
	SoundManager.play_sfx_at(&"whoosh", global_position)


func _hold_height(delta: float) -> void:
	var error: float = _hover_y - global_position.y + sin(_state_time * 3.0) * 0.08
	velocity.y = clampf(error * 6.0, -6.0, 7.0)


func _predicted_player_position() -> Vector3:
	var target: Vector3 = get_target_position()
	if _player_visible and is_instance_valid(player):
		target += Vector3(player.velocity.x, 0.0, player.velocity.z) * prediction_time
	return target


func _tick_lifting(delta: float) -> void:
	_hold_height(delta)
	_stop_horizontal_motion(delta)
	if global_position.y >= _hover_y - 0.25 or _phase_time > 1.6:
		_set_flight_phase(FlightPhase.HOVERING)


func _tick_hovering(delta: float) -> void:
	_hold_height(delta)
	var predicted: Vector3 = _predicted_player_position()
	var offset: Vector3 = predicted - global_position
	offset.y = 0.0
	var distance: float = offset.length()
	if distance > 0.05:
		var direction: Vector3 = offset / distance
		var speed: float = hover_speed * clampf(distance / 3.0, 0.35, 1.0)
		_move_horizontally(direction, speed, delta)
		_face_direction(direction, delta)
	if _phase_time >= hover_time or (distance <= dive_trigger_distance and _phase_time > 0.5):
		_set_flight_phase(FlightPhase.TELEGRAPH)
		SoundManager.play_sfx_at(&"alert", global_position)


func _tick_telegraph(delta: float) -> void:
	_hold_height(delta)
	_stop_horizontal_motion(delta * 2.0)
	_extra_shake = 0.9
	visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.45, minf(delta * 10.0, 1.0))
	if _phase_time < pause_duration:
		return
	# Lock the target: from here on the dive cannot be aimed any more.
	var target: Vector3 = _predicted_player_position()
	var offset: Vector3 = target - global_position
	offset.y = 0.0
	var fall_height: float = maxf(global_position.y - target.y, 1.0)
	var fall_time: float = fall_height / (dive_speed * 0.75)
	_dive_horizontal_velocity = offset / maxf(fall_time, 0.1)
	if _dive_horizontal_velocity.length() > dive_horizontal_speed:
		_dive_horizontal_velocity = _dive_horizontal_velocity.normalized() * dive_horizontal_speed
	velocity.y = -dive_speed * 0.5
	_set_flight_phase(FlightPhase.DIVING)
	SoundManager.play_sfx_at(&"whoosh", global_position)


func _tick_diving(delta: float) -> void:
	if is_on_floor() and _phase_time > 0.08:
		_land()
		return
	velocity.x = _dive_horizontal_velocity.x
	velocity.z = _dive_horizontal_velocity.z
	velocity.y = move_toward(velocity.y, -dive_speed, 60.0 * delta)


func _land() -> void:
	velocity = Vector3.ZERO
	SoundManager.play_sfx_at(&"slam", global_position)
	spawn_puff(get_parent(), global_position + Vector3.UP * 0.2, Color(0.85, 0.82, 0.75), 16, 4.0)
	_kill_landing_tween()
	visual_root.rotation.x = 0.0
	_landing_tween = create_tween()
	_landing_tween.tween_property(visual_root, "scale", _base_visual_scale * Vector3(1.2, 0.7, 1.2), 0.08)
	_landing_tween.tween_property(visual_root, "scale", _base_visual_scale, 0.3).set_trans(Tween.TRANS_BOUNCE)
	_set_flight_phase(FlightPhase.READY)
	start_cooldown()


func _kill_landing_tween() -> void:
	if _landing_tween != null and _landing_tween.is_valid():
		_landing_tween.kill()
