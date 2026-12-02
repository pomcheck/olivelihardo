extends FurnitureEnemy
class_name CushionMortarSofa
## Artillery sofa. It never touches the player: it keeps 8-12 m away (backing off when
## approached, creeping closer when too far or without line of sight) and lobs cushions
## on a ballistic arc with predicted lead. Every shot is telegraphed by tilting back;
## the cushion's flight time leaves the player room to dodge. After a magazine it
## reloads.

enum Phase { POSITION, AIM, RELOAD }

const PROJECTILE_SCENE: PackedScene = preload("res://cushion_projectile.tscn")

@export var keep_distance_min: float = 8.0
@export var keep_distance_max: float = 12.0
@export var fire_interval: float = 2.2
@export var telegraph_time: float = 0.8
@export var projectile_speed: float = 11.0
## Seconds ahead the sofa leads a moving player (multiplied with the flight time).
@export_range(0.0, 1.5) var lead_factor: float = 1.0
@export var magazine_size: int = 3
@export var reload_time: float = 3.0
@export var retreat_speed_factor: float = 1.2

var _phase: Phase = Phase.POSITION
var _phase_time: float = 0.0
var _fire_timer: float = 1.0
var _shots_left: int = 0
var _projectiles: Array[Node] = []
var _tilt_tween: Tween
var _muzzle: Marker3D


func _ready() -> void:
	super._ready()
	_muzzle = visual_root.find_child("Muzzle", true, false) as Marker3D
	_shots_left = magazine_size


func reset_to_sleeping() -> void:
	_clear_projectiles()
	_kill_tilt_tween()
	_set_phase(Phase.POSITION)
	_fire_timer = 1.0
	_shots_left = magazine_size
	super.reset_to_sleeping()


func is_dangerous() -> bool:
	# The sofa itself is harmless; its cushions do the damage.
	return false


func is_attack_committed() -> bool:
	return _phase == Phase.AIM


func on_attack_started() -> void:
	_set_phase(Phase.POSITION)
	_fire_timer = maxf(_fire_timer, 0.8)


func on_cooldown_finished() -> void:
	_set_phase(Phase.POSITION)


func execute_attack(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.POSITION:
			_tick_position(delta)
		Phase.AIM:
			_tick_aim(delta)
		Phase.RELOAD:
			_tick_reload(delta)


func _set_phase(new_phase: Phase) -> void:
	_phase = new_phase
	_phase_time = 0.0


func _tick_position(delta: float) -> void:
	if not is_instance_valid(player):
		_stop_horizontal_motion(delta)
		return
	var target: Vector3 = get_target_position()
	var distance: float = _horizontal_distance(target)
	if not _player_visible or distance > keep_distance_max + 1.0:
		_move_safely_toward(target, move_speed, delta)
		return
	if distance < keep_distance_min and _stuck_count < 2:
		var away: Vector3 = global_position - target
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = global_transform.basis.z
		var retreat_point: Vector3 = global_position + away.normalized() * 4.0
		_move_safely_toward(retreat_point, move_speed * retreat_speed_factor, delta)
		_face_toward(target, delta)
	else:
		_stop_horizontal_motion(delta)
		_face_toward(target, delta)
	# In range with a clear shot: count down to the next volley.
	_fire_timer -= delta
	if _fire_timer <= 0.0 and distance >= 3.0:
		_begin_aim()


func _begin_aim() -> void:
	_set_phase(Phase.AIM)
	SoundManager.play_sfx_at(&"alert", global_position)
	_kill_tilt_tween()
	_tilt_tween = create_tween()
	_tilt_tween.tween_property(visual_root, "rotation:x", 0.38, telegraph_time * 0.9) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _tick_aim(delta: float) -> void:
	_stop_horizontal_motion(delta)
	_face_toward(get_target_position(), delta * 1.5)
	_extra_shake = 0.25
	if _phase_time >= telegraph_time:
		_fire()


func _fire() -> void:
	var target: Vector3 = get_target_position()
	var origin: Vector3 = _muzzle.global_position if _muzzle != null else global_position + Vector3.UP * 1.6
	var gravity_vector: Vector3 = get_gravity()
	if gravity_vector.length_squared() < 0.01:
		gravity_vector = Vector3(0.0, -9.8, 0.0)
	var flat_distance: float = Vector2(target.x - origin.x, target.z - origin.z).length()
	var flight_time: float = clampf(flat_distance / projectile_speed, 0.55, 1.8)
	var aim_point: Vector3 = target + Vector3.UP * 0.9
	if is_instance_valid(player) and _player_visible:
		var lead: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z) * flight_time * lead_factor
		if lead.length() > 5.0:
			lead = lead.normalized() * 5.0
		aim_point += lead
	var launch_velocity: Vector3 = (aim_point - origin) / flight_time - 0.5 * gravity_vector * flight_time

	var parent_node: Node = get_parent()
	if parent_node != null:
		var projectile: Area3D = PROJECTILE_SCENE.instantiate() as Area3D
		parent_node.add_child(projectile)
		projectile.call("launch", origin, launch_velocity, gravity_vector, self)
		_prune_projectiles()
		_projectiles.append(projectile)
	SoundManager.play_sfx_at(&"puff", origin)
	spawn_puff(get_parent(), origin, Color(1.0, 0.93, 0.85), 8, 2.5)

	# Recoil.
	_kill_tilt_tween()
	_tilt_tween = create_tween()
	_tilt_tween.tween_property(visual_root, "rotation:x", -0.12, 0.06)
	_tilt_tween.tween_property(visual_root, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_shots_left -= 1
	_fire_timer = fire_interval * randf_range(0.85, 1.2)
	if _shots_left <= 0:
		_shots_left = magazine_size
		_set_phase(Phase.RELOAD)
	else:
		_set_phase(Phase.POSITION)


func _tick_reload(delta: float) -> void:
	_stop_horizontal_motion(delta)
	_face_toward(get_target_position(), delta)
	if _phase_time >= reload_time:
		_set_phase(Phase.POSITION)


func _prune_projectiles() -> void:
	for index: int in range(_projectiles.size() - 1, -1, -1):
		if not is_instance_valid(_projectiles[index]):
			_projectiles.remove_at(index)


func _clear_projectiles() -> void:
	for projectile: Node in _projectiles:
		if is_instance_valid(projectile):
			projectile.call("discard")
	_projectiles.clear()


func _kill_tilt_tween() -> void:
	if _tilt_tween != null and _tilt_tween.is_valid():
		_tilt_tween.kill()
