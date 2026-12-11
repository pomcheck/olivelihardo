extends CharacterBody3D
class_name FurnitureEnemy
## Basis aller Möbel-Fallen ("trial and error"-Parcours).
##
## Ein Gegner ist ein ganz normales Möbelstück aus der gemeinsamen Möbelfabrik
## (gleiche Meshes/Materialien wie die harmlosen Deko-Zwillinge). Solange er schläft,
## tut er NICHTS Sichtbares oder Hörbares. Ablauf jedes Angriffs:
##   SLEEPING  -> Spieler betritt die unsichtbare Trigger-Zone (immer gleich)
##   AWAKENING -> "Tell" (Geräusch/Wackeln/Schatten), niemals Schaden
##   ATTACKING -> deterministischer Angriff; Schaden nur, solange _dangerous = true
##   COOLDOWN  -> erholen, zurück nach Hause, danach wieder SLEEPING
## Alles läuft in _physics_process mit fester Schrittweite -> jeder Lauf ist identisch.

signal woke_up(enemy: FurnitureEnemy)
signal attack_started(enemy: FurnitureEnemy)
signal hit_player(enemy: FurnitureEnemy)
signal went_dormant(enemy: FurnitureEnemy)

enum State { SLEEPING, AWAKENING, ATTACKING, COOLDOWN }

const FurnitureFactory = preload("res://furniture_factory.gd")
const WORLD_MASK: int = 1

@export_group("Look")
## Builder-Name aus level_props.gd (z. B. &"prop_sofa"); leer = Standard des Typs.
@export var visual_builder: StringName = &""
## Parameter des Builders nach (pos, yaw), z. B. [2.2, Color(...)] für prop_sofa.
@export var visual_args: Array = []

@export_group("Trigger")
## Grösse der unsichtbaren Trigger-Box (lokal zur Ausgangsposition des Gegners).
@export var trigger_size: Vector3 = Vector3(3.0, 2.5, 3.0)
## Mittelpunkt der Trigger-Box/-Scheibe relativ zum Gegner (-Z = vor dem Möbel).
@export var trigger_offset: Vector3 = Vector3(0.0, 1.25, -2.0)
## > 0: statt der Box zählt der horizontale Abstand zum Trigger-Mittelpunkt.
@export var trigger_radius: float = 0.0
## Nur für den Level-Bau: Trigger als halbtransparente Box anzeigen.
@export var show_trigger_debug: bool = false

@export_group("Timing")
## Dauer der Vorwarnung (Tell); vorher kann der Gegner nie Schaden machen.
@export var tell_duration: float = 0.5
## Erholungszeit nach dem Angriff.
@export var cooldown_time: float = 2.0
## Spätestens nach dieser Angriffszeit gibt der Gegner auf (kein Endlos-Verfolgen).
@export var give_up_time: float = 6.0
## Schaden pro Treffer.
@export var damage: int = 1

@onready var visual_root: Node3D = $VisualRoot
@onready var touch_area: Area3D = $TouchArea

var state: State = State.SLEEPING
## Darf ein Kontakt mit der TouchArea gerade Schaden machen? (nur in ATTACKING wirksam)
var _dangerous: bool = false
var _has_hit: bool = false
var _state_time: float = 0.0
var _armed: bool = true
var _player: Node3D
var _home_transform: Transform3D
var _home_visible: bool = true
var _home_visual_transform: Transform3D
var _shape_disabled: Dictionary = {}
var _tweens: Array[Tween] = []
var _spawned: Array[Node] = []


func _ready() -> void:
	add_to_group("furniture_enemies")
	if visual_builder == &"":
		var fallback: Array = _default_visual()
		visual_builder = fallback[0]
		visual_args = fallback[1]
	if visual_builder != &"":
		FurnitureFactory.attach_visual(visual_root, visual_builder, visual_args)
	touch_area.monitorable = false
	_setup()
	_home_transform = transform
	_home_visible = visible
	_home_visual_transform = visual_root.transform
	for shape: CollisionShape3D in _all_shapes():
		_shape_disabled[shape] = shape.disabled
	if show_trigger_debug:
		_add_trigger_debug.call_deferred()


func _exit_tree() -> void:
	_free_spawned()


func _physics_process(delta: float) -> void:
	_state_time += delta
	match state:
		State.SLEEPING:
			var inside: bool = is_player_in_trigger()
			if inside and _armed and _can_trigger():
				_wake()
			elif not inside:
				_armed = true
		State.AWAKENING:
			_tell_process(delta, _state_time)
			if _state_time >= tell_duration:
				_enter(State.ATTACKING)
				attack_started.emit(self)
				_on_attack_start()
		State.ATTACKING:
			_attack_process(delta, _state_time)
			if state == State.ATTACKING:
				if _dangerous and not _has_hit and _touching_player():
					_try_hit_player()
				if _state_time >= give_up_time:
					give_up()
		State.COOLDOWN:
			if _cooldown_process(delta, _state_time):
				_go_dormant()


# ---------------------------------------------------------------- Hooks für Subklassen

## [builder: StringName, args: Array] – Aussehen, falls das Level nichts setzt.
func _default_visual() -> Array:
	return [&"", []]


## Einmalig in _ready (nach dem Aufbau des Visuals, vor dem Merken der Ausgangslage).
func _setup() -> void:
	pass


## Zusätzliche Trigger-Bedingung (z. B. FlyingArmchair: nur einmal pro Reset).
func _can_trigger() -> bool:
	return true


## Beim Aufwachen: Ziel merken, Tell-Geräusch abspielen …
func _on_wake() -> void:
	pass


## Jeder Frame der Vorwarnung (t = Sekunden seit Aufwachen).
func _tell_process(_delta: float, t: float) -> void:
	wobble_visual(t, 0.05, 22.0)


func _on_attack_start() -> void:
	visual_root.transform = _home_visual_transform


## Jeder Angriffs-Frame; zum Beenden finish_attack() aufrufen.
func _attack_process(_delta: float, _t: float) -> void:
	finish_attack()


## Jeder Cooldown-Frame; true zurückgeben, sobald der Gegner wieder schlafen darf.
func _cooldown_process(_delta: float, t: float) -> bool:
	return t >= cooldown_time


## Subklassen-eigene Werte (Phasen, Formen …) auf den Ausgangszustand setzen.
func _reset_custom() -> void:
	pass


# ---------------------------------------------------------------- Zustandswechsel

func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	_dangerous = false


func _wake() -> void:
	_has_hit = false
	_enter(State.AWAKENING)
	woke_up.emit(self)
	_on_wake()


## Angriff beenden -> COOLDOWN.
func finish_attack() -> void:
	_enter(State.COOLDOWN)
	visual_root.transform = _home_visual_transform


## Aufgeben (give_up_time erreicht) – Standard: wie finish_attack().
func give_up() -> void:
	finish_attack()


func _go_dormant() -> void:
	_enter(State.SLEEPING)
	_armed = false # erst wieder scharf, wenn der Spieler die Zone verlassen hat
	velocity = Vector3.ZERO
	went_dormant.emit(self)


## Stellt EXAKT den Anfangszustand wieder her (Transform, Sichtbarkeit, Kollision,
## Timer); laufende Tweens werden gestoppt, Projektile/Schatten gelöscht.
func reset_to_dormant() -> void:
	for tween: Tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()
	_free_spawned()
	transform = _home_transform
	visible = _home_visible
	visual_root.transform = _home_visual_transform
	velocity = Vector3.ZERO
	for shape: CollisionShape3D in _shape_disabled.keys():
		shape.set_deferred("disabled", _shape_disabled[shape])
	_reset_custom()
	_enter(State.SLEEPING)
	_armed = true
	_has_hit = false


## Alter Name, damit bestehender Code weiter funktioniert.
func reset_to_sleeping() -> void:
	reset_to_dormant()


func is_dormant() -> bool:
	return state == State.SLEEPING


# ---------------------------------------------------------------- Trigger & Spieler

func get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player


## Weltlage der Ausgangsposition (Trigger hängt daran, nicht am bewegten Körper).
func home_global_transform() -> Transform3D:
	var parent_3d: Node3D = get_parent() as Node3D
	return parent_3d.global_transform * _home_transform if parent_3d != null else _home_transform


func is_player_in_trigger() -> bool:
	var player: Node3D = get_player()
	if player == null:
		return false
	var local: Vector3 = home_global_transform().affine_inverse() * player.global_position
	var offset: Vector3 = local - trigger_offset
	if trigger_radius > 0.0:
		return Vector2(offset.x, offset.z).length() <= trigger_radius and absf(offset.y) <= trigger_size.y * 0.5
	var half: Vector3 = trigger_size * 0.5
	return absf(offset.x) <= half.x and absf(offset.y) <= half.y and absf(offset.z) <= half.z


func _touching_player() -> bool:
	var player: Node3D = get_player()
	return player != null and touch_area.overlaps_body(player)


## Horizontaler Abstand zum Spieler <= radius (und ungefähr gleiche Höhe).
func player_within(center: Vector3, radius: float, max_height: float = 2.0) -> bool:
	var player: Node3D = get_player()
	if player == null:
		return false
	var diff: Vector3 = player.global_position - center
	return Vector2(diff.x, diff.z).length() <= radius and diff.y > -max_height and diff.y < max_height


## Fügt dem Spieler höchstens einmal pro Angriff Schaden zu.
func _try_hit_player() -> void:
	if _has_hit or state != State.ATTACKING:
		return
	var player: Node3D = get_player()
	if player == null or not player.has_method("take_damage"):
		return
	_has_hit = true
	player.call("take_damage", damage)
	hit_player.emit(self)


## Bodenpunkt senkrecht unter `from` (Spieler/Gegner werden ignoriert).
func floor_below(from: Vector3, up: float = 1.2, down: float = 30.0) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from + Vector3.UP * up, from + Vector3.DOWN * down, WORLD_MASK, _ray_excludes())
	return get_world_3d().direct_space_state.intersect_ray(query)


func _ray_excludes() -> Array[RID]:
	var excludes: Array[RID] = [get_rid()]
	var player: CollisionObject3D = get_player() as CollisionObject3D
	if player != null:
		excludes.append(player.get_rid())
	return excludes


# ---------------------------------------------------------------- Bewegung & Effekte

func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta


## Dreht den Körper so, dass die Vorderseite (-Z) in Richtung `direction` zeigt.
func face_direction(direction: Vector3) -> void:
	if Vector2(direction.x, direction.z).length() > 0.001:
		rotation.y = atan2(-direction.x, -direction.z)


## Schnelles Wackeln des Visuals (Tell); t = Zeit, amount in Radiant.
func wobble_visual(t: float, amount: float, frequency: float) -> void:
	visual_root.transform = _home_visual_transform
	visual_root.rotation.z = sin(t * frequency) * amount
	visual_root.rotation.x = sin(t * frequency * 1.37) * amount * 0.5


func set_collision_enabled(enabled: bool) -> void:
	for shape: CollisionShape3D in _all_shapes():
		shape.set_deferred("disabled", not enabled)


func _all_shapes() -> Array[CollisionShape3D]:
	var shapes: Array[CollisionShape3D] = []
	for node: Node in [self, touch_area]:
		for child: Node in node.get_children():
			if child is CollisionShape3D:
				shapes.append(child as CollisionShape3D)
	return shapes


func play_sfx(effect_name: StringName) -> void:
	var sound_manager: Node = get_node_or_null("/root/SoundManager")
	if sound_manager != null:
		sound_manager.call("play_sfx_at", effect_name, global_position)


## Tween, der bei reset_to_dormant() automatisch gestoppt wird.
func make_tween() -> Tween:
	var tween: Tween = create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tweens.append(tween)
	return tween


## Effekt-Knoten (Schatten, Projektile, Staub) in die Welt setzen; wird beim Reset gelöscht.
func spawn_effect(node: Node3D, world_position: Vector3) -> Node3D:
	var holder: Node = get_parent() if get_parent() != null else self
	holder.add_child(node)
	node.global_position = world_position
	_spawned.append(node)
	return node


func _free_spawned() -> void:
	for node: Node in _spawned:
		if is_instance_valid(node):
			node.queue_free()
	_spawned.clear()


## Flache, dunkle, unbeleuchtete Scheibe (Bodenschatten / Landemarke), Radius 1 m.
static func make_ground_disc(color: Color) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 0.02
	mesh.radial_segments = 32
	mesh.rings = 1
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	mesh.material = material
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "GroundDisc"
	disc.mesh = mesh
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return disc


## Kleine Staubwolke (nur als Tell/Aufprall, nie im Ruhezustand). Löscht sich selbst.
static func make_puff(color: Color, count: int = 8, spread: float = 1.2) -> Node3D:
	var puff: Node3D = Node3D.new()
	puff.name = "Puff"
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	sphere.radial_segments = 8
	sphere.rings = 4
	sphere.material = material
	var tween: Tween = puff.create_tween().set_parallel(true)
	for index: int in range(count):
		var bit: MeshInstance3D = MeshInstance3D.new()
		bit.mesh = sphere
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.add_child(bit)
		var angle: float = TAU * float(index) / float(count)
		var target: Vector3 = Vector3(cos(angle) * spread, 0.25 + 0.15 * float(index % 3), sin(angle) * spread)
		tween.tween_property(bit, "position", target * 0.5, 0.45).set_ease(Tween.EASE_OUT)
		tween.tween_property(bit, "scale", Vector3.ONE * 2.2, 0.45)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.45)
	tween.chain().tween_callback(puff.queue_free)
	return puff


func _add_trigger_debug() -> void:
	var box: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	if trigger_radius > 0.0:
		mesh.size = Vector3(trigger_radius * 2.0, trigger_size.y, trigger_radius * 2.0)
	else:
		mesh.size = trigger_size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.1, 0.6, 0.18)
	mesh.material = material
	box.mesh = mesh
	get_parent().add_child(box) # Debug-Box überlebt Resets
	box.global_transform = home_global_transform() * Transform3D(Basis.IDENTITY, trigger_offset)
