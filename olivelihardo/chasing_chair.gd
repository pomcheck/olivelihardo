extends "res://furniture_enemy.gd"
class_name ChasingChair
## Bürostuhl (AUSWEICHEN): steht in einer Reihe identischer Stühle. Trigger -> der Stuhl
## rattert kurz (Tell), dann rollt er sehr schnell GERADEAUS auf die Stelle zu, an der
## der Spieler am Ende des Tells stand, und korrigiert nur langsam nach.
## Treppen/Rampen schafft er nicht (kleiner floor_max_angle) – sie wirken wie Wände.
## Fährt er gegen eine Wand/ein Regal, ist er kurz betäubt, rattert erneut und startet neu.
## Nach give_up_time rollt er auf direktem Weg nach Hause.

## Rollgeschwindigkeit (m/s).
@export var speed: float = 9.0
## Wie schnell er die Richtung nachkorrigiert (Grad/s) – klein = fast nur Geraden.
@export var turn_rate_degrees: float = 30.0
## Betäubungszeit nach einem Aufprall.
@export var stun_time: float = 1.5
## Geschwindigkeit der Heimfahrt (ungefährlich).
@export var return_speed: float = 7.0
## Steilster Boden, den er hochrollen kann (Treppen/Rampen sind 11°–27°).
@export var max_floor_degrees: float = 8.0

enum Phase { CHARGE, STUN, RETELL }

var _phase: Phase = Phase.CHARGE
var _phase_time: float = 0.0
var _heading: Vector3 = Vector3.FORWARD
var _return_stuck_time: float = 0.0


func _init() -> void:
	tell_duration = 0.4 # kurzes Rattern
	give_up_time = 6.0
	cooldown_time = 0.0
	trigger_size = Vector3(4.0, 2.5, 6.0)
	trigger_offset = Vector3(0.0, 1.25, -4.0)


func _default_visual() -> Array:
	return [&"prop_office_chair", []]


func _setup() -> void:
	floor_max_angle = deg_to_rad(max_floor_degrees)
	floor_snap_length = 0.1
	floor_stop_on_slope = true


func _on_wake() -> void:
	play_sfx(&"creak")
	spawn_effect(make_puff(Color(0.85, 0.8, 0.72, 0.7), 6, 0.6), global_position)


func _tell_process(_delta: float, t: float) -> void:
	_rattle(t)


func _on_attack_start() -> void:
	super._on_attack_start()
	_aim_at_player()
	_set_phase(Phase.CHARGE)
	play_sfx(&"attack")


func _attack_process(delta: float, _t: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.CHARGE:
			_dangerous = true
			_turn_toward_player(delta)
			velocity.x = _heading.x * speed
			velocity.z = _heading.z * speed
			apply_gravity(delta)
			face_direction(_heading)
			move_and_slide()
			visual_root.rotation.y += delta * 10.0 # Sitz dreht sich beim Rollen
			if _crashed():
				_set_phase(Phase.STUN)
				play_sfx(&"slam")
				spawn_effect(make_puff(Color(0.85, 0.8, 0.72, 0.8), 8, 1.0), global_position)
		Phase.STUN:
			_dangerous = false
			_brake(delta)
			wobble_visual(_phase_time, 0.12 * (1.0 - _phase_time / stun_time), 9.0)
			if _phase_time >= stun_time:
				_set_phase(Phase.RETELL)
				play_sfx(&"creak")
		Phase.RETELL:
			# Erneuter Tell, bevor er wieder gefährlich wird.
			_dangerous = false
			_brake(delta)
			_rattle(_phase_time)
			if _phase_time >= tell_duration:
				visual_root.transform = _home_visual_transform
				_aim_at_player()
				_set_phase(Phase.CHARGE)


## Heimfahrt in gerader Linie; wenn etwas im Weg ist (>0.8 s kein Fortschritt),
## fährt er ohne Kollision weiter, damit er nie hängen bleibt.
func _cooldown_process(delta: float, _t: float) -> bool:
	var home: Vector3 = home_global_transform().origin
	var to_home: Vector3 = home - global_position
	to_home.y = 0.0
	if to_home.length() < 0.12:
		transform = _home_transform
		velocity = Vector3.ZERO
		collision_mask = 1
		return true
	var step: Vector3 = to_home.normalized() * minf(return_speed, to_home.length() / delta)
	# Beim Zurückrollen langsam wieder in die Ausgangsrichtung drehen (kein Ruck am Ziel).
	rotation.y = lerp_angle(rotation.y, _home_transform.basis.get_euler().y, minf(delta * 4.0, 1.0))
	velocity.x = step.x
	velocity.z = step.z
	apply_gravity(delta)
	var before: Vector3 = global_position
	move_and_slide()
	if before.distance_to(global_position) < return_speed * delta * 0.25:
		_return_stuck_time += delta
	if _return_stuck_time > 0.8:
		collision_mask = 0
		global_position += Vector3(step.x, 0.0, step.z) * delta
		global_position.y = lerpf(global_position.y, home.y, minf(delta * 4.0, 1.0))
	return false


func _reset_custom() -> void:
	_set_phase(Phase.CHARGE)
	_heading = Vector3.FORWARD
	collision_mask = 1
	_return_stuck_time = 0.0


func finish_attack() -> void:
	super.finish_attack()
	_return_stuck_time = 0.0


func _set_phase(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0


func _rattle(t: float) -> void:
	visual_root.transform = _home_visual_transform
	visual_root.rotation.y = sin(t * 38.0) * 0.12
	visual_root.position.y = absf(sin(t * 31.0)) * 0.04


func _aim_at_player() -> void:
	var player: Node3D = get_player()
	var direction: Vector3 = Vector3.ZERO
	if player != null:
		direction = player.global_position - global_position
	direction.y = 0.0
	if direction.length() < 0.05:
		direction = -global_transform.basis.z
		direction.y = 0.0
	_heading = direction.normalized()


func _turn_toward_player(delta: float) -> void:
	var player: Node3D = get_player()
	if player == null:
		return
	var wanted: Vector3 = player.global_position - global_position
	wanted.y = 0.0
	if wanted.length() < 0.05:
		return
	var current_angle: float = atan2(_heading.x, _heading.z)
	var wanted_angle: float = atan2(wanted.x, wanted.z)
	var max_step: float = deg_to_rad(turn_rate_degrees) * delta
	var diff: float = clampf(wrapf(wanted_angle - current_angle, -PI, PI), -max_step, max_step)
	_heading = Vector3(sin(current_angle + diff), 0.0, cos(current_angle + diff))


## Frontal gegen Weltgeometrie (Wand, Regal, Treppenstufe) gefahren?
func _crashed() -> bool:
	for index: int in range(get_slide_collision_count()):
		var collision: KinematicCollision3D = get_slide_collision(index)
		var collider: Node = collision.get_collider() as Node
		if collider != null and collider.is_in_group("player"):
			continue
		var normal: Vector3 = collision.get_normal()
		if normal.y >= cos(floor_max_angle) - 0.001:
			continue # befahrbarer Boden
		# Wand ODER zu steile Rampe/Stufe: zählt, wenn sie frontal im Weg ist.
		var flat_normal: Vector3 = Vector3(normal.x, 0.0, normal.z).normalized()
		if flat_normal.dot(_heading) < -0.35:
			return true
	return false


func _brake(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, speed * delta * 4.0)
	velocity.z = move_toward(velocity.z, 0.0, speed * delta * 4.0)
	apply_gravity(delta)
	move_and_slide()
