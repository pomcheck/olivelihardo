extends "res://furniture_enemy.gd"
## Einkaufswagen (AUSWEICHEN zur Seite). Steht am Ende eines geraden Gangstücks, Front zum
## Spieler. Trigger im Gang -> Klappern (Tell), dann rast er den Gang ENTLANG auf den Spieler
## zu (auf seiner Gangseite). Wer auf die andere Hälfte des Gangs geht, lässt ihn vorbeirollen.
## Danach rollt er langsam und harmlos zurück an seinen Platz.

@export var roll_speed: float = 7.5
## Maximale Rollstrecke (m); er hält früher an, wenn etwas im Weg steht.
@export var roll_distance: float = 10.0
@export var return_speed: float = 2.2
## Halbe Breite der Schadensfläche quer zur Fahrtrichtung (m).
@export var hit_half_width: float = 0.8

var _travelled: float = 0.0
var _stopped: bool = false


func _init() -> void:
	tell_duration = 0.6
	trigger_size = Vector3(4.3, 2.5, 6.0)
	trigger_offset = Vector3(0.0, 1.25, -7.0)


func _default_visual() -> Array:
	return [&"prop_cart", []]


func _setup() -> void:
	give_up_time = roll_distance / roll_speed + 0.9
	cooldown_time = 30.0 # endet, sobald er zuhause ist


func _on_wake() -> void:
	play_sfx(&"rattle")
	_travelled = 0.0
	_stopped = false


func _tell_process(_delta: float, time: float) -> void:
	visual_root.transform = _home_visual_transform
	visual_root.position.x = sin(time * 48.0) * 0.03
	visual_root.rotation.y = sin(time * 31.0) * 0.04


func _on_attack_start() -> void:
	super._on_attack_start()
	set_collision_enabled(false)
	play_sfx(&"rattle")


func _attack_process(delta: float, t: float) -> void:
	var home: Transform3D = home_global_transform()
	var forward: Vector3 = -home.basis.z.normalized()
	if not _stopped:
		var step: float = minf(roll_speed * delta, roll_distance - _travelled)
		if step <= 0.0 or _blocked(forward, step + 0.5):
			_stopped = true
			play_sfx(&"thump")
		else:
			_travelled += step
			global_position = home.origin + forward * _travelled
			visual_root.transform = _home_visual_transform
			visual_root.position.y = absf(sin(t * 40.0)) * 0.02
			if _player_in_path():
				_try_hit_player()
	if t >= give_up_time:
		finish_attack()


func _cooldown_process(delta: float, _t: float) -> bool:
	var home: Transform3D = home_global_transform()
	var forward: Vector3 = -home.basis.z.normalized()
	_travelled = maxf(_travelled - return_speed * delta, 0.0)
	global_position = home.origin + forward * _travelled
	if _travelled <= 0.0:
		transform = _home_transform
		set_collision_enabled(true)
		return true
	return false


func _blocked(forward: Vector3, distance: float) -> bool:
	var from: Vector3 = global_position + Vector3.UP * 0.5
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + forward * distance, WORLD_MASK, _ray_excludes())
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _player_in_path() -> bool:
	var player: Node3D = get_player()
	if player == null:
		return false
	var local: Vector3 = global_transform.affine_inverse() * player.global_position
	return absf(local.x) <= hit_half_width and local.z <= 0.6 and local.z >= -0.9 and absf(local.y) < 1.6


func _reset_custom() -> void:
	_travelled = 0.0
	_stopped = false
