extends FurnitureEnemy
class_name ExpandingSofa
## Slow sofa that follows the player along the navmesh and, once close, inflates to
## a huge blob that fills (and blocks) the corridor. Only the visuals and the touch
## box grow - the physics body keeps its size so the sofa never clips into walls.

enum Phase { STALK, INFLATING, INFLATED, DEFLATING }

## Width multiplier of the inflated sofa (depth grows by ~60 % of that).
@export var expansion_scale: float = 3.0
@export var inflate_range: float = 4.5
@export var inflate_duration: float = 1.0
@export var hold_duration: float = 2.2
@export var deflate_duration: float = 0.6
## How often the sofa may be "full" of itself without the player coming close.
@export var max_stalk_time: float = 9.0

var _phase: Phase = Phase.STALK
var _phase_time: float = 0.0
var _inflation: float = 0.0
var _fit_scale: float = 1.0
var _touch_shape: BoxShape3D
var _base_touch_size: Vector3 = Vector3.ONE
var _stalk_time: float = 0.0


func _ready() -> void:
	super._ready()
	var shape_node: CollisionShape3D = touch_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node != null and shape_node.shape is BoxShape3D:
		_touch_shape = (shape_node.shape as BoxShape3D).duplicate() as BoxShape3D
		shape_node.shape = _touch_shape
		_base_touch_size = _touch_shape.size


func reset_to_sleeping() -> void:
	_set_phase(Phase.STALK)
	_stalk_time = 0.0
	_inflation = 0.0
	_apply_inflation()
	super.reset_to_sleeping()


func execute_attack(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.STALK:
			_tick_stalk(delta)
		Phase.INFLATING:
			_stop_horizontal_motion(delta)
			_extra_shake = 0.35 * (1.0 - _inflation)
			_inflation = ease(clampf(_phase_time / inflate_duration, 0.0, 1.0), 0.45)
			if _phase_time >= inflate_duration:
				_inflation = 1.0
				_set_phase(Phase.INFLATED)
				SoundManager.play_sfx_at(&"slam", global_position)
		Phase.INFLATED:
			_stop_horizontal_motion(delta)
			if _phase_time >= hold_duration:
				_set_phase(Phase.DEFLATING)
				SoundManager.play_sfx_at(&"puff", global_position)
		Phase.DEFLATING:
			_stop_horizontal_motion(delta)
			_inflation = 1.0 - clampf(_phase_time / deflate_duration, 0.0, 1.0)
			if _phase_time >= deflate_duration:
				_inflation = 0.0
				_set_phase(Phase.STALK)
				_stalk_time = 0.0
				start_cooldown()
	_apply_inflation()


func is_dangerous() -> bool:
	return current_state == State.ATTACKING and _phase != Phase.DEFLATING


func is_attack_committed() -> bool:
	return _phase != Phase.STALK


func on_attack_started() -> void:
	_set_phase(Phase.STALK)
	_stalk_time = 0.0


func on_cooldown_finished() -> void:
	_set_phase(Phase.STALK)
	_inflation = 0.0
	_apply_inflation()


func _set_phase(new_phase: Phase) -> void:
	_phase = new_phase
	_phase_time = 0.0


func _tick_stalk(delta: float) -> void:
	_stalk_time += delta
	_move_toward_player(delta, move_speed)
	if not is_instance_valid(player):
		return
	var close_enough: bool = _player_visible and _horizontal_distance(player.global_position) <= inflate_range
	if close_enough or _stalk_time > max_stalk_time and _player_visible:
		_begin_inflating()


func _begin_inflating() -> void:
	_fit_scale = _compute_fit_scale()
	_set_phase(Phase.INFLATING)
	SoundManager.play_sfx_at(&"puff", global_position)
	spawn_puff(get_parent(), global_position + Vector3.UP * 0.4, Color(0.8, 0.9, 0.85), 10, 2.5)


## Largest width multiplier that still fits between the surrounding walls.
func _compute_fit_scale() -> float:
	var fit: float = expansion_scale
	var basis_x: Vector3 = global_transform.basis.x.normalized()
	var origin: Vector3 = global_position + Vector3.UP * 0.6
	var reach: float = 0.95 * expansion_scale + 0.2
	for direction: Vector3 in [basis_x, -basis_x]:
		var hit: Dictionary = _raycast_world(origin, origin + direction * reach)
		if not hit.is_empty():
			var hit_point: Vector3 = hit["position"]
			fit = minf(fit, (hit_point.distance_to(origin) - 0.1) / 0.95)
	return clampf(fit, 1.0, expansion_scale)


func _apply_inflation() -> void:
	var width_scale: float = lerpf(1.0, _fit_scale, _inflation)
	var depth_scale: float = 1.0 + (width_scale - 1.0) * 0.6
	var height_scale: float = 1.0 + 0.25 * _inflation
	visual_root.scale = _base_visual_scale * Vector3(width_scale, height_scale, depth_scale)
	if _touch_shape != null:
		_touch_shape.size = Vector3(
			_base_touch_size.x * width_scale,
			_base_touch_size.y * height_scale,
			_base_touch_size.z * depth_scale
		)
