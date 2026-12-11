extends "res://furniture_enemy.gd"
class_name FlyingArmchair
## Sessel aus dem Himmel (AUSWEICHEN). Im Ruhezustand ist er UNSICHTBAR und ohne
## Kollision – nur eine Trigger-Stelle. Betritt der Spieler die Zone, wächst unter seiner
## damaligen Position ein dunkler Bodenschatten (Tell). Danach fällt der Sessel aus
## ~12 m Höhe genau dorthin und schlägt ein (Schaden nur beim Aufprall, Radius = Schatten).
## Anschliessend liegt er betäubt da (man kann vorbei), dann verschwindet er wieder.
## Pro Reset nur EIN Einsatz.

## Schattenradius = Schadensradius beim Aufprall (m).
@export var impact_radius: float = 1.3
## Fallhöhe über dem Boden (m).
@export var drop_height: float = 12.0
## Dauer des Falls (s) – kurz, der Schatten hat schon gewarnt.
@export var fall_time: float = 0.35
## Wie lange er nach dem Einschlag liegen bleibt (s).
@export var stun_time: float = 2.5
## Maximaler Höhenunterschied Spieler/Aufschlag, der noch trifft (m).
@export var impact_height: float = 2.0
## true: fällt auf seine EIGENE feste Stelle (Schatten dort) statt unter den Spieler –
## für Fallen-Gassen, deren Trigger vor der Stelle liegt.
@export var drop_on_self: bool = false

var _target: Vector3 = Vector3.ZERO
var _shadow: MeshInstance3D
var _used: bool = false
var _landed: bool = false


func _init() -> void:
	tell_duration = 0.9 # Schatten wächst
	cooldown_time = 2.5
	give_up_time = 3.0
	trigger_size = Vector3(4.0, 3.0, 4.0)
	trigger_offset = Vector3(0.0, 1.5, 0.0)


func _default_visual() -> Array:
	return [&"prop_armchair", [Color(0.48, 0.16, 0.12)]]


func _setup() -> void:
	cooldown_time = stun_time
	visible = false
	for shape: CollisionShape3D in _all_shapes():
		shape.disabled = true


func _can_trigger() -> bool:
	return not _used


func _on_wake() -> void:
	_used = true
	_landed = false
	var player: Node3D = get_player()
	var spot: Vector3 = player.global_position if player != null and not drop_on_self else home_global_transform().origin
	var floor_hit: Dictionary = floor_below(spot, 0.5, 30.0)
	_target = floor_hit["position"] as Vector3 if not floor_hit.is_empty() else spot
	_shadow = make_ground_disc(Color(0.02, 0.02, 0.04, 0.2))
	spawn_effect(_shadow, _target + Vector3.UP * 0.03)
	_shadow.scale = Vector3(0.15, 1.0, 0.15) * impact_radius
	play_sfx(&"whoosh")


func _tell_process(_delta: float, t: float) -> void:
	var progress: float = clampf(t / tell_duration, 0.0, 1.0)
	var radius: float = lerpf(0.15, 1.0, progress) * impact_radius
	_shadow.scale = Vector3(radius, 1.0, radius)
	var material: StandardMaterial3D = (_shadow.mesh as CylinderMesh).material as StandardMaterial3D
	material.albedo_color.a = lerpf(0.2, 0.65, progress)


func _on_attack_start() -> void:
	super._on_attack_start()
	global_position = _target + Vector3.UP * drop_height
	visible = true
	play_sfx(&"whoosh")


func _attack_process(_delta: float, t: float) -> void:
	# Beschleunigter Fall (t²), skriptgesteuert -> exakt reproduzierbar.
	var progress: float = clampf(t / fall_time, 0.0, 1.0)
	global_position = _target + Vector3.UP * drop_height * (1.0 - progress * progress)
	if progress >= 1.0 and not _landed:
		_landed = true
		_impact()


func _impact() -> void:
	global_position = _target
	set_collision_enabled(true)
	touch_area.get_child(0).set_deferred("disabled", true) # Schaden nur im Aufprall-Frame
	play_sfx(&"slam")
	spawn_effect(make_puff(Color(0.8, 0.75, 0.68, 0.85), 10, impact_radius), _target)
	if is_instance_valid(_shadow):
		_shadow.queue_free()
	if player_within(_target, impact_radius, impact_height):
		_try_hit_player()
	finish_attack()


func _cooldown_process(_delta: float, t: float) -> bool:
	wobble_visual(t, 0.05 * maxf(1.0 - t, 0.0), 14.0)
	if t >= cooldown_time:
		# Verschwinden: wieder unsichtbare Trigger-Stelle (bleibt verbraucht).
		visible = false
		set_collision_enabled(false)
		transform = _home_transform
		visual_root.transform = _home_visual_transform
		return true
	return false


func give_up() -> void:
	if not _landed:
		_landed = true
		_impact()
	else:
		finish_attack()


func _reset_custom() -> void:
	_used = false
	_landed = false
	_shadow = null
