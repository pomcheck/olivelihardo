extends "res://furniture_enemy.gd"
class_name SpinningStool
## Drehhocker (VORBEIKOMMEN): einer aus einer Reihe identischer Hocker an einer Theke.
## Kommt der Spieler näher als trigger_radius: Surren + Zittern (Tell), dann wirbelt der
## Hocker auf einer FESTEN Bahn (reine Funktion der Zeit: Kreis oder Zickzack vor seinem
## Platz). Nach pass_count Durchgängen ist ihm schwindlig, er rollt heim und schläft.

enum Pattern { CIRCLE, ZIGZAG }

## Form der Bahn (vor dem Hocker, lokal -Z).
@export var pattern: Pattern = Pattern.ZIGZAG
## Seitliche Ausladung der Bahn (m).
@export var amplitude: float = 2.4
## Wie weit die Bahn nach vorne reicht (m, nur Zickzack).
@export var reach: float = 2.0
## Dauer eines Durchgangs (s) – endet jeweils wieder am Startplatz.
@export var period: float = 1.8
## Anzahl Durchgänge.
@export var pass_count: int = 3
## Schadensradius um den Hocker (m).
@export var damage_radius: float = 0.75
## Schwindel-Wackeln nach dem Angriff (s, ungefährlich).
@export var dizzy_time: float = 1.5
## Drehgeschwindigkeit des Sitzes beim Wirbeln (rad/s).
@export var spin_speed: float = 24.0

var _origin: Vector3 = Vector3.ZERO


func _init() -> void:
	tell_duration = 0.5 # Surren + Zittern
	trigger_radius = 3.0
	trigger_size = Vector3(6.0, 3.0, 6.0) # nur .y zählt beim Radius-Trigger
	trigger_offset = Vector3(0.0, 1.0, 0.0)
	cooldown_time = 1.5


func _default_visual() -> Array:
	return [&"prop_stool", [0.72, Color(0.83, 0.48, 0.12)]]


func _setup() -> void:
	give_up_time = period * float(pass_count)
	cooldown_time = dizzy_time
	floor_snap_length = 0.2


func _on_wake() -> void:
	play_sfx(&"whir")


func _tell_process(_delta: float, t: float) -> void:
	wobble_visual(t, 0.06, 40.0)
	visual_root.rotation.y = t * t * spin_speed * 0.5 # Andrehen


func _on_attack_start() -> void:
	super._on_attack_start()
	_origin = home_global_transform().origin
	play_sfx(&"attack")


## Bahnpunkt (lokal zum Startplatz) zur Zeit t. Bei t = k * period wieder (0, 0, 0).
func path_offset(t: float) -> Vector3:
	var phase: float = fposmod(t / period, 1.0)
	match pattern:
		Pattern.CIRCLE:
			var angle: float = TAU * phase
			return Vector3(amplitude * sin(angle), 0.0, -amplitude * (1.0 - cos(angle)))
		_:
			# Dreieckswelle seitlich (0 -> +A -> -A -> 0) + nach vorne und zurück.
			var tri: float = 1.0 - absf(fposmod(phase * 4.0 + 1.0, 4.0) - 2.0)
			return Vector3(amplitude * tri, 0.0, -reach * 0.5 * (1.0 - cos(TAU * phase)))


func _attack_process(delta: float, t: float) -> void:
	_dangerous = true
	var home_basis: Basis = home_global_transform().basis
	var target: Vector3 = _origin + home_basis * path_offset(minf(t + delta, give_up_time))
	_move_toward(target, delta)
	visual_root.rotation.y += spin_speed * delta
	if player_within(global_position, damage_radius, 1.6):
		_try_hit_player()


func _cooldown_process(delta: float, t: float) -> bool:
	# Schwindlig torkeln, dann (falls verschoben) zurück auf den Platz.
	if t < cooldown_time:
		wobble_visual(t, 0.2 * (1.0 - t / cooldown_time), 7.0)
		_move_toward(global_position, delta)
		return false
	visual_root.transform = _home_visual_transform
	var home: Vector3 = home_global_transform().origin
	if Vector2(global_position.x - home.x, global_position.z - home.z).length() < 0.05:
		transform = _home_transform
		return true
	var step: Vector3 = (home - global_position)
	step.y = 0.0
	_move_toward(global_position + step.limit_length(3.0 * delta), delta)
	if t > cooldown_time + 4.0: # Sicherheitsnetz gegen Hängenbleiben
		transform = _home_transform
		return true
	return false


func _move_toward(target: Vector3, delta: float) -> void:
	var wanted: Vector3 = (target - global_position) / delta
	velocity.x = wanted.x
	velocity.z = wanted.z
	apply_gravity(delta)
	move_and_slide()
