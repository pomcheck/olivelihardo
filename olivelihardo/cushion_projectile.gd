extends Area3D
## Kissen des CushionMortarSofa. Fliegt auf einer festen ballistischen Bahn (eigene
## Integration + Strahltest gegen die Welt, damit nichts durch Wände tunnelt).
## Es macht NUR beim Aufschlag Schaden (kleiner Radius um den Aufschlagpunkt);
## Regale/Säulen fangen es ab, wenn sie vorher im Weg sind.

signal landed(cushion: Area3D, world_position: Vector3)

const WORLD_MASK: int = 1

## Sicherheitsnetz: nach dieser Zeit platzt das Kissen in jedem Fall.
@export var lifetime: float = 6.0
@export var spin_speed: float = 7.0

var velocity: Vector3 = Vector3.ZERO
var gravity_vector: Vector3 = Vector3(0.0, -9.8, 0.0)
var shooter: Node = null

var _excludes: Array[RID] = []
var _done: bool = false
var _age: float = 0.0
@onready var _visual: Node3D = get_node_or_null("Visual") as Node3D


func _ready() -> void:
	add_to_group("cushion_projectiles")
	collision_layer = 0
	collision_mask = WORLD_MASK
	monitoring = false
	monitorable = false


func launch(from_position: Vector3, launch_velocity: Vector3, gravity_override: Vector3, owner_node: Node, excludes: Array[RID] = []) -> void:
	global_position = from_position
	velocity = launch_velocity
	gravity_vector = gravity_override
	shooter = owner_node
	_excludes = excludes


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	velocity += gravity_vector * delta
	var start: Vector3 = global_position
	var end: Vector3 = start + velocity * delta
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, end, WORLD_MASK, _excludes)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit["position"] as Vector3
		_land()
		return
	global_position = end
	if _visual != null:
		_visual.rotation.x += spin_speed * delta
		_visual.rotation.z += spin_speed * 0.6 * delta
	if _age >= lifetime:
		_land()


func _land() -> void:
	if _done:
		return
	_done = true
	landed.emit(self, global_position)
	queue_free()


## Entfernt das Kissen ohne Wirkung (Reset des Schützen).
func discard() -> void:
	_done = true
	queue_free()
