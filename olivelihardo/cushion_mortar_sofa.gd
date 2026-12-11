extends "res://furniture_enemy.gd"
class_name CushionMortarSofa
## Kissen-Mörser (VORBEIKOMMEN, Fernkampf): Sofa auf einem höheren Plateau, zielt nach unten.
## Betritt der Spieler die (grosse) Trigger-Zone, feuert es Kissensalven in einem festen
## Rhythmus. Jeder Schuss zielt auf die Stelle, an der der Spieler beim Abschuss STAND
## (keine Vorhersage). Tell pro Schuss: "Thump" beim Abschuss + Landemarke am Boden.
## Schaden nur beim Aufschlag in kleinem Radius. Das Sofa selbst bewegt sich nie.

const PROJECTILE_SCENE: PackedScene = preload("res://cushion_projectile.tscn")

## Anzahl Salven.
@export var volley_count: int = 3
## Schüsse pro Salve.
@export var shots_per_volley: int = 3
## Abstand zwischen zwei Schüssen einer Salve (s).
@export var shot_interval: float = 0.45
## Pause zwischen zwei Salven (s).
@export var volley_pause: float = 1.6
## Flugzeit jedes Kissens (s, >= 0.9 damit man ausweichen kann).
@export var flight_time: float = 1.1
## Schadensradius beim Aufschlag (m).
@export var impact_radius: float = 0.9
## Abschusspunkt relativ zum Sofa (lokal).
@export var muzzle_offset: Vector3 = Vector3(0.0, 1.2, -0.3)
## Weiter weg als das wird nicht geschossen (m).
@export var max_range: float = 28.0

var _shot_times: Array[float] = []
var _next_shot: int = 0
var _cushions: Array[Area3D] = []
var _markers: Dictionary = {} # Kissen -> Landemarke


func _init() -> void:
	tell_duration = 0.5 # Knarzen vor der ersten Salve
	cooldown_time = 3.0
	give_up_time = 12.0
	trigger_size = Vector3(14.0, 9.0, 14.0)
	trigger_offset = Vector3(0.0, -2.0, -9.0)


func _default_visual() -> Array:
	return [&"prop_sofa", [2.2, Color(0.85, 0.62, 0.18)]]


func _on_wake() -> void:
	play_sfx(&"creak")
	# Fester Schussplan: [Salve * (Schüsse * Intervall + Pause) + Schuss * Intervall].
	_shot_times.clear()
	_next_shot = 0
	for volley: int in range(volley_count):
		for shot: int in range(shots_per_volley):
			var volley_start: float = float(volley) * (float(shots_per_volley - 1) * shot_interval + volley_pause)
			_shot_times.append(volley_start + float(shot) * shot_interval)


func _attack_process(_delta: float, t: float) -> void:
	while _next_shot < _shot_times.size() and t >= _shot_times[_next_shot]:
		_fire()
		_next_shot += 1
	# Rückstoss-Wackeln nach jedem Schuss.
	if _next_shot > 0:
		var since: float = t - _shot_times[_next_shot - 1]
		visual_root.transform = _home_visual_transform
		visual_root.scale = Vector3.ONE * (1.0 + 0.08 * maxf(1.0 - since * 5.0, 0.0))
	if _next_shot >= _shot_times.size() and _cushions.is_empty():
		finish_attack()


## Aufgeben: keine neuen Schüsse mehr, fliegende Kissen landen aber noch (mit Schaden).
func give_up() -> void:
	_next_shot = _shot_times.size()
	if _cushions.is_empty():
		finish_attack()


func _fire() -> void:
	var player: Node3D = get_player()
	if player == null:
		return
	var muzzle: Vector3 = global_transform * muzzle_offset
	if muzzle.distance_to(player.global_position) > max_range:
		return
	var floor_hit: Dictionary = floor_below(player.global_position, 0.5, 20.0)
	var target: Vector3 = floor_hit["position"] as Vector3 if not floor_hit.is_empty() else player.global_position
	# Ballistik: Start + v*T + g*T²/2 = Ziel  ->  v = (Ziel - Start)/T - g*T/2
	var gravity_vector: Vector3 = get_gravity()
	var launch_velocity: Vector3 = (target - muzzle) / flight_time - gravity_vector * flight_time * 0.5
	var cushion: Area3D = PROJECTILE_SCENE.instantiate() as Area3D
	spawn_effect(cushion, muzzle)
	cushion.call("launch", muzzle, launch_velocity, gravity_vector, self, _ray_excludes())
	cushion.connect("landed", _on_cushion_landed)
	_cushions.append(cushion)
	var marker: MeshInstance3D = make_ground_disc(Color(0.75, 0.1, 0.1, 0.45))
	spawn_effect(marker, target + Vector3.UP * 0.03)
	marker.scale = Vector3(impact_radius, 1.0, impact_radius)
	# Tween hängt an der Marke selbst -> stirbt mit ihr.
	var pulse: Tween = marker.create_tween().set_loops(int(ceil(flight_time / 0.3)))
	pulse.tween_property(marker, "scale", Vector3(impact_radius * 0.6, 1.0, impact_radius * 0.6), 0.15)
	pulse.tween_property(marker, "scale", Vector3(impact_radius, 1.0, impact_radius), 0.15)
	_markers[cushion] = marker
	play_sfx(&"thump")


func _on_cushion_landed(cushion: Area3D, world_position: Vector3) -> void:
	_cushions.erase(cushion)
	var marker: Variant = _markers.get(cushion)
	_markers.erase(cushion)
	if is_instance_valid(marker):
		marker.queue_free()
	spawn_effect(make_puff(Color(1.0, 0.93, 0.85, 0.9), 8, impact_radius), world_position)
	var sound_manager: Node = get_node_or_null("/root/SoundManager")
	if sound_manager != null:
		sound_manager.call("play_sfx_at", &"puff", world_position)
	if state == State.ATTACKING and player_within(world_position, impact_radius, 1.6):
		_try_hit_player()


func _reset_custom() -> void:
	_cushions.clear()
	_markers.clear()
	_shot_times.clear()
	_next_shot = 0
