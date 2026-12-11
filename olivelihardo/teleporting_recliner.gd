extends "res://furniture_enemy.gd"
class_name TeleportingRecliner
## Fernsehsessel (AUSWEICHEN, Hinterhalt). Sieht aus wie ein normaler Relaxsessel.
## Überquert der Spieler den Trigger: leises Hebel-"Klick" (Tell), der Sessel verschwindet,
## taucht vanish_delay später HINTER dem Spieler auf (Stelle beim Auslösen berechnet:
## Spielerposition - Bewegungsrichtung * behind_distance, geprüft auf Boden/Wände,
## sonst an seinem Platz), holt kurz aus (zweiter Tell) und macht EINEN kurzen Satz.
## Stehenbleiben wird bestraft, Weiterlaufen/Seitwärtsgehen weicht aus.

## Abstand hinter dem Spieler (m).
@export var behind_distance: float = 2.2
## Unsichtbare Zeit zwischen Verschwinden und Auftauchen (s).
@export var vanish_delay: float = 0.8
## Ausholen nach dem Auftauchen (s) – zweiter Tell, noch kein Schaden.
@export var windup_time: float = 0.25
## Dauer des Satzes (s) = einziges Schadensfenster.
@export var dash_time: float = 0.22
## Über das Ziel hinaus (m) – trifft, wer stehen bleibt.
@export var dash_overshoot: float = 0.8
## Maximale Satzlänge (m).
@export var max_dash_distance: float = 4.0

enum Phase { VANISHED, WINDUP, DASH }

var _phase: Phase = Phase.VANISHED
var _ambush_spot: Vector3 = Vector3.ZERO
var _dash_velocity: Vector3 = Vector3.ZERO


func _init() -> void:
	tell_duration = 0.35 # Hebel-Klick
	cooldown_time = 1.5
	give_up_time = 5.0
	trigger_size = Vector3(6.0, 2.5, 1.5)
	trigger_offset = Vector3(0.0, 1.25, -3.0)


func _default_visual() -> Array:
	return [&"prop_recliner_static", [Color(0.45, 0.28, 0.5)]]


func _on_wake() -> void:
	play_sfx(&"click")
	_ambush_spot = _find_ambush_spot()


func _tell_process(_delta: float, t: float) -> void:
	# Lehne kippt kaum merklich nach hinten (Hebel).
	visual_root.transform = _home_visual_transform
	visual_root.rotation.x = 0.06 * clampf(t / tell_duration, 0.0, 1.0)


func _on_attack_start() -> void:
	super._on_attack_start()
	_phase = Phase.VANISHED
	visible = false
	set_collision_enabled(false)
	play_sfx(&"teleport")


func _attack_process(delta: float, t: float) -> void:
	match _phase:
		Phase.VANISHED:
			if t >= vanish_delay:
				_appear()
		Phase.WINDUP:
			var progress: float = clampf((t - vanish_delay) / windup_time, 0.0, 1.0)
			visual_root.transform = _home_visual_transform
			visual_root.position.z = 0.25 * progress # zurücklehnen = ausholen
			visual_root.rotation.x = 0.15 * progress
			if t >= vanish_delay + windup_time:
				visual_root.transform = _home_visual_transform
				_phase = Phase.DASH
				play_sfx(&"whoosh")
		Phase.DASH:
			_dangerous = true
			velocity.x = _dash_velocity.x
			velocity.z = _dash_velocity.z
			apply_gravity(delta)
			move_and_slide()
			if t >= vanish_delay + windup_time + dash_time:
				velocity = Vector3.ZERO
				finish_attack()


func _appear() -> void:
	global_position = _ambush_spot
	visible = true
	set_collision_enabled(true)
	play_sfx(&"click")
	# Ziel beim Auftauchen festlegen; danach keine Korrektur mehr.
	var player: Node3D = get_player()
	var target: Vector3 = player.global_position if player != null else _ambush_spot - global_transform.basis.z
	var direction: Vector3 = target - _ambush_spot
	direction.y = 0.0
	if direction.length() < 0.05:
		direction = -global_transform.basis.z
	face_direction(direction)
	var distance: float = clampf(direction.length() + dash_overshoot, 1.0, max_dash_distance)
	_dash_velocity = direction.normalized() * distance / dash_time
	_phase = Phase.WINDUP


func _cooldown_process(_delta: float, t: float) -> bool:
	if t < cooldown_time:
		return false
	# Erst verschwinden, dann unsichtbar heim (nie zwei Angriffe pro Auslösung).
	if t < cooldown_time + 0.4:
		if visible:
			visible = false
			set_collision_enabled(false)
			play_sfx(&"teleport")
		return false
	transform = _home_transform
	visible = _home_visible
	set_collision_enabled(true)
	return true


## Stelle hinter dem Spieler; ungültig (kein Boden, in/hinter Wand) -> eigener Platz.
func _find_ambush_spot() -> Vector3:
	var home: Vector3 = home_global_transform().origin
	var player: Node3D = get_player()
	if player == null:
		return home
	var direction: Vector3 = Vector3.ZERO
	if player.has_method("get_move_direction"):
		direction = player.call("get_move_direction") as Vector3
	direction.y = 0.0
	if direction.length() < 0.05:
		direction = player.global_position - home
		direction.y = 0.0
	if direction.length() < 0.05:
		return home
	var candidate: Vector3 = player.global_position - direction.normalized() * behind_distance
	var floor_hit: Dictionary = floor_below(candidate, 1.2, 2.5)
	if floor_hit.is_empty() or absf((floor_hit["position"] as Vector3).y - player.global_position.y) > 1.0:
		return home
	candidate = floor_hit["position"] as Vector3
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	# Freie Sicht Spieler -> Stelle (nicht hinter einer Wand)?
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		player.global_position + Vector3.UP * 0.8, candidate + Vector3.UP * 0.8, WORLD_MASK, _ray_excludes())
	if not space.intersect_ray(ray).is_empty():
		return home
	# Platz für den Sessel (nicht in einem Regal)?
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, 1.0)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, candidate + Vector3.UP * 0.65)
	query.collision_mask = WORLD_MASK
	query.exclude = _ray_excludes()
	if not space.intersect_shape(query, 1).is_empty():
		return home
	return candidate


func _reset_custom() -> void:
	_phase = Phase.VANISHED
	_dash_velocity = Vector3.ZERO
