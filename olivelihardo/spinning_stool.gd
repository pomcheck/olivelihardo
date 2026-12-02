extends FurnitureEnemy
class_name SpinningStool
## Swivel stool that spins like a top and rushes after the player in an erratic
## zigzag along the navmesh with speed pulses. After attack_duration seconds it gets
## dizzy (wobbles helplessly) and then either goes again or rolls home.

@export var spin_speed: float = 18.0
@export var zigzag_strength: float = 0.85
@export var zigzag_frequency: float = 3.5
@export var attack_duration: float = 3.2
@export_range(0.0, 1.0) var speed_pulse: float = 0.4

var _attack_time: float = 0.0
var _spin_rate: float = 0.0
var _zigzag_phase: float = 0.0
var _dizzy_wobble: float = 0.0


func _process(delta: float) -> void:
	super._process(delta)
	var target_rate: float = spin_speed if current_state == State.ATTACKING else 0.0
	if current_state == State.COOLDOWN:
		target_rate = spin_speed * 0.18
	_spin_rate = move_toward(_spin_rate, target_rate, delta * (spin_speed * 1.2 if target_rate > _spin_rate else spin_speed * 0.5))
	visual_root.rotation.y += _spin_rate * delta
	var dizzy_target: float = 1.0 if current_state == State.COOLDOWN else 0.0
	_dizzy_wobble = move_toward(_dizzy_wobble, dizzy_target, delta * 2.0)
	visual_root.rotation.x = sin(_fx_time * 9.0) * 0.14 * _dizzy_wobble


func reset_to_sleeping() -> void:
	_attack_time = 0.0
	_spin_rate = 0.0
	_dizzy_wobble = 0.0
	super.reset_to_sleeping()


func execute_attack(delta: float) -> void:
	_attack_time += delta
	if _attack_time >= attack_duration:
		start_cooldown()
		return

	var path_direction: Vector3 = _desired_direction(get_target_position(), delta)
	if path_direction == Vector3.ZERO:
		_stop_horizontal_motion(delta)
		return
	_wants_to_move = true
	_intended_speed = move_speed
	var sideways: Vector3 = Vector3(-path_direction.z, 0.0, path_direction.x)
	var zig: float = sin(_attack_time * zigzag_frequency * TAU * 0.5)
	var zigzag_direction: Vector3 = (path_direction + sideways * zig * zigzag_strength).normalized()
	# Never zigzag into a wall or off a ledge: fall back to the plain path then.
	if _has_wall_ahead(zigzag_direction) or not _has_ground_ahead(zigzag_direction):
		zigzag_direction = path_direction
	var pulse: float = 1.0 + speed_pulse * sin(_attack_time * zigzag_frequency * 1.7)
	_move_horizontally(zigzag_direction, move_speed * pulse, delta)


func on_attack_started() -> void:
	_attack_time = 0.0


func on_cooldown_finished() -> void:
	_attack_time = 0.0
