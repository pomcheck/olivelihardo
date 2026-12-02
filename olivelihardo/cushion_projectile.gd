extends Area3D
## Lobbed cushion of the CushionMortarSofa. Flies on a ballistic arc (own integration
## with a swept ray so fast cushions never tunnel through walls), hurts the player on
## contact and bursts when it hits the world or its lifetime runs out.

const WORLD_MASK: int = 1

@export var lifetime: float = 5.0
@export var spin_speed: float = 7.0
@export var damage: int = 1

var velocity: Vector3 = Vector3.ZERO
var gravity_vector: Vector3 = Vector3(0.0, -9.8, 0.0)
var shooter: Node = null

var _done: bool = false
var _age: float = 0.0
var _visual: Node3D


func _ready() -> void:
	add_to_group("cushion_projectiles")
	collision_layer = 0
	collision_mask = WORLD_MASK
	monitoring = true
	_visual = get_node_or_null("Visual") as Node3D
	if _visual != null:
		FurnitureEnemy.convert_to_toon(_visual)
	body_entered.connect(_on_body_entered)


func launch(from_position: Vector3, launch_velocity: Vector3, gravity_override: Vector3, owner_node: Node) -> void:
	global_position = from_position
	velocity = launch_velocity
	gravity_vector = gravity_override
	shooter = owner_node


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	if _age >= lifetime:
		burst()
		return
	velocity += gravity_vector * delta
	var start: Vector3 = global_position
	var end: Vector3 = start + velocity * delta
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, end, WORLD_MASK)
	query.hit_from_inside = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit["position"]
		_handle_contact(hit["collider"] as Node)
		return
	global_position = end
	if _visual != null:
		_visual.rotation.x += spin_speed * delta
		_visual.rotation.z += spin_speed * 0.6 * delta


func _on_body_entered(body: Node3D) -> void:
	_handle_contact(body)


func _handle_contact(body: Node) -> void:
	if _done:
		return
	if body != null and body.is_in_group("player") and body.has_method("take_damage"):
		body.call("take_damage", damage)
	burst()


## Pops the cushion: feather puff, sound, then removes it.
func burst() -> void:
	if _done:
		return
	_done = true
	set_deferred("monitoring", false)
	if _visual != null:
		_visual.visible = false
	SoundManager.play_sfx_at(&"puff", global_position)
	FurnitureEnemy.spawn_puff(get_parent(), global_position, Color(1.0, 0.93, 0.85), 12, 3.0)
	queue_free()


## Removes the cushion silently (used when the shooter is reset).
func discard() -> void:
	_done = true
	queue_free()
