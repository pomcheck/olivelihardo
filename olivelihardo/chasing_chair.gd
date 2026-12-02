extends FurnitureEnemy
class_name ChasingChair
## Office chair: fast navmesh chaser. With a clear line of sight it revs up (visible
## telegraph) and charges in a straight line it cannot steer; the charge ends in a skid.
## It runs out of stamina after a while, slumps over and rolls home.

enum Phase { CHASE, REV, CHARGE, SKID, EXHAUSTED }

@export var charge_speed: float = 11.5
@export var charge_range_min: float = 2.8
@export var charge_range_max: float = 9.0
@export var rev_time: float = 0.4
@export var charge_duration: float = 0.85
@export var skid_time: float = 0.7
@export var charge_cooldown: float = 3.0
## Seconds of chasing until the chair is out of breath.
@export var stamina: float = 9.0
@export var exhaust_time: float = 2.5

var _phase: Phase = Phase.CHASE
var _phase_time: float = 0.0
var _stamina_left: float = 0.0
var _charge_timer: float = 0.0
var _charge_direction: Vector3 = Vector3.ZERO
var _tired: bool = false
var _slump_tween: Tween


func _ready() -> void:
	super._ready()
	_stamina_left = stamina


func reset_to_sleeping() -> void:
	_reset_attack_state()
	_tired = false
	_stamina_left = stamina
	super.reset_to_sleeping()


func execute_attack(delta: float) -> void:
	_phase_time += delta
	_charge_timer = maxf(_charge_timer - delta, 0.0)
	match _phase:
		Phase.CHASE:
			_tick_chase(delta)
		Phase.REV:
			_tick_rev(delta)
		Phase.CHARGE:
			_tick_charge(delta)
		Phase.SKID:
			_tick_skid(delta)
		Phase.EXHAUSTED:
			_stop_horizontal_motion(delta)
			if _phase_time >= exhaust_time:
				_tired = true
				_unslump()
				start_cooldown()


func is_dangerous() -> bool:
	return current_state == State.ATTACKING and _phase != Phase.EXHAUSTED


func is_attack_committed() -> bool:
	return _phase == Phase.REV or _phase == Phase.CHARGE or _phase == Phase.SKID or _phase == Phase.EXHAUSTED


func on_attack_started() -> void:
	_reset_attack_state()
	_charge_timer = minf(_charge_timer, 1.0)


func can_re_engage() -> bool:
	return not _tired


func on_disguise_restored() -> void:
	_tired = false
	_stamina_left = stamina


func on_cooldown_finished() -> void:
	_reset_attack_state()


func _reset_attack_state() -> void:
	_set_phase(Phase.CHASE)
	_charge_timer = 1.0
	if _slump_tween != null and _slump_tween.is_valid():
		_slump_tween.kill()
	visual_root.rotation.x = 0.0


func _set_phase(new_phase: Phase) -> void:
	_phase = new_phase
	_phase_time = 0.0


func _tick_chase(delta: float) -> void:
	_stamina_left -= delta
	if _stamina_left <= 0.0:
		_begin_exhaustion()
		return
	_move_toward_player(delta, move_speed)
	if _charge_timer > 0.0 or not _player_visible or not is_instance_valid(player):
		return
	var distance: float = _horizontal_distance(player.global_position)
	if distance < charge_range_min or distance > charge_range_max:
		return
	var forward: Vector3 = -global_transform.basis.z
	var to_player: Vector3 = _player_direction()
	if forward.angle_to(to_player) > deg_to_rad(40.0):
		return
	if not _has_ground_ahead(to_player):
		return
	_set_phase(Phase.REV)
	SoundManager.play_sfx_at(&"alert", global_position)


func _tick_rev(delta: float) -> void:
	_stop_horizontal_motion(delta)
	_face_toward(get_target_position(), delta * 1.6)
	_extra_shake = 0.7
	visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.18, minf(delta * 12.0, 1.0))
	if _phase_time < rev_time:
		return
	var predicted: Vector3 = get_target_position()
	if is_instance_valid(player):
		predicted += Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.25
	_charge_direction = predicted - global_position
	_charge_direction.y = 0.0
	if _charge_direction.length_squared() < 0.01:
		_charge_direction = -global_transform.basis.z
	_charge_direction = _charge_direction.normalized()
	visual_root.rotation.x = -0.12
	_set_phase(Phase.CHARGE)
	SoundManager.play_sfx_at(&"whoosh", global_position)


func _tick_charge(delta: float) -> void:
	# The direction is locked: the charge cannot be aimed any more.
	var target_yaw: float = atan2(-_charge_direction.x, -_charge_direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(14.0 * delta, 1.0))
	velocity.x = move_toward(velocity.x, _charge_direction.x * charge_speed, charge_speed * 14.0 * delta)
	velocity.z = move_toward(velocity.z, _charge_direction.z * charge_speed, charge_speed * 14.0 * delta)
	var hit_wall: bool = false
	for index: int in range(get_slide_collision_count()):
		var collision: KinematicCollision3D = get_slide_collision(index)
		if absf(collision.get_normal().y) < 0.5 and _phase_time > 0.1:
			hit_wall = true
	if hit_wall:
		SoundManager.play_sfx_at(&"slam", global_position)
	if _phase_time >= charge_duration or hit_wall or not _has_ground_ahead(_charge_direction):
		visual_root.rotation.x = 0.0
		_charge_timer = charge_cooldown
		_set_phase(Phase.SKID)


func _tick_skid(delta: float) -> void:
	_stop_horizontal_motion(delta * 0.35)
	if _phase_time >= skid_time:
		_set_phase(Phase.CHASE)


func _begin_exhaustion() -> void:
	_set_phase(Phase.EXHAUSTED)
	SoundManager.play_sfx_at(&"pop", global_position)
	spawn_puff(get_parent(), global_position + Vector3.UP * 0.3, Color(0.85, 0.85, 0.8), 8, 1.6)
	if _slump_tween != null and _slump_tween.is_valid():
		_slump_tween.kill()
	_slump_tween = create_tween()
	_slump_tween.tween_property(visual_root, "rotation:x", 0.55, 0.3).set_trans(Tween.TRANS_BOUNCE)


func _unslump() -> void:
	if _slump_tween != null and _slump_tween.is_valid():
		_slump_tween.kill()
	visual_root.rotation.x = 0.0
