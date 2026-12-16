extends "res://furniture_enemy.gd"
## Hängelampe (STEHENBLEIBEN / UMGEHEN). Hängt zwischen identischen, harmlosen Lampen über dem
## Gang. Trigger kurz davor -> sie flackert, pendelt und unter ihr erscheint ein heller
## Lichtkreis (Tell). Dann reisst das Kabel: sie kracht genau in den Lichtkreis. Danach liegt
## sie kurz am Boden und wird wieder hochgezogen.

## Höhe des Lampenschirms im Ruhezustand (über dem Boden, m).
@export var hang_height: float = 2.6
## Schadensradius beim Aufprall (= Lichtkreis, m).
@export var impact_radius: float = 1.0
@export var fall_time: float = 0.32
@export var lie_time: float = 1.4
@export var rehang_time: float = 1.0

var _glow: MeshInstance3D
var _landed: bool = false


func _init() -> void:
	tell_duration = 0.85
	trigger_size = Vector3(3.4, 3.0, 3.0)
	trigger_offset = Vector3(0.0, 1.5, -3.0)


func _default_visual() -> Array:
	return [&"prop_pendant_lamp", [Color(0.93, 0.72, 0.22)]]


func _setup() -> void:
	give_up_time = fall_time + lie_time
	cooldown_time = rehang_time


func _on_wake() -> void:
	_landed = false
	play_sfx(&"click")
	_glow = make_ground_disc(Color(1.0, 0.92, 0.6, 0.0))
	spawn_effect(_glow, home_global_transform().origin + Vector3.UP * 0.03)
	_glow.scale = Vector3(impact_radius, 1.0, impact_radius)


func _tell_process(_delta: float, t: float) -> void:
	var progress: float = clampf(t / tell_duration, 0.0, 1.0)
	# Pendeln um den Aufhängepunkt + Flackern des Lichtkreises.
	var swing: float = sin(t * 11.0) * 0.12 * progress
	var pivot: Vector3 = Vector3(0.0, hang_height + 1.15, 0.0)
	visual_root.transform = Transform3D(Basis.IDENTITY, pivot) * Transform3D(Basis(Vector3.RIGHT, swing), Vector3.ZERO) \
		* Transform3D(Basis.IDENTITY, -pivot) * _home_visual_transform
	var flicker: float = 0.25 + 0.4 * progress if fmod(t, 0.16) < 0.1 else 0.1
	((_glow.mesh as CylinderMesh).material as StandardMaterial3D).albedo_color.a = flicker


func _on_attack_start() -> void:
	super._on_attack_start()
	play_sfx(&"crack")


func _attack_process(_delta: float, t: float) -> void:
	var progress: float = clampf(t / fall_time, 0.0, 1.0)
	visual_root.transform = _home_visual_transform
	visual_root.position.y -= (hang_height - 0.25) * progress * progress
	if progress >= 1.0 and not _landed:
		_landed = true
		play_sfx(&"slam")
		var spot: Vector3 = home_global_transform().origin
		spawn_effect(make_puff(Color(1.0, 0.95, 0.8, 0.85), 10, impact_radius), spot)
		if is_instance_valid(_glow):
			_glow.queue_free()
		if player_within(spot, impact_radius, 2.0):
			_try_hit_player()
	if _landed:
		visual_root.scale = Vector3(1.15, 0.6, 1.15)
	if t >= give_up_time:
		finish_attack()


func finish_attack() -> void:
	_enter(State.COOLDOWN)


func _cooldown_process(_delta: float, t: float) -> bool:
	var progress: float = clampf(t / rehang_time, 0.0, 1.0)
	visual_root.transform = _home_visual_transform
	visual_root.position.y -= (hang_height - 0.25) * (1.0 - ease(progress, 0.5))
	return progress >= 1.0


func _reset_custom() -> void:
	_landed = false
	_glow = null
	visual_root.transform = _home_visual_transform
