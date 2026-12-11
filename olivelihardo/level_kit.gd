extends Node3D
## Werkzeugkasten für das prozedurale Möbelhaus:
## - Alle sichtbaren Quader/Zylinder/Kugeln werden pro Raumabschnitt zu EINEM Mesh
##   zusammengefasst (Vertexfarben + Toon-Shader), damit hunderte Deko-Teile billig bleiben.
## - Jedes begehbare/blockierende Objekt bekommt einen StaticBody3D mit exakt
##   anliegenden CollisionShape3D-Knoten (Quader oder konvexe Keile für Treppen/Rampen).

const WOOD_TEXTURE: Texture2D = preload("res://textures/oak_grain.svg")
const TILE_TEXTURE: Texture2D = preload("res://textures/cream_tile.svg")
const FABRIC_TEXTURE: Texture2D = preload("res://textures/upholstery_weave.svg")

enum Tex { NONE, WOOD, TILE, FABRIC, GLOW }

const TEXTURE_SCALE: Dictionary = {
	Tex.WOOD: 0.55,
	Tex.TILE: 0.5,
	Tex.FABRIC: 0.8,
}
const CHUNK_SIZE_X: float = 16.0
const CHUNK_SIZE_Z: float = 18.0
const CHUNK_SIZE_Y: float = 3.0
const FACE_AXES: Array = [
	[Vector3.RIGHT, Vector3.BACK, Vector3.UP],
	[Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
	[Vector3.UP, Vector3.RIGHT, Vector3.BACK],
	[Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
	[Vector3.BACK, Vector3.RIGHT, Vector3.UP],
	[Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
]


class BatchData:
	var tex: int = 0
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()


var colliders: Array[Dictionary] = []
var _batches: Dictionary = {}
var _materials: Dictionary = {}
var _prop_body: StaticBody3D
var _prop_xf: Transform3D = Transform3D.IDENTITY
var _prop_name: String = ""
var _prop_yaw: float = 0.0
var _world_root: Node3D
## Sperrzonen (Rechtecke x/z + Bodenhöhe): solange `reserve_active`, werden Props/Deko/Gegner,
## deren Ursprung darin liegt, komplett ausgelassen (Platz für die Fallen-Gassen am Kundenweg).
var reserved_zones: Array[Dictionary] = []
var reserve_active: bool = false
var _suppressed: bool = false
var _box_counter: int = 0


func init_kit() -> void:
	_world_root = Node3D.new()
	_world_root.name = "Geometry"
	add_child(_world_root)
	_materials[Tex.NONE] = _make_surface_material(null, 1.0, 0)
	_materials[Tex.WOOD] = _make_surface_material(WOOD_TEXTURE, TEXTURE_SCALE[Tex.WOOD], 1)
	_materials[Tex.TILE] = _make_surface_material(TILE_TEXTURE, TEXTURE_SCALE[Tex.TILE], 2)
	_materials[Tex.FABRIC] = _make_surface_material(FABRIC_TEXTURE, TEXTURE_SCALE[Tex.FABRIC], 3)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	_materials[Tex.GLOW] = glow


## Normales Godot-Material (kein eigener Shader): Farbe kommt aus den Eckpunkten, optional eine
## Textur (Holz, Fliesen, Stoff). surface_kind steuert nur die Rauheit: 0 Lack/Kunststoff,
## 1 Holz, 2 Fliesen (glänzend), 3 Stoff (matt).
func _make_surface_material(texture: Texture2D, texture_scale: float, surface_kind: int) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = [0.55, 0.6, 0.35, 0.9][surface_kind]
	if texture != null:
		material.albedo_texture = texture
		material.uv1_scale = Vector3(texture_scale, texture_scale, 1.0)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


# ---------------------------------------------------------------- Props / Collision

func is_reserved(position: Vector3) -> bool:
	if not reserve_active:
		return false
	for zone: Dictionary in reserved_zones:
		if absf(position.y - (zone["y"] as float)) < 1.0 and (zone["rect"] as Rect2).has_point(Vector2(position.x, position.z)):
			return true
	return false


func begin_prop(prop_name: String, position: Vector3, yaw: float = 0.0) -> StaticBody3D:
	_suppressed = is_reserved(position)
	_prop_body = StaticBody3D.new()
	_prop_body.name = prop_name
	_prop_body.position = position
	_prop_body.rotation.y = yaw
	if not _suppressed:
		_world_root.add_child(_prop_body)
	_prop_xf = Transform3D(Basis(Vector3.UP, yaw), position)
	_prop_name = prop_name
	_prop_yaw = yaw
	return _prop_body


## Wie begin_prop(), aber ohne Körper: nur für rein dekorative Teile (Teppiche, Bilder, Schilder).
func begin_decor(position: Vector3, yaw: float = 0.0) -> void:
	_suppressed = is_reserved(position)
	_prop_body = null
	_prop_xf = Transform3D(Basis(Vector3.UP, yaw), position)
	_prop_name = "Decor"
	_prop_yaw = yaw


func end_prop() -> void:
	if _suppressed and _prop_body != null and _prop_body.get_parent() == null:
		_prop_body.free()
	_suppressed = false
	_prop_body = null
	_prop_xf = Transform3D.IDENTITY
	_prop_name = ""
	_prop_yaw = 0.0


func col_box(local_center: Vector3, size: Vector3) -> void:
	if _suppressed:
		return
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var node: CollisionShape3D = CollisionShape3D.new()
	node.shape = shape
	node.position = local_center
	_prop_body.add_child(node)
	var bounds: AABB = (_prop_xf * Transform3D(Basis.IDENTITY, local_center)) * AABB(-size * 0.5, size)
	colliders.append({"name": _prop_name, "aabb": bounds, "id": _prop_body.get_instance_id()})


func col_cylinder(local_base: Vector3, radius: float, height: float) -> void:
	if _suppressed:
		return
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var node: CollisionShape3D = CollisionShape3D.new()
	node.shape = shape
	node.position = local_base + Vector3(0.0, height * 0.5, 0.0)
	_prop_body.add_child(node)
	var center: Vector3 = _prop_xf * node.position
	colliders.append({
		"name": _prop_name,
		"aabb": AABB(center - Vector3(radius, height * 0.5, radius), Vector3(radius * 2.0, height, radius * 2.0)),
		"id": _prop_body.get_instance_id(),
	})


## Konvexer Keil: Profil als (z, y)-Punkte, entlang X von x0 bis x1 extrudiert.
func col_prism(profile: PackedVector2Array, x0: float, x1: float) -> void:
	if _suppressed:
		return
	var points: PackedVector3Array = PackedVector3Array()
	var low: Vector3 = Vector3(INF, INF, INF)
	var high: Vector3 = Vector3(-INF, -INF, -INF)
	for corner: Vector2 in profile:
		for x: float in [x0, x1]:
			var point: Vector3 = Vector3(x, corner.y, corner.x)
			points.append(point)
			var world_point: Vector3 = _prop_xf * point
			low = low.min(world_point)
			high = high.max(world_point)
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = points
	var node: CollisionShape3D = CollisionShape3D.new()
	node.shape = shape
	_prop_body.add_child(node)
	colliders.append({"name": _prop_name, "aabb": AABB(low, high - low), "id": _prop_body.get_instance_id()})


## Bequemer Einzeiler für ein rein statisches Quader-Objekt (Welt-Koordinaten).
func solid_box(
	prop_name: String,
	center: Vector3,
	size: Vector3,
	color: Color,
	tex: int = Tex.NONE
) -> void:
	begin_prop(prop_name, center)
	col_box(Vector3.ZERO, size)
	add_box(Vector3.ZERO, size, color, tex)
	end_prop()


# ---------------------------------------------------------------- Batched visuals

func add_box(
	center: Vector3,
	size: Vector3,
	color: Color,
	tex: int = Tex.NONE,
	yaw: float = 0.0,
	tilt: Vector3 = Vector3.ZERO
) -> void:
	if _suppressed:
		return
	var local_basis: Basis = Basis.from_euler(Vector3(tilt.x, yaw + tilt.y, tilt.z))
	var xf: Transform3D = _prop_xf * Transform3D(local_basis, center)
	var half: Vector3 = size * 0.5
	# Gegen Z-Fighting: jede Box wird minimal (0–3.75 mm, 16 Stufen) und von Box zu Box verschieden
	# eingerückt. So liegen bündige Flächen verschiedener Teile (z. B. Regalbrett/Pfosten)
	# nie exakt in derselben Ebene. Dünne Teile (Teppiche) werden höchstens um 4 % eingerückt.
	_box_counter += 1
	var level: int = (_box_counter * 7 + int(size.x * 1009.0) + int(size.y * 917.0) + int(size.z * 811.0)) % 16
	var inset: float = minf(float(level) * 0.00025, size[size.min_axis_index()] * 0.04)
	half -= Vector3.ONE * inset
	var batch: BatchData = _batch_for(xf.origin, tex)
	for face: Array in FACE_AXES:
		var normal: Vector3 = face[0]
		var axis_u: Vector3 = face[1]
		var axis_v: Vector3 = face[2]
		var half_n: float = absf(normal.x) * half.x + absf(normal.y) * half.y + absf(normal.z) * half.z
		var half_u: float = absf(axis_u.x) * half.x + absf(axis_u.y) * half.y + absf(axis_u.z) * half.z
		var half_v: float = absf(axis_v.x) * half.x + absf(axis_v.y) * half.y + absf(axis_v.z) * half.z
		var corners: Array[Vector3] = [
			xf * (normal * half_n - axis_u * half_u - axis_v * half_v),
			xf * (normal * half_n + axis_u * half_u - axis_v * half_v),
			xf * (normal * half_n + axis_u * half_u + axis_v * half_v),
			xf * (normal * half_n - axis_u * half_u + axis_v * half_v),
		]
		var world_normal: Vector3 = (xf.basis * normal).normalized()
		_emit_quad(batch, corners, [world_normal, world_normal, world_normal, world_normal], color)


## Zylinder/Kegelstumpf, Mittelpunkt der Grundfläche = base.
func add_cylinder(
	base: Vector3,
	radius_bottom: float,
	radius_top: float,
	height: float,
	color: Color,
	tex: int = Tex.NONE,
	sides: int = 10,
	tilt: Vector3 = Vector3.ZERO
) -> void:
	if _suppressed:
		return
	var xf: Transform3D = _prop_xf * Transform3D(Basis.from_euler(tilt), base)
	var batch: BatchData = _batch_for(xf.origin + Vector3(0.0, height * 0.5, 0.0), tex)
	var slope: float = (radius_bottom - radius_top) / maxf(height, 0.001)
	for side: int in range(sides):
		var angle_a: float = TAU * float(side) / float(sides)
		var angle_b: float = TAU * float(side + 1) / float(sides)
		var dir_a: Vector3 = Vector3(cos(angle_a), 0.0, sin(angle_a))
		var dir_b: Vector3 = Vector3(cos(angle_b), 0.0, sin(angle_b))
		var normal_a: Vector3 = (xf.basis * (dir_a + Vector3.UP * slope)).normalized()
		var normal_b: Vector3 = (xf.basis * (dir_b + Vector3.UP * slope)).normalized()
		var corners: Array[Vector3] = [
			xf * (dir_a * radius_bottom),
			xf * (dir_b * radius_bottom),
			xf * (dir_b * radius_top + Vector3.UP * height),
			xf * (dir_a * radius_top + Vector3.UP * height),
		]
		_emit_quad(batch, corners, [normal_a, normal_b, normal_b, normal_a], color)
		if radius_top > 0.001:
			_emit_triangle(
				batch,
				[xf * Vector3(0.0, height, 0.0), xf * (dir_b * radius_top + Vector3.UP * height), xf * (dir_a * radius_top + Vector3.UP * height)],
				xf.basis * Vector3.UP,
				color
			)
		if radius_bottom > 0.001:
			_emit_triangle(
				batch,
				[xf * Vector3.ZERO, xf * (dir_a * radius_bottom), xf * (dir_b * radius_bottom)],
				xf.basis * Vector3.DOWN,
				color
			)


## Ellipsoid (Pflanzen, Lampenschirme, Kissen-Rundungen).
func add_sphere(
	center: Vector3,
	radii: Vector3,
	color: Color,
	tex: int = Tex.NONE,
	rings: int = 5,
	sides: int = 9
) -> void:
	if _suppressed:
		return
	var xf: Transform3D = _prop_xf * Transform3D(Basis.IDENTITY, center)
	var batch: BatchData = _batch_for(xf.origin, tex)
	for ring: int in range(rings):
		var phi_a: float = PI * float(ring) / float(rings)
		var phi_b: float = PI * float(ring + 1) / float(rings)
		for side: int in range(sides):
			var theta_a: float = TAU * float(side) / float(sides)
			var theta_b: float = TAU * float(side + 1) / float(sides)
			var unit: Array[Vector3] = [
				_sphere_point(phi_a, theta_a),
				_sphere_point(phi_a, theta_b),
				_sphere_point(phi_b, theta_b),
				_sphere_point(phi_b, theta_a),
			]
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for point: Vector3 in unit:
				points.append(xf * (point * radii))
				normals.append((xf.basis * (point / radii)).normalized())
			if ring == 0:
				_emit_triangle(batch, [points[0], points[2], points[3]], normals[3], color, normals)
			elif ring == rings - 1:
				_emit_triangle(batch, [points[0], points[1], points[2]], normals[0], color, normals)
			else:
				_emit_quad(batch, points, normals, color)


func _sphere_point(phi: float, theta: float) -> Vector3:
	return Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))


## Extrudiertes konvexes Profil ((z, y)-Punkte) entlang X; sichtbares Gegenstück zu col_prism().
func add_prism(
	profile: PackedVector2Array,
	x0: float,
	x1: float,
	color: Color,
	tex: int = Tex.NONE
) -> void:
	if _suppressed:
		return
	var count: int = profile.size()
	var center_2d: Vector2 = Vector2.ZERO
	for corner: Vector2 in profile:
		center_2d += corner
	center_2d /= float(count)
	var center: Vector3 = _prop_xf * Vector3((x0 + x1) * 0.5, center_2d.y, center_2d.x)
	var batch: BatchData = _batch_for(center, tex)
	var inside: Vector3 = Vector3((x0 + x1) * 0.5, center_2d.y, center_2d.x)
	for index: int in range(count):
		var current: Vector2 = profile[index]
		var following: Vector2 = profile[(index + 1) % count]
		var edge_mid: Vector3 = Vector3((x0 + x1) * 0.5, (current.y + following.y) * 0.5, (current.x + following.x) * 0.5)
		var outward: Vector3 = (_prop_xf.basis * (edge_mid - inside))
		var edge_normal_2d: Vector2 = Vector2(following.y - current.y, -(following.x - current.x)).normalized()
		var edge_normal: Vector3 = _prop_xf.basis * Vector3(0.0, edge_normal_2d.y, edge_normal_2d.x)
		if edge_normal.dot(outward) < 0.0:
			edge_normal = -edge_normal
		var corners: Array[Vector3] = [
			_prop_xf * Vector3(x0, current.y, current.x),
			_prop_xf * Vector3(x1, current.y, current.x),
			_prop_xf * Vector3(x1, following.y, following.x),
			_prop_xf * Vector3(x0, following.y, following.x),
		]
		_emit_quad(batch, corners, [edge_normal, edge_normal, edge_normal, edge_normal], color)
	for cap: int in range(2):
		var x: float = x0 if cap == 0 else x1
		var cap_normal: Vector3 = _prop_xf.basis * (Vector3.LEFT if cap == 0 else Vector3.RIGHT)
		for index: int in range(1, count - 1):
			var points: Array[Vector3] = [
				_prop_xf * Vector3(x, profile[0].y, profile[0].x),
				_prop_xf * Vector3(x, profile[index].y, profile[index].x),
				_prop_xf * Vector3(x, profile[index + 1].y, profile[index + 1].x),
			]
			_emit_triangle(batch, points, cap_normal, color)


func _batch_for(world_position: Vector3, tex: int) -> BatchData:
	var key: String = "%d_%d_%d_%d" % [
		floori(world_position.x / CHUNK_SIZE_X),
		floori(world_position.y / CHUNK_SIZE_Y),
		floori(world_position.z / CHUNK_SIZE_Z),
		tex,
	]
	if not _batches.has(key):
		var created: BatchData = BatchData.new()
		created.tex = tex
		_batches[key] = created
	return _batches[key] as BatchData


func _uv_for(point: Vector3, normal: Vector3) -> Vector2:
	if absf(normal.y) > 0.6:
		return Vector2(point.x, point.z)
	if absf(normal.x) > absf(normal.z):
		return Vector2(point.z, -point.y)
	return Vector2(point.x, -point.y)


func _emit_quad(batch: BatchData, points: Array[Vector3], normals: Array[Vector3], color: Color) -> void:
	var average: Vector3 = (normals[0] + normals[1] + normals[2] + normals[3]).normalized()
	var start: int = batch.vertices.size()
	for corner: int in range(4):
		batch.vertices.append(points[corner])
		batch.normals.append(normals[corner])
		batch.colors.append(color)
		batch.uvs.append(_uv_for(points[corner], average))
	# Godot: Vorderseiten haben im Uhrzeigersinn angeordnete Dreiecke.
	var winding: Vector3 = (points[2] - points[0]).cross(points[1] - points[0])
	if winding.dot(average) >= 0.0:
		batch.indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
	else:
		batch.indices.append_array(PackedInt32Array([start, start + 2, start + 1, start, start + 3, start + 2]))


func _emit_triangle(
	batch: BatchData,
	points: Array[Vector3],
	normal: Vector3,
	color: Color,
	vertex_normals: Array[Vector3] = []
) -> void:
	var flat_normal: Vector3 = normal.normalized()
	var start: int = batch.vertices.size()
	for corner: int in range(3):
		batch.vertices.append(points[corner])
		var vertex_normal: Vector3 = flat_normal
		if vertex_normals.size() > corner:
			vertex_normal = vertex_normals[corner]
		batch.normals.append(vertex_normal)
		batch.colors.append(color)
		batch.uvs.append(_uv_for(points[corner], flat_normal))
	var winding: Vector3 = (points[2] - points[0]).cross(points[1] - points[0])
	if winding.dot(flat_normal) >= 0.0:
		batch.indices.append_array(PackedInt32Array([start, start + 1, start + 2]))
	else:
		batch.indices.append_array(PackedInt32Array([start, start + 2, start + 1]))


func flush_batches() -> void:
	for key: String in _batches.keys():
		var batch: BatchData = _batches[key] as BatchData
		if batch.indices.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = batch.vertices
		arrays[Mesh.ARRAY_NORMAL] = batch.normals
		arrays[Mesh.ARRAY_COLOR] = batch.colors
		arrays[Mesh.ARRAY_TEX_UV] = batch.uvs
		arrays[Mesh.ARRAY_INDEX] = batch.indices
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = "Batch_%s" % key
		instance.mesh = mesh
		instance.material_override = _materials[batch.tex] as Material
		if batch.tex == Tex.GLOW:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_root.add_child(instance)
	_batches.clear()


# ---------------------------------------------------------------- Signs, lights

func add_label(
	text: String,
	local_position: Vector3,
	yaw: float,
	pixel_size: float,
	color: Color,
	outline_color: Color = Color(0.05, 0.05, 0.05, 1.0),
	font_size: int = 48,
	pitch: float = 0.0,
	max_width: float = 0.0
) -> Label3D:
	if _suppressed:
		return null
	if max_width > 0.0:
		# Shrink the text so it never spills over the board it sits on.
		var text_width: float = ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if text_width > 0.0:
			pixel_size = minf(pixel_size, max_width / text_width)
	var label: Label3D = Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	label.outline_modulate = outline_color
	label.outline_size = maxi(font_size / 6, 4)
	label.double_sided = false
	label.shaded = false
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.position = _prop_xf * local_position
	label.rotation = Vector3(pitch, yaw + _prop_yaw, 0.0)
	_world_root.add_child(label)
	return label


func add_omni(local_position: Vector3, color: Color, light_range: float, energy: float) -> void:
	if _suppressed:
		return
	var light: OmniLight3D = OmniLight3D.new()
	light.position = _prop_xf * local_position
	light.light_color = color
	light.omni_range = light_range
	light.light_energy = energy
	light.shadow_enabled = false
	_world_root.add_child(light)


func add_texture_panel(
	texture: Texture2D,
	local_position: Vector3,
	yaw: float,
	size: Vector2,
	tint: Color = Color.WHITE
) -> void:
	if _suppressed:
		return
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = tint
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = quad
	instance.material_override = material
	instance.position = _prop_xf * local_position
	instance.rotation.y = yaw + _prop_yaw
	_world_root.add_child(instance)


func world_footprints() -> Array[Dictionary]:
	return colliders
