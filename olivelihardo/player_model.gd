extends Node3D
## Spielerfigur: ein Mensch mit dunkler Haut, türkisblauem Hoodie, blauvioletter Jeans und
## grauen Sneakers. Aus einfachen, runden Grundformen gebaut (wenige Polygone), mit echten
## Gelenken (Hüfte/Knie/Knöchel, Schulter/Ellbogen, Oberkörper, Kopf) und einer weichen,
## prozeduralen Laufanimation. Vorderseite = lokal -Z.
##
## player.gd ruft jedes Physik-Frame update_locomotion() auf. Bei jedem Fussaufsatz wird das
## Signal footstep ausgelöst (für die Schrittgeräusche).

signal footstep(is_left: bool)

const SKIN: Color = Color(0.29, 0.18, 0.12)
const SKIN_SHADE: Color = Color(0.22, 0.13, 0.09)
const HAIR: Color = Color(0.05, 0.035, 0.03)
const HOODIE: Color = Color(0.07, 0.6, 0.68)
const HOODIE_DARK: Color = Color(0.05, 0.46, 0.53)
const JEANS: Color = Color(0.3, 0.27, 0.72)
const SHOE: Color = Color(0.46, 0.47, 0.5)
const SOLE: Color = Color(0.93, 0.93, 0.9)
const FABRIC_TEXTURE: Texture2D = preload("res://textures/upholstery_weave.svg")

## Schrittlänge eines ganzen Zyklus (zwei Schritte) in Metern – koppelt die Beine an die
## tatsächlich gelaufene Strecke, damit die Füsse nicht rutschen.
@export var stride_length: float = 1.7
## Wie weit Oberschenkel nach vorne/hinten schwingen (rad).
@export var hip_swing: float = 0.5
## Armschwung (rad).
@export var arm_swing: float = 0.42

# Gelenke (von player.gd und den Emotes benutzt)
var hips: Node3D
var spine: Node3D
var head: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var left_knee: Node3D
var right_knee: Node3D
var left_ankle: Node3D
var right_ankle: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var left_elbow: Node3D
var right_elbow: Node3D

var _phase: float = 0.0
var _gait: float = 0.0 # 0 = steht, 1 = läuft voll
var _crouch: float = 0.0
var _air: float = 0.0
var _idle_time: float = 0.0
var _materials: Dictionary = {}


func _ready() -> void:
	_build_body()


# ---------------------------------------------------------------- Aufbau

func _mat(color: Color, fabric: bool = false, roughness: float = 0.7) -> StandardMaterial3D:
	var key: String = "%s_%s" % [color.to_html(), fabric]
	if _materials.has(key):
		return _materials[key]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if fabric:
		material.albedo_texture = FABRIC_TEXTURE
		material.uv1_scale = Vector3(4.0, 4.0, 1.0)
		material.roughness = 0.92
	_materials[key] = material
	return material


func _joint(parent: Node3D, joint_name: String, local_position: Vector3) -> Node3D:
	var joint: Node3D = Node3D.new()
	joint.name = joint_name
	joint.position = local_position
	parent.add_child(joint)
	return joint


## Kapsel entlang der lokalen Y-Achse (Gliedmassen, Rumpf).
func _capsule(parent: Node3D, radius: float, height: float, center: Vector3, material: Material, scale_xyz: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.0)
	mesh.radial_segments = 12
	mesh.rings = 4
	return _add_mesh(parent, mesh, center, material, scale_xyz)


func _sphere(parent: Node3D, radius: float, center: Vector3, material: Material, scale_xyz: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	return _add_mesh(parent, mesh, center, material, scale_xyz)


func _box(parent: Node3D, size: Vector3, center: Vector3, material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _add_mesh(parent, mesh, center, material, Vector3.ONE)


func _cylinder(parent: Node3D, radius: float, height: float, center: Vector3, material: Material) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	return _add_mesh(parent, mesh, center, material, Vector3.ONE)


func _add_mesh(parent: Node3D, mesh: Mesh, center: Vector3, material: Material, scale_xyz: Vector3) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	instance.scale = scale_xyz
	parent.add_child(instance)
	return instance


func _build_body() -> void:
	var skin: StandardMaterial3D = _mat(SKIN, false, 0.55)
	var hoodie: StandardMaterial3D = _mat(HOODIE, true)
	var hoodie_dark: StandardMaterial3D = _mat(HOODIE_DARK, true)
	var jeans: StandardMaterial3D = _mat(JEANS, true)
	var shoe: StandardMaterial3D = _mat(SHOE, false, 0.6)
	var sole: StandardMaterial3D = _mat(SOLE, false, 0.7)
	var hair: StandardMaterial3D = _mat(HAIR, false, 0.85)
	var white: StandardMaterial3D = _mat(Color(0.95, 0.94, 0.9), false, 0.4)
	var iris: StandardMaterial3D = _mat(Color(0.12, 0.07, 0.05), false, 0.3)

	# Becken (Jeans) – alles Weitere hängt daran, damit das Becken wippen/kippen kann.
	hips = _joint(self, "Hips", Vector3(0.0, 0.93, 0.0))
	_capsule(hips, 0.15, 0.36, Vector3(0.0, 0.0, 0.0), jeans, Vector3(1.0, 0.62, 0.78)).rotation.z = PI * 0.5
	_box(hips, Vector3(0.3, 0.035, 0.22), Vector3(0.0, 0.07, 0.0), _mat(Color(0.12, 0.1, 0.09), false, 0.5)) # Gürtel

	# Beine
	for side: float in [-1.0, 1.0]:
		var leg: Node3D = _joint(hips, "LeftLegPivot" if side < 0.0 else "RightLegPivot", Vector3(side * 0.1, -0.03, 0.0))
		_capsule(leg, 0.085, 0.45, Vector3(0.0, -0.2, 0.0), jeans)
		var knee: Node3D = _joint(leg, "Knee", Vector3(0.0, -0.41, 0.0))
		_capsule(knee, 0.072, 0.43, Vector3(0.0, -0.19, 0.0), jeans)
		_cylinder(knee, 0.078, 0.05, Vector3(0.0, -0.37, 0.0), jeans) # Hosensaum
		var ankle: Node3D = _joint(knee, "Ankle", Vector3(0.0, -0.41, 0.0))
		var foot: MeshInstance3D = _capsule(ankle, 0.058, 0.28, Vector3(0.0, -0.025, -0.05), shoe, Vector3(1.25, 1.0, 1.0))
		foot.rotation.x = PI * 0.5
		_box(ankle, Vector3(0.115, 0.024, 0.25), Vector3(0.0, -0.07, -0.05), sole)
		if side < 0.0:
			left_leg_pivot = leg
			left_knee = knee
			left_ankle = ankle
		else:
			right_leg_pivot = leg
			right_knee = knee
			right_ankle = ankle

	# Oberkörper im Hoodie
	spine = _joint(hips, "Spine", Vector3(0.0, 0.05, 0.0))
	_capsule(spine, 0.19, 0.62, Vector3(0.0, 0.27, 0.0), hoodie, Vector3(1.05, 1.0, 0.72))
	_capsule(spine, 0.2, 0.42, Vector3(0.0, 0.07, 0.0), hoodie_dark, Vector3(1.1, 0.2, 0.74)) # Bund
	_box(spine, Vector3(0.27, 0.13, 0.03), Vector3(0.0, 0.14, -0.135), hoodie_dark) # Bauchtasche
	_sphere(spine, 0.17, Vector3(0.0, 0.58, 0.07), hoodie_dark, Vector3(1.15, 0.62, 0.9)) # Kapuze
	for side: float in [-1.0, 1.0]:
		_cylinder(spine, 0.007, 0.16, Vector3(side * 0.045, 0.45, -0.14), white) # Kordeln
	_cylinder(spine, 0.05, 0.1, Vector3(0.0, 0.6, -0.01), skin) # Hals

	# Arme
	for side: float in [-1.0, 1.0]:
		var shoulder: Node3D = _joint(spine, "LeftArmPivot" if side < 0.0 else "RightArmPivot", Vector3(side * 0.205, 0.49, 0.0))
		_sphere(shoulder, 0.064, Vector3(side * -0.01, 0.0, 0.0), hoodie)
		_capsule(shoulder, 0.06, 0.32, Vector3(0.0, -0.14, 0.0), hoodie)
		var elbow: Node3D = _joint(shoulder, "Elbow", Vector3(0.0, -0.29, 0.0))
		_capsule(elbow, 0.054, 0.28, Vector3(0.0, -0.12, 0.0), hoodie)
		_cylinder(elbow, 0.052, 0.05, Vector3(0.0, -0.25, 0.0), hoodie_dark) # Bündchen
		_sphere(elbow, 0.052, Vector3(0.0, -0.31, -0.005), skin, Vector3(0.75, 1.15, 0.55)) # Hand
		if side < 0.0:
			left_arm_pivot = shoulder
			left_elbow = elbow
		else:
			right_arm_pivot = shoulder
			right_elbow = elbow

	# Kopf
	head = _joint(spine, "Head", Vector3(0.0, 0.66, 0.0))
	_sphere(head, 0.118, Vector3(0.0, 0.1, 0.0), skin, Vector3(0.9, 1.08, 1.0))
	_sphere(head, 0.08, Vector3(0.0, 0.035, -0.035), skin, Vector3(1.0, 0.85, 1.05)) # Kiefer
	_sphere(head, 0.083, Vector3(0.0, 0.03, -0.032), hair, Vector3(1.03, 0.62, 1.07)) # kurzer Bart
	_sphere(head, 0.122, Vector3(0.0, 0.155, 0.012), hair, Vector3(0.93, 0.6, 1.02)) # kurze Haare
	_sphere(head, 0.022, Vector3(0.0, 0.085, -0.115), _mat(SKIN_SHADE, false, 0.55), Vector3(0.9, 0.8, 1.0)) # Nase
	for side: float in [-1.0, 1.0]:
		_sphere(head, 0.025, Vector3(side * 0.108, 0.095, 0.005), skin, Vector3(0.5, 1.0, 0.8)) # Ohr
		_sphere(head, 0.017, Vector3(side * 0.04, 0.118, -0.098), white, Vector3(1.0, 0.8, 0.5)) # Auge
		_sphere(head, 0.009, Vector3(side * 0.04, 0.117, -0.106), iris)
		_box(head, Vector3(0.038, 0.008, 0.01), Vector3(side * 0.041, 0.142, -0.104), hair) # Augenbraue


# ---------------------------------------------------------------- Animation

## Pro Physik-Frame aufrufen. speed = horizontale Geschwindigkeit (m/s), full_speed = Laufen.
func update_locomotion(delta: float, speed: float, full_speed: float, grounded: bool, sneaking: bool) -> void:
	_idle_time += delta
	var target_gait: float = clampf(speed / full_speed, 0.0, 1.0) if grounded else 0.0
	# Weiche Übergänge (exponentielles Nachziehen statt Sprüngen).
	_gait = lerpf(_gait, target_gait, 1.0 - exp(-delta * 10.0))
	_crouch = lerpf(_crouch, 1.0 if sneaking else 0.0, 1.0 - exp(-delta * 8.0))
	_air = lerpf(_air, 0.0 if grounded else 1.0, 1.0 - exp(-delta * 12.0))

	# Phase folgt der gelaufenen Strecke -> keine rutschenden Füsse.
	var previous_phase: float = _phase
	if grounded and speed > 0.05:
		var stride: float = stride_length * (0.7 if sneaking else 1.0)
		_phase += speed * delta * TAU / stride
	# Fussaufsatz: wenn ein Bein ganz vorne ist (sin(phase) = 1 bzw. -1).
	if grounded and _gait > 0.25:
		var steps_before: int = int(floor((previous_phase - PI * 0.5) / PI))
		var steps_after: int = int(floor((_phase - PI * 0.5) / PI))
		if steps_after != steps_before:
			footstep.emit(steps_after % 2 == 0)

	var gait: float = _gait
	var swing: float = sin(_phase)
	var swing_speed: float = cos(_phase) # > 0: linkes Bein schwingt nach vorne
	for side: float in [-1.0, 1.0]:
		var s: float = swing if side < 0.0 else -swing
		var forward_motion: float = swing_speed if side < 0.0 else -swing_speed
		var leg: Node3D = left_leg_pivot if side < 0.0 else right_leg_pivot
		var knee: Node3D = left_knee if side < 0.0 else right_knee
		var ankle: Node3D = left_ankle if side < 0.0 else right_ankle
		var arm: Node3D = left_arm_pivot if side < 0.0 else right_arm_pivot
		var elbow: Node3D = left_elbow if side < 0.0 else right_elbow
		# Beine: Oberschenkel schwingt, Knie beugt sich in der Schwungphase (Bein kommt nach vorne).
		var thigh: float = s * hip_swing * gait
		var knee_bend: float = gait * (0.12 + 0.95 * pow(maxf(forward_motion, 0.0), 1.5))
		thigh += _crouch * 0.7 + _air * 0.4
		knee_bend += _crouch * 1.4 + _air * 0.75
		leg.rotation.x = thigh
		knee.rotation.x = -knee_bend
		# Fuss möglichst flach halten (Fussneigung = Hüfte - Knie + Knöchel ≈ 0), in der Luft locker.
		ankle.rotation.x = clampf((knee_bend - thigh) * 0.85, -0.6, 0.9) * (1.0 - _air * 0.5)
		# Arme: gegengleich zum Bein derselben Seite, Ellbogen leicht gebeugt.
		var idle_breath: float = sin(_idle_time * 1.7) * 0.02 * (1.0 - gait)
		arm.rotation.x = -s * arm_swing * gait - _air * 0.5 + _crouch * 0.25 + idle_breath
		arm.rotation.z = side * (0.05 + 0.03 * gait + _air * 0.25)
		elbow.rotation.x = 0.18 + gait * (0.32 + 0.3 * maxf(-s, 0.0)) + _crouch * 0.4 + _air * 0.4

	# Becken: senkt sich beim Fussaufsatz, kippt leicht seitlich; Oberkörper dreht gegen.
	hips.position.y = 0.93 - gait * 0.045 * swing * swing - _crouch * 0.19 - _air * 0.04
	hips.rotation.z = swing * 0.04 * gait
	hips.rotation.y = swing * 0.07 * gait
	spine.rotation.y = -swing * 0.13 * gait
	spine.rotation.x = -0.07 * gait - _crouch * 0.35 + sin(_idle_time * 1.7) * 0.012 * (1.0 - gait)
	head.rotation.x = 0.05 * gait + _crouch * 0.3
	head.rotation.y = swing * 0.05 * gait


## Für Emotes: Knie/Ellbogen/Becken in eine neutrale Haltung, damit die Arm/Bein-Pivots
## (die player.gd direkt dreht) natürlich aussehen.
func neutral_secondary() -> void:
	for knee: Node3D in [left_knee, right_knee]:
		knee.rotation.x = -0.05
	for ankle: Node3D in [left_ankle, right_ankle]:
		ankle.rotation.x = 0.0
	for elbow: Node3D in [left_elbow, right_elbow]:
		elbow.rotation.x = 0.25
	left_arm_pivot.rotation.z = -0.05
	right_arm_pivot.rotation.z = 0.05
	hips.position.y = 0.93
	hips.rotation = Vector3.ZERO
	spine.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
