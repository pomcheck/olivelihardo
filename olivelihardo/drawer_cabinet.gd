extends "res://furniture_enemy.gd"
## Schubladen-Schrank (SPRINGEN). Sieht aus wie jeder andere Unterschrank in der Küchenzeile
## bzw. jede Kommode/Aktenschrank. Trigger im Gang -> dumpfes Klopfen (Tell), dann schiesst
## eine flache Schublade knapp über dem Boden quer über fast den ganzen Gang – dreimal im Takt.
## Sie trifft nur die Füsse: wer im richtigen Moment springt (oder abwartet), kommt drüber.

## Wie weit die Schublade in den Gang schiesst (m, ab Möbelfront).
@export var reach: float = 3.5
## Breite und Höhe der Schublade (m); Oberkante = drawer_bottom + drawer_height.
@export var drawer_width: float = 0.9
@export var drawer_height: float = 0.32
@export var drawer_bottom: float = 0.18
## Tiefe des Möbels (Front liegt bei z = -depth/2).
@export var cabinet_depth: float = 0.62
@export var drawer_color: Color = Color(0.56, 0.66, 0.55)
## Grösse des ganzen Möbels (Breite, Höhe, Tiefe) für die Kollision.
@export var cabinet_size: Vector3 = Vector3(1.2, 2.3, 0.62)
## Takt: Anzahl Stösse und Abstand (s).
@export var punch_count: int = 3
@export var punch_period: float = 1.45
@export var punch_time: float = 0.11
@export var hold_time: float = 0.4
@export var retract_time: float = 0.45

var _drawer: MeshInstance3D
var _last_punch: int = -1


func _init() -> void:
	tell_duration = 0.6
	trigger_size = Vector3(4.3, 2.5, 2.4)
	trigger_offset = Vector3(0.0, 1.25, -2.2)


func _default_visual() -> Array:
	return [&"prop_kitchen_wall", [1.2, Color(0.56, 0.66, 0.55), 0]]


func _setup() -> void:
	give_up_time = punch_period * float(punch_count - 1) + punch_time + hold_time + retract_time
	cooldown_time = 1.2
	for shape: CollisionShape3D in [$CollisionShape3D as CollisionShape3D, touch_area.get_child(0) as CollisionShape3D]:
		shape.shape = (shape.shape as BoxShape3D).duplicate() as BoxShape3D
		(shape.shape as BoxShape3D).size = cabinet_size
		shape.position = Vector3(0.0, cabinet_size.y * 0.5, 0.0)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(drawer_width, drawer_height, 1.0)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = drawer_color
	material.roughness = 0.6
	mesh.material = material
	_drawer = MeshInstance3D.new()
	_drawer.name = "Drawer"
	_drawer.mesh = mesh
	_drawer.visible = false
	add_child(_drawer)


func _on_wake() -> void:
	play_sfx(&"thunk")
	_last_punch = -1


func _tell_process(_delta: float, t: float) -> void:
	# Die Front ruckelt zweimal (als würde drinnen etwas anschlagen).
	visual_root.transform = _home_visual_transform
	var knock: float = maxf(sin(t * TAU * 3.3), 0.0)
	visual_root.position.z -= knock * 0.025


func _attack_process(_delta: float, t: float) -> void:
	var punch: int = mini(int(t / punch_period), punch_count - 1)
	var local_t: float = t - punch_period * punch
	if punch != _last_punch and local_t >= 0.0:
		_last_punch = punch
		play_sfx(&"thunk")
	var extension: float = 0.0
	if local_t < punch_time:
		extension = local_t / punch_time
	elif local_t < punch_time + hold_time:
		extension = 1.0
	elif local_t < punch_time + hold_time + retract_time:
		extension = 1.0 - (local_t - punch_time - hold_time) / retract_time
	_set_extension(extension)
	if extension > 0.3 and local_t < punch_time + hold_time and _player_on_drawer(extension):
		_try_hit_player()
	if t >= give_up_time:
		finish_attack()


func finish_attack() -> void:
	_set_extension(0.0)
	super.finish_attack()


func _set_extension(amount: float) -> void:
	var length: float = reach * amount
	_drawer.visible = length > 0.02
	if not _drawer.visible:
		return
	_drawer.scale = Vector3(1.0, 1.0, length)
	_drawer.position = Vector3(0.0, drawer_bottom + drawer_height * 0.5, -cabinet_depth * 0.5 - length * 0.5 + 0.02)


func _player_on_drawer(amount: float) -> bool:
	var player: Node3D = get_player()
	if player == null:
		return false
	var local: Vector3 = home_global_transform().affine_inverse() * player.global_position
	var top: float = drawer_bottom + drawer_height
	return absf(local.x) <= drawer_width * 0.5 + 0.3 \
		and local.z <= -cabinet_depth * 0.5 + 0.1 and local.z >= -cabinet_depth * 0.5 - reach * amount - 0.3 \
		and local.y < top - 0.05 and local.y > -0.8


func _reset_custom() -> void:
	_last_punch = -1
	if _drawer != null:
		_set_extension(0.0)
