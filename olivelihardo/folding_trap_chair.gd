extends FurnitureEnemy
class_name FoldingTrapChair
## Ambusher: lies folded flat (almost invisible) until the player gets close, then
## unfolds, creeps up, shows a short wind-up (rears up and rattles) and pounces in a
## straight dash that cannot be aimed mid-dash. A missed pounce leaves it folded and
## helpless for a moment.

enum Phase { STALK, WINDUP, DASH, RECOVER }

@export var stalk_speed: float = 1.8
@export var pounce_range: float = 3.2
@export var windup_time: float = 0.4
@export var dash_speed: float = 15.0
@export var dash_duration: float = 0.3
@export var recovery_time: float = 1.0
## Seconds the pounce leads a moving player (0 = aim at the current position).
@export var dash_lead_time: float = 0.18

var _phase: Phase = Phase.STALK
var _phase_time: float = 0.0
var _dash_direction: Vector3 = Vector3.ZERO
var _fold: float = 1.0
var _pose_root: Node3D
var _backrest_pivot: Node3D
var _front_legs: Node3D
var _rear_legs: Node3D


func _ready() -> void:
	super._ready()
	_pose_root = visual_root.get_node_or_null("PoseRoot") as Node3D
	_backrest_pivot = visual_root.find_child("BackrestPivot", true, false) as Node3D
	_front_legs = visual_root.find_child("FrontLegs", true, false) as Node3D
	_rear_legs = visual_root.find_child("RearLegs", true, false) as Node3D
	_fold = 1.0
	_apply_fold()


func _process(delta: float) -> void:
	super._process(delta)
	var fold_target: float = 0.0
	match current_state:
		State.SLEEPING, State.COOLDOWN:
			fold_target = 1.0
		State.SUSPICIOUS:
			fold_target = 1.0 if _resting_state == State.SLEEPING else 0.0
		State.ATTACKING:
			fold_target = 1.0 if _phase == Phase.RECOVER else 0.0
	_fold = move_toward(_fold, fold_target, delta * (3.5 if fold_target < _fold else 4.0))
	_apply_fold()
	# Rear up during the wind-up.
	var rear_up: float = 0.0
	if current_state == State.ATTACKING and _phase == Phase.WINDUP:
		rear_up = 0.3
	visual_root.rotation.x = lerpf(visual_root.rotation.x, rear_up, minf(delta * 14.0, 1.0))


func reset_to_sleeping() -> void:
	_set_phase(Phase.STALK)
	_dash_direction = Vector3.ZERO
	_fold = 1.0
	_apply_fold()
	super.reset_to_sleeping()


func execute_attack(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.STALK:
			_tick_stalk(delta)
		Phase.WINDUP:
			_tick_windup(delta)
		Phase.DASH:
			_tick_dash(delta)
		Phase.RECOVER:
			_stop_horizontal_motion(delta * 1.5)
			if _phase_time >= recovery_time:
				_set_phase(Phase.STALK)
				start_cooldown()


func is_dangerous() -> bool:
	return current_state == State.ATTACKING and _phase == Phase.DASH


func is_attack_committed() -> bool:
	return _phase != Phase.STALK


func on_attack_started() -> void:
	_set_phase(Phase.STALK)


func on_cooldown_finished() -> void:
	_set_phase(Phase.STALK)


func _set_phase(new_phase: Phase) -> void:
	_phase = new_phase
	_phase_time = 0.0


func _apply_fold() -> void:
	if _pose_root == null:
		return
	var angle: float = 1.45 * _fold
	_pose_root.position.y = -0.5 * _fold
	if _backrest_pivot != null:
		_backrest_pivot.rotation.x = -angle
	if _front_legs != null:
		_front_legs.rotation.x = -angle
	if _rear_legs != null:
		_rear_legs.rotation.x = angle


func _tick_stalk(delta: float) -> void:
	_move_toward_player(delta, stalk_speed)
	if not _player_visible or not is_instance_valid(player) or _fold > 0.2:
		return
	if _horizontal_distance(player.global_position) <= pounce_range and _has_ground_ahead(_player_direction()):
		_set_phase(Phase.WINDUP)
		SoundManager.play_sfx_at(&"alert", global_position)


func _tick_windup(delta: float) -> void:
	_stop_horizontal_motion(delta * 2.0)
	_face_toward(get_target_position(), delta * 1.8)
	_extra_shake = 0.8
	if _phase_time < windup_time:
		return
	var predicted: Vector3 = get_target_position()
	if is_instance_valid(player) and _player_visible:
		predicted += Vector3(player.velocity.x, 0.0, player.velocity.z) * dash_lead_time
	_dash_direction = predicted - global_position
	_dash_direction.y = 0.0
	if _dash_direction.length_squared() < 0.01:
		_dash_direction = -global_transform.basis.z
	_dash_direction = _dash_direction.normalized()
	rotation.y = atan2(-_dash_direction.x, -_dash_direction.z)
	_set_phase(Phase.DASH)
	SoundManager.play_sfx_at(&"whoosh", global_position)


func _tick_dash(delta: float) -> void:
	# Direction is locked at the end of the wind-up: no steering while dashing.
	velocity.x = _dash_direction.x * dash_speed
	velocity.z = _dash_direction.z * dash_speed
	var blocked: bool = false
	for index: int in range(get_slide_collision_count()):
		if absf(get_slide_collision(index).get_normal().y) < 0.5 and _phase_time > 0.06:
			blocked = true
	if _phase_time >= dash_duration or blocked or not _has_ground_ahead(_dash_direction):
		velocity.x = 0.0
		velocity.z = 0.0
		_set_phase(Phase.RECOVER)
		SoundManager.play_sfx_at(&"pop", global_position)
