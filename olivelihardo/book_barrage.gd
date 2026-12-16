extends "res://furniture_enemy.gd"
## Bücher-Regal (TIMING). Ein Regal in der Wand wie alle anderen. Trigger im Gang -> Rascheln/
## Klopfen (Tell), dann schleudert es in Wellen Bücher quer über den Gang (auf Brusthöhe).
## Jede Welle fliegt in einem kleinen Fächer; zwischen den Wellen ist der Gang frei –
## wer den Takt abwartet, läuft durch.

@export var waves: int = 3
@export var wave_period: float = 0.85
@export var books_per_wave: int = 3
## Fächer-Winkel zwischen den Büchern einer Welle (Grad) und Fluggeschwindigkeit (m/s).
@export var fan_degrees: float = 16.0
@export var book_speed: float = 7.0
@export var flight_distance: float = 4.6
@export var launch_height: float = 1.1
@export var front_offset: float = 0.3
@export var hit_radius: float = 0.45
## Grösse des Regals (Breite, Höhe, Tiefe) für die Kollision.
@export var shelf_size: Vector3 = Vector3(1.2, 1.9, 0.42)

var _books: Array[Dictionary] = []
var _fired_waves: int = 0


func _init() -> void:
	tell_duration = 0.65
	trigger_size = Vector3(4.3, 2.5, 2.6)
	trigger_offset = Vector3(0.0, 1.25, -2.0)


func _default_visual() -> Array:
	return [&"prop_bookcase", [1.2, 1.9]]


func _setup() -> void:
	give_up_time = wave_period * float(waves - 1) + flight_distance / book_speed + 0.2
	cooldown_time = 1.5
	for shape: CollisionShape3D in [$CollisionShape3D as CollisionShape3D, touch_area.get_child(0) as CollisionShape3D]:
		shape.shape = (shape.shape as BoxShape3D).duplicate() as BoxShape3D
		(shape.shape as BoxShape3D).size = shelf_size
		shape.position = Vector3(0.0, shelf_size.y * 0.5, 0.0)


func _on_wake() -> void:
	play_sfx(&"clack")
	_fired_waves = 0
	_books.clear()


func _tell_process(_delta: float, t: float) -> void:
	wobble_visual(t, 0.025, 30.0)


func _attack_process(delta: float, t: float) -> void:
	while _fired_waves < waves and t >= wave_period * float(_fired_waves):
		_fire_wave(_fired_waves)
		_fired_waves += 1
	var player: Node3D = get_player()
	for book: Dictionary in _books:
		var node: Node3D = book["node"]
		if not is_instance_valid(node) or not node.visible:
			continue
		var travel: float = (book["travelled"] as float) + book_speed * delta
		book["travelled"] = travel
		node.global_position = (book["from"] as Vector3) + (book["dir"] as Vector3) * travel
		node.rotation.x += delta * 14.0
		if travel >= (book["max"] as float):
			node.visible = false
			continue
		if player != null:
			var diff: Vector3 = player.global_position + Vector3.UP * 1.0 - node.global_position
			if Vector2(diff.x, diff.z).length() <= hit_radius and absf(diff.y) < 1.0:
				node.visible = false
				_try_hit_player()
	if t >= give_up_time:
		finish_attack()


func _fire_wave(wave: int) -> void:
	play_sfx(&"whoosh")
	var home: Transform3D = home_global_transform()
	var colors: Array[Color] = [Color(0.8, 0.3, 0.25), Color(0.25, 0.45, 0.65), Color(0.9, 0.75, 0.3), Color(0.35, 0.6, 0.4)]
	for index: int in range(books_per_wave):
		var spread: float = (float(index) - float(books_per_wave - 1) * 0.5) * deg_to_rad(fan_degrees)
		spread += deg_to_rad(fan_degrees) * 0.5 * (1.0 if wave % 2 == 1 else 0.0)
		var direction: Vector3 = (home.basis * Vector3(sin(spread), 0.0, -cos(spread))).normalized()
		var from: Vector3 = home * Vector3(0.0, launch_height, -front_offset)
		var limit: float = _free_distance(from, direction, flight_distance)
		var book: MeshInstance3D = MeshInstance3D.new()
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = Vector3(0.24, 0.06, 0.32)
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = colors[(wave + index) % colors.size()]
		mesh.material = material
		book.mesh = mesh
		book.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spawn_effect(book, from)
		_books.append({"node": book, "from": from, "dir": direction, "travelled": 0.0, "max": limit})


func _free_distance(from: Vector3, direction: Vector3, distance: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + direction * distance, WORLD_MASK, _ray_excludes())
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return from.distance_to(hit["position"] as Vector3) if not hit.is_empty() else distance


func finish_attack() -> void:
	super.finish_attack()
	_books.clear()
	_free_spawned()


func _reset_custom() -> void:
	_books.clear()
	_fired_waves = 0
