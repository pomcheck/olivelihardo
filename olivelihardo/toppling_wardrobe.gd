extends "res://furniture_enemy.gd"
## Kipp-Schrank (AUSWEICHEN zur Seite). Steht als ganz normales Element in einer Schrank- oder
## Regalwand. Trigger im Gang davor -> Knarzen + leichtes Vorkippen (Tell), dann fällt er nach
## vorne quer über den halben Gang. Schaden nur im letzten Teil des Falls und nur auf seiner
## Liegefläche – wer auf die andere Gangseite ausweicht oder wartet, kommt durch.
## Er bleibt kurz liegen und stellt sich dann langsam wieder auf.

## Grösse des stehenden Möbels: Breite (x), Höhe (y), Tiefe (z).
@export var piece_size: Vector3 = Vector3(1.0, 2.15, 0.6)
## Dauer des Umfallens (s).
@export var fall_time: float = 0.42
## So lange liegt er (s).
@export var lie_time: float = 1.3
## Dauer des Aufstellens (s, ungefährlich).
@export var rise_time: float = 1.1

var _landed: bool = false


func _init() -> void:
	tell_duration = 0.7
	trigger_size = Vector3(4.3, 2.5, 2.4)
	trigger_offset = Vector3(0.0, 1.25, -2.0)


func _default_visual() -> Array:
	return [&"prop_wardrobe_wall", [1.0, Color(0.95, 0.94, 0.91), 0]]


func _setup() -> void:
	give_up_time = fall_time + lie_time
	cooldown_time = rise_time
	_fit_box($CollisionShape3D as CollisionShape3D, piece_size)
	_fit_box(touch_area.get_child(0) as CollisionShape3D, piece_size + Vector3(0.1, 0.05, 0.1))


func _fit_box(shape: CollisionShape3D, size: Vector3) -> void:
	shape.shape = (shape.shape as BoxShape3D).duplicate() as BoxShape3D
	(shape.shape as BoxShape3D).size = size
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)


func _on_wake() -> void:
	play_sfx(&"creak")


func _tell_process(_delta: float, t: float) -> void:
	# Ruckweises Vorkippen, immer stärker.
	var progress: float = clampf(t / tell_duration, 0.0, 1.0)
	_set_tilt(absf(sin(t * 17.0)) * 0.045 * progress + 0.015 * progress)


func _on_attack_start() -> void:
	super._on_attack_start()
	_landed = false
	set_collision_enabled(false)
	play_sfx(&"crack")


func _attack_process(_delta: float, t: float) -> void:
	var progress: float = clampf(t / fall_time, 0.0, 1.0)
	_set_tilt(progress * progress)
	if progress > 0.55 and not _landed:
		if _player_under_piece():
			_try_hit_player()
	if progress >= 1.0 and not _landed:
		_landed = true
		play_sfx(&"slam")
		var hit_center: Vector3 = home_global_transform() * Vector3(0.0, 0.0, -piece_size.z * 0.5 - piece_size.y * 0.5)
		spawn_effect(make_puff(Color(0.82, 0.78, 0.7, 0.8), 10, piece_size.y * 0.6), hit_center)
	if t >= give_up_time:
		finish_attack()


func finish_attack() -> void:
	_enter(State.COOLDOWN) # liegt noch, richtet sich im Cooldown auf


func _cooldown_process(_delta: float, t: float) -> bool:
	var progress: float = clampf(t / rise_time, 0.0, 1.0)
	_set_tilt(1.0 - ease(progress, -2.0))
	if progress >= 1.0:
		_set_tilt(0.0)
		set_collision_enabled(true)
		return true
	return false


## amount 0 = steht, 1 = liegt flach (Oberkante zeigt in den Gang, -Z).
func _set_tilt(amount: float) -> void:
	var pivot: Vector3 = Vector3(0.0, 0.0, -piece_size.z * 0.5)
	var turn: Transform3D = Transform3D(Basis(Vector3.RIGHT, -amount * PI * 0.5), Vector3.ZERO)
	visual_root.transform = Transform3D(Basis.IDENTITY, pivot) * turn * Transform3D(Basis.IDENTITY, -pivot) * _home_visual_transform


## Steht der Spieler auf der Fläche, auf die der Schrank fällt?
func _player_under_piece() -> bool:
	var player: Node3D = get_player()
	if player == null:
		return false
	var local: Vector3 = home_global_transform().affine_inverse() * player.global_position
	return absf(local.x) <= piece_size.x * 0.5 + 0.3 \
		and local.z <= -piece_size.z * 0.5 + 0.1 and local.z >= -piece_size.z * 0.5 - piece_size.y - 0.25 \
		and local.y > -1.0 and local.y < 1.6


func _reset_custom() -> void:
	_landed = false
	_set_tilt(0.0)
