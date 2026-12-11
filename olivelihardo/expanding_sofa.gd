extends "res://furniture_enemy.gd"
class_name ExpandingSofa
## Aufblas-Sofa (VORBEIKOMMEN / Weg-Sperre). Sieht aus wie ein normales Sofa neben einem
## schmalen Durchgang. Trigger im Durchgang -> Knarzen + leichtes Ausbeulen (Tell), dann
## bläst es sich massiv auf, sperrt den Durchgang (echte Kollision) und zerquetscht, wer
## darin steht. Nach swollen_time schrumpft es wieder.
## Nur die Formen der CollisionShapes werden vergrössert (keine Skalierung des Körpers),
## der Körper selbst bewegt sich nie -> er kann nichts durch Wände schieben.

## Endgrösse relativ zur normalen Grösse (x = Länge, y = Höhe, z = Tiefe).
@export var expand_scale: Vector3 = Vector3(3.2, 1.6, 3.2)
## Dauer des Aufblasens (s).
@export var expand_time: float = 0.4
## Wie lange es aufgebläht bleibt (s).
@export var swollen_time: float = 8.0
## Dauer des Zusammenschrumpfens (s, ungefährlich).
@export var deflate_time: float = 1.0
## true: Rückseite bleibt stehen, das Sofa wächst nur nach vorne (-Z) – ideal, um eine
## Gasse zu verschliessen, ohne durch die Wand dahinter zu ragen.
@export var grow_forward: bool = false

var _body_shapes: Array[CollisionShape3D] = []
var _touch_shape: CollisionShape3D
var _base_sizes: Dictionary = {}
var _base_positions: Dictionary = {}


func _init() -> void:
	tell_duration = 0.6 # Knarzen + Ausbeulen
	cooldown_time = 1.0
	give_up_time = 8.4
	trigger_size = Vector3(2.6, 2.5, 1.6)
	trigger_offset = Vector3(0.0, 1.25, -1.4)


func _default_visual() -> Array:
	return [&"prop_sofa", [2.2, Color(0.24, 0.43, 0.42)]]


func _setup() -> void:
	give_up_time = expand_time + swollen_time
	cooldown_time = deflate_time
	_touch_shape = touch_area.get_child(0) as CollisionShape3D
	for shape: CollisionShape3D in [$CollisionShape3D as CollisionShape3D, _touch_shape]:
		# Eigene Kopie der Form, damit Instanzen sich nicht gegenseitig aufblasen.
		shape.shape = shape.shape.duplicate() as BoxShape3D
		_base_sizes[shape] = (shape.shape as BoxShape3D).size
		_base_positions[shape] = shape.position
	_body_shapes.append($CollisionShape3D as CollisionShape3D)


func _on_wake() -> void:
	play_sfx(&"creak")


func _tell_process(_delta: float, t: float) -> void:
	# Ausbeulen: pulsierend leicht dicker werden.
	var bulge: float = 1.0 + absf(sin(t * 18.0)) * 0.07 * (t / tell_duration)
	visual_root.transform = _home_visual_transform
	visual_root.scale = Vector3(bulge, 1.0 + (bulge - 1.0) * 0.6, bulge)


func _on_attack_start() -> void:
	super._on_attack_start()
	play_sfx(&"pop")


func _attack_process(_delta: float, t: float) -> void:
	var progress: float = clampf(t / expand_time, 0.0, 1.0)
	_apply_inflation(ease(progress, 0.4))
	# Zerquetschen: nur solange aufgeblasen und der Spieler im Volumen steckt.
	_dangerous = true
	if t >= give_up_time:
		finish_attack()


func finish_attack() -> void:
	_enter(State.COOLDOWN) # Visual NICHT zurücksetzen, es schrumpft im Cooldown


func _cooldown_process(_delta: float, t: float) -> bool:
	var progress: float = clampf(t / deflate_time, 0.0, 1.0)
	_apply_inflation(1.0 - ease(progress, 2.0))
	return progress >= 1.0


## amount 0 = normal, 1 = voll aufgeblasen. Visual und Kollisionsformen wachsen gemeinsam
## (Formen ab Bodenmitte, damit das Sofa nach oben statt in den Boden wächst).
func _apply_inflation(amount: float) -> void:
	var factor: Vector3 = Vector3.ONE.lerp(expand_scale, amount)
	# Bei grow_forward alles so weit nach vorne schieben, dass die Rückseite fix bleibt.
	var base_depth: float = (_base_sizes[_body_shapes[0]] as Vector3).z
	var shift: Vector3 = Vector3(0.0, 0.0, -base_depth * (factor.z - 1.0) * 0.5) if grow_forward else Vector3.ZERO
	visual_root.transform = _home_visual_transform
	visual_root.scale = factor
	visual_root.position += shift
	for shape: CollisionShape3D in _base_sizes.keys():
		var margin: float = 0.1 if shape == _touch_shape else 0.0
		(shape.shape as BoxShape3D).size = (_base_sizes[shape] as Vector3) * factor + Vector3.ONE * margin * amount
		shape.position = (_base_positions[shape] as Vector3) * factor + shift


func _reset_custom() -> void:
	_apply_inflation(0.0)
	visual_root.transform = _home_visual_transform
