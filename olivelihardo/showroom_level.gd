extends "res://level_templates.gd"
## Das Möbelhaus: fünf Terrassen (0/2/4/6/8 m) in einer 64 x 105 m grossen Halle mit hohen Aussenwänden.
## Treppen und Rampen verbinden die Ebenen, hohe Lagerregale bilden ein Zickzack-Labyrinth, dazwischen
## stehen thematische Möbelwelten. Gegner tarnen sich als Ausstellungsstücke.

signal navigation_ready

const CHECKPOINT_SCRIPT: Script = preload("res://checkpoint.gd")
const EXIT_SCRIPT: Script = preload("res://exit_zone.gd")
const WELCOME_TEXTURE: Texture2D = preload("res://textures/store_welcome.svg")
const SALE_TEXTURE: Texture2D = preload("res://textures/store_sale.svg")

const ENEMY_SCENES: Dictionary = {
	&"chair": "res://chasing_chair.tscn",
	&"armchair": "res://flying_armchair.tscn",
	&"sofa": "res://expanding_sofa.tscn",
	&"stool": "res://spinning_stool.tscn",
	&"folding": "res://folding_trap_chair.tscn",
	&"mortar": "res://cushion_mortar_sofa.tscn",
	&"recliner": "res://teleporting_recliner.tscn",
	&"wardrobe": "res://toppling_wardrobe.tscn",
	&"drawers": "res://drawer_cabinet.tscn",
	&"lamp": "res://pendant_lamp.tscn",
	&"trolley": "res://rolling_trolley.tscn",
	&"books": "res://book_barrage.tscn",
}

const HALF_WIDTH: float = 32.0
const SOUTH_EDGE: float = 20.0
const NORTH_EDGE: float = -84.0
const WALL_THICKNESS: float = 1.0
const WALL_TOP: float = 16.0
const SLAB_BOTTOM: float = -2.0
const BARRIER_Z: float = 12.9
const SHELF_HEIGHT: float = 3.4
const CONNECTION_X: float = 27.5
const CONNECTION_WIDTH: float = 5.0
const STEP_RISE_TARGET: float = 0.2
const EXIT_X: float = 26.0
const DOOR_WIDTH: float = 3.4

## y = Bodenhöhe, south/north = Z-Grenzen, link = Verbindung zum nächsten Band.
const BANDS: Array[Dictionary] = [
	{"name": "Wohnen", "y": 0.0, "south": 20.0, "north": -12.0, "color": Color(0.2, 0.5, 0.5), "tex": 2,
		"tint": Color(0.86, 0.8, 0.7), "subtitle": "Ebene 1 - Sofas, Sessel & Lampen"},
	{"name": "Küche & Essen", "y": 2.0, "south": -12.0, "north": -30.0, "color": Color(0.93, 0.72, 0.22), "tex": 2,
		"tint": Color(0.72, 0.84, 0.84), "subtitle": "Ebene 2 - Kochen, Essen, Geniessen"},
	{"name": "Schlafen", "y": 4.0, "south": -30.0, "north": -48.0, "color": Color(0.5, 0.3, 0.46), "tex": 1,
		"tint": Color(0.9, 0.82, 0.75), "subtitle": "Ebene 3 - Betten, Schränke & Ruhe"},
	{"name": "Büro & Kinder", "y": 6.0, "south": -48.0, "north": -66.0, "color": Color(0.89, 0.4, 0.28), "tex": 2,
		"tint": Color(0.68, 0.76, 0.9), "subtitle": "Ebene 4 - Arbeiten & Spielen"},
	{"name": "Lager & Kasse", "y": 8.0, "south": -66.0, "north": -84.0, "color": Color(0.15, 0.27, 0.46), "tex": 0,
		"tint": Color(0.5, 0.5, 0.52), "subtitle": "Ebene 5 - Selbstbedienung & Notausgang"},
]

## Verbindungen nach oben: [Band, Foot-Z, Top-Z, ist_Treppe, X-Mitte]
const LINKS: Array[Dictionary] = [
	{"from": 0, "foot": -8.0, "top": -12.0, "stairs": true, "x": 27.5},
	{"from": 1, "foot": -20.0, "top": -30.0, "stairs": false, "x": -27.5},
	{"from": 2, "foot": -44.0, "top": -48.0, "stairs": true, "x": 27.5},
	{"from": 3, "foot": -56.0, "top": -66.0, "stairs": false, "x": -27.5},
]

## Lagerregal-Trennwände: [Band, X, Z-Anfang, Z-Ende]. Die Lücken wechseln Nord/Süd (Zickzack-Weg).
const DIVIDERS: Array[Dictionary] = [
	{"band": 0, "x": -16.0, "a": -12.0, "b": 1.5},
	{"band": 0, "x": 0.0, "a": 12.5, "b": -1.5},
	{"band": 0, "x": 16.0, "a": -12.0, "b": 1.5},
	{"band": 1, "x": 16.0, "a": -30.0, "b": -19.0},
	{"band": 1, "x": 0.0, "a": -12.3, "b": -23.0},
	{"band": 1, "x": -16.0, "a": -30.0, "b": -19.0},
	{"band": 2, "x": -16.0, "a": -30.3, "b": -41.0},
	{"band": 2, "x": 0.0, "a": -48.0, "b": -37.0},
	{"band": 2, "x": 16.0, "a": -30.3, "b": -41.0},
	{"band": 3, "x": 16.0, "a": -66.0, "b": -55.0},
	{"band": 3, "x": 0.0, "a": -48.3, "b": -59.0},
	{"band": 3, "x": -16.0, "a": -66.0, "b": -55.0},
	{"band": 4, "x": -16.0, "a": -66.3, "b": -77.0},
	{"band": 4, "x": 0.0, "a": -84.0, "b": -73.0},
	{"band": 4, "x": 16.0, "a": -66.3, "b": -77.0},
]

## Der Kundenweg als Polylinie (x, z) je Ebene; Treppen/Rampen liegen dazwischen.
## Jede Ebene hat eine eigene, unregelmässige Form (Haken, S-Kurven, Schleifen) und führt durch
## ALLE vier Räume. Raumwechsel nur an den Lücken der Regalwände. Parallele Wegstücke liegen
## mindestens 5 m auseinander, damit die Möbelwände dazwischen Platz haben.
const ROUTES: Array = [
	# Ebene 1 (Wohnen, W -> O): Start am Ladeneingang vorne in Raum A, lange Schleife durch A,
	# Haken durch B, S-Kurve durch C, Schleife durch D zur Treppe.
	[Vector2(-29.0, 10.5), Vector2(-29.0, -9.0), Vector2(-21.5, -9.0), Vector2(-21.5, 7.0), Vector2(-4.0, 7.0),
		Vector2(-4.0, 0.0), Vector2(-11.0, 0.0), Vector2(-11.0, -7.0), Vector2(12.0, -7.0), Vector2(12.0, -1.0),
		Vector2(5.0, -1.0), Vector2(5.0, 7.0), Vector2(28.0, 7.0), Vector2(28.0, 0.0), Vector2(21.0, 0.0),
		Vector2(21.0, -6.0), Vector2(27.5, -6.0), Vector2(27.5, -8.0)],
	# Ebene 2 (Küche, O -> W): Schleife durch D, Zickzack durch C und B, gerade durch A zur Rampe.
	[Vector2(27.5, -12.0), Vector2(27.5, -26.5), Vector2(20.5, -26.5), Vector2(20.5, -15.5), Vector2(10.0, -15.5),
		Vector2(10.0, -21.0), Vector2(4.0, -21.0), Vector2(4.0, -26.5), Vector2(-12.0, -26.5), Vector2(-12.0, -21.0),
		Vector2(-5.0, -21.0), Vector2(-5.0, -15.5), Vector2(-27.5, -15.5), Vector2(-27.5, -20.0)],
	# Ebene 3 (Schlafen, W -> O): Haken in A, Schleife in B, S-Kurve in C, Bogen durch D zur Treppe.
	[Vector2(-27.5, -30.0), Vector2(-27.5, -37.0), Vector2(-21.0, -37.0), Vector2(-21.0, -44.5), Vector2(-4.0, -44.5),
		Vector2(-4.0, -38.5), Vector2(-11.0, -38.5), Vector2(-11.0, -33.5), Vector2(11.0, -33.5), Vector2(11.0, -39.0),
		Vector2(4.0, -39.0), Vector2(4.0, -44.5), Vector2(20.0, -44.5), Vector2(20.0, -35.0), Vector2(27.5, -35.0),
		Vector2(27.5, -44.0)],
	# Ebene 4 (Büro & Kinder, O -> W): Schleife in D, Treppenstufen-Zickzack durch C und B.
	[Vector2(27.5, -48.0), Vector2(27.5, -62.5), Vector2(20.5, -62.5), Vector2(20.5, -51.5), Vector2(11.0, -51.5),
		Vector2(11.0, -57.0), Vector2(5.0, -57.0), Vector2(5.0, -62.5), Vector2(-6.0, -62.5), Vector2(-6.0, -57.0),
		Vector2(-12.0, -57.0), Vector2(-12.0, -51.5), Vector2(-27.5, -51.5), Vector2(-27.5, -56.0)],
	# Ebene 5 (Lager & Kasse, W -> O): Haken in A, Schleife in B, S-Kurve in C, Bogen zum Notausgang.
	[Vector2(-27.5, -66.0), Vector2(-27.5, -74.0), Vector2(-21.0, -74.0), Vector2(-21.0, -80.5), Vector2(-3.0, -80.5),
		Vector2(-3.0, -74.5), Vector2(-10.0, -74.5), Vector2(-10.0, -69.5), Vector2(11.0, -69.5), Vector2(11.0, -75.0),
		Vector2(4.0, -75.0), Vector2(4.0, -80.5), Vector2(20.0, -80.5), Vector2(20.0, -71.0), Vector2(26.0, -71.0),
		Vector2(26.0, -86.0)],
]

## Checkpoints: [Name, Band, x, z] – an Wegknicken, nie in einer Fallen-Gasse.
const CHECKPOINTS: Array[Dictionary] = [
	{"name": "Eingang", "band": 0, "x": -29.0, "z": 10.5},
	{"name": "Wohnzimmer", "band": 0, "x": -4.0, "z": 7.0},
	{"name": "Leseecke", "band": 0, "x": 12.0, "z": -7.0},
	{"name": "Sofalandschaft", "band": 0, "x": 28.0, "z": 7.0},
	{"name": "Küchenetage", "band": 1, "x": 27.5, "z": -14.0},
	{"name": "Küchenstudio", "band": 1, "x": 10.0, "z": -15.5},
	{"name": "Esszimmer", "band": 1, "x": -12.0, "z": -26.5},
	{"name": "Schlafetage", "band": 2, "x": -27.5, "z": -32.0},
	{"name": "Gästezimmer", "band": 2, "x": -4.0, "z": -44.5},
	{"name": "Schlafzimmer", "band": 2, "x": 11.0, "z": -33.5},
	{"name": "Büroetage", "band": 3, "x": 27.5, "z": -50.0},
	{"name": "Grossraumbüro", "band": 3, "x": 11.0, "z": -51.5},
	{"name": "Kinderwelt", "band": 3, "x": -6.0, "z": -62.5},
	{"name": "Lagerhalle", "band": 4, "x": -27.5, "z": -68.0},
	{"name": "Bistro", "band": 4, "x": -3.0, "z": -80.5},
	{"name": "Kassenzone", "band": 4, "x": 11.0, "z": -69.5},
	{"name": "Notausgang", "band": 4, "x": 26.0, "z": -76.0},
]

var route_points: Array[Vector3] = []
var enemy_nodes: Array[Node3D] = []
var nav_region: NavigationRegion3D
var nav_ready: bool = false


func _ready() -> void:
	rng.seed = 20241104
	init_kit()
	occlusion_enabled = true
	_build_slabs()
	_build_outer_walls()
	_build_connections()
	_build_edge_railings()
	_build_dividers()
	_build_wall_decor()
	_build_trap_stations()
	# Raum-Deko, die in einer Fallen-Gasse landen würde, wird ausgelassen.
	reserve_active = true
	_dress_wohnen()
	_dress_kueche()
	_dress_schlafen()
	_dress_buero()
	_dress_lager()
	_dress_outer_walls()
	_scatter_filler()
	reserve_active = false
	_build_gate_and_exit()
	_build_route_markings()
	_build_checkpoints()
	flush_batches()
	_bake_navigation()
	_spawn_enemies()


## Hohe Möbel und Schilder zwischen Kamera und Spieler werden durchsichtig (level_kit.gd).
func _process(delta: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	var camera: Camera3D = get_viewport().get_camera_3d()
	if player != null and camera != null:
		update_occluders(delta, player.global_position, camera.global_position)


func _physics_process(_delta: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.global_position.y < -4.0 and player.has_method("take_damage"):
		player.call("take_damage", 1)


# ---------------------------------------------------------------- Struktur

## Bodenhöhe der Ebene, auf der `origin` steht (für die Durchsicht hoher Möbel/Schilder).
func _occluder_floor(origin: Vector3) -> float:
	for band: int in range(BANDS.size()):
		if origin.z <= (BANDS[band]["south"] as float) and origin.z > (BANDS[band]["north"] as float):
			return minf(band_y(band), origin.y)
	return origin.y


func band_y(band: int) -> float:
	return BANDS[band]["y"] as float


func _band_color(band: int) -> Color:
	return BANDS[band]["color"] as Color


func _build_slabs() -> void:
	for index: int in range(BANDS.size()):
		var band: Dictionary = BANDS[index]
		var top: float = band["y"]
		var south: float = band["south"]
		var north: float = band["north"]
		var depth: float = south - north
		var height: float = top - SLAB_BOTTOM
		var center: Vector3 = Vector3(0.0, SLAB_BOTTOM + height * 0.5, (south + north) * 0.5)
		begin_prop("Floor_%s" % band["name"], center)
		col_box(Vector3.ZERO, Vector3(HALF_WIDTH * 2.0, height, depth))
		add_box(Vector3.ZERO, Vector3(HALF_WIDTH * 2.0, height, depth), band["tint"] as Color, band["tex"] as int)
		end_prop()
		# Terrassenkante: farbiger Streifen an der sichtbaren Stirnseite der Stufe (ausser an den Zugängen).
		if index > 0:
			for segment: Vector2 in _edge_segments(index):
				var trim_width: float = segment.y - segment.x
				add_box(
					Vector3((segment.x + segment.y) * 0.5, top - 0.2, south + 0.05),
					Vector3(trim_width, 0.4, 0.12),
					_band_color(index)
				)
				add_box(
					Vector3((segment.x + segment.y) * 0.5, top - 0.55, south + 0.04),
					Vector3(trim_width, 0.08, 0.1),
					C_WHITE
				)
	# Pflanzkasten-Absperrung gegen den Südrand (Kamera-Rand: dahinter nur niedrige Deko).
	begin_prop("SouthBarrier", Vector3(0.0, 0.0, BARRIER_Z))
	col_box(Vector3(0.0, 0.55, 0.0), Vector3(HALF_WIDTH * 2.0, 1.1, 0.8))
	end_prop()
	var cursor: float = -HALF_WIDTH + 1.5
	while cursor < HALF_WIDTH - 1.0:
		add_box(Vector3(cursor, 0.4, BARRIER_Z), Vector3(2.6, 0.8, 0.8), C_WOOD, Tex.WOOD)
		add_box(Vector3(cursor, 0.82, BARRIER_Z), Vector3(2.4, 0.06, 0.64), Color(0.28, 0.2, 0.14))
		add_sphere(Vector3(cursor - 0.5, 1.0, BARRIER_Z), Vector3(0.6, 0.32, 0.4), C_LEAF, Tex.NONE, 3, 7)
		add_sphere(Vector3(cursor + 0.6, 1.0, BARRIER_Z), Vector3(0.5, 0.3, 0.38), C_LEAF_LIGHT, Tex.NONE, 3, 7)
		cursor += 2.7
	# Wareneingang hinter der Absperrung: nur niedrige Deko, rein optisch + Kollision.
	for pile_index: int in range(7):
		var pile_x: float = -27.0 + pile_index * 9.2 + rng.randf_range(-1.0, 1.0)
		prop_box_pile(Vector3(pile_x, 0.0, rng.randf_range(15.0, 18.0)), rng.randf_range(-0.3, 0.3), 3, 2)
	for pallet_index: int in range(5):
		prop_pallet(Vector3(-24.0 + pallet_index * 12.0, 0.0, 15.0 + rng.randf_range(0.0, 3.0)), rng.randf_range(-0.4, 0.4), 0.5)
	for cart_index: int in range(4):
		prop_cart(Vector3(-28.0 + cart_index * 18.0, 0.0, 14.2), rng.randf_range(-0.2, 0.2))


func _edge_segments(band: int) -> Array[Vector2]:
	## X-Abschnitte der Südkante eines Bandes, ohne den Zugang der Verbindung darunter.
	var link: Dictionary = LINKS[band - 1]
	var gap_start: float = (link["x"] as float) - CONNECTION_WIDTH * 0.5 - 0.3
	var gap_end: float = (link["x"] as float) + CONNECTION_WIDTH * 0.5 + 0.3
	var segments: Array[Vector2] = []
	if gap_start > -HALF_WIDTH:
		segments.append(Vector2(-HALF_WIDTH, gap_start))
	if gap_end < HALF_WIDTH:
		segments.append(Vector2(gap_end, HALF_WIDTH))
	return segments


func _build_outer_walls() -> void:
	var wall_height: float = WALL_TOP - SLAB_BOTTOM
	var wall_center_y: float = SLAB_BOTTOM + wall_height * 0.5
	var long_depth: float = SOUTH_EDGE + 1.0 - (NORTH_EDGE - 1.0)
	var mid_z: float = (SOUTH_EDGE + 1.0 + NORTH_EDGE - 1.0) * 0.5
	solid_box("WestWall", Vector3(-HALF_WIDTH - WALL_THICKNESS * 0.5, wall_center_y, mid_z), Vector3(WALL_THICKNESS, wall_height, long_depth), C_WALL)
	solid_box("EastWall", Vector3(HALF_WIDTH + WALL_THICKNESS * 0.5, wall_center_y, mid_z), Vector3(WALL_THICKNESS, wall_height, long_depth), C_WALL)
	solid_box("SouthWall", Vector3(0.0, wall_center_y, SOUTH_EDGE + WALL_THICKNESS * 0.5), Vector3(HALF_WIDTH * 2.0 + WALL_THICKNESS * 2.0, wall_height, WALL_THICKNESS), C_WALL)
	# Nordwand mit Notausgang-Öffnung.
	var wall_z: float = NORTH_EDGE - WALL_THICKNESS * 0.5
	var door_left: float = EXIT_X - DOOR_WIDTH * 0.5
	var door_right: float = EXIT_X + DOOR_WIDTH * 0.5
	var left_width: float = door_left - (-HALF_WIDTH - WALL_THICKNESS)
	solid_box("NorthWallWest", Vector3((-HALF_WIDTH - WALL_THICKNESS + door_left) * 0.5, wall_center_y, wall_z), Vector3(left_width, wall_height, WALL_THICKNESS), C_WALL)
	var right_width: float = (HALF_WIDTH + WALL_THICKNESS) - door_right
	solid_box("NorthWallEast", Vector3((door_right + HALF_WIDTH + WALL_THICKNESS) * 0.5, wall_center_y, wall_z), Vector3(right_width, wall_height, WALL_THICKNESS), C_WALL)
	var door_top: float = band_y(4) + 2.8
	solid_box("NorthWallLintel", Vector3(EXIT_X, (door_top + WALL_TOP) * 0.5, wall_z), Vector3(DOOR_WIDTH, WALL_TOP - door_top, WALL_THICKNESS), C_WALL)
	# Wandverkleidung: Holzsockel + farbiger Streifen je Ebene an Ost-, West-, Süd- und Nordwand.
	for index: int in range(BANDS.size()):
		var band: Dictionary = BANDS[index]
		var floor_y: float = band["y"]
		var z_a: float = band["south"] if index > 0 else SOUTH_EDGE
		var z_b: float = band["north"] if index < BANDS.size() - 1 else NORTH_EDGE
		var z_mid: float = (z_a + z_b) * 0.5
		var z_len: float = z_a - z_b
		for side: float in [-1.0, 1.0]:
			var face_x: float = side * (HALF_WIDTH - 0.04)
			add_box(Vector3(face_x, floor_y + 0.6, z_mid), Vector3(0.1, 1.2, z_len), C_WOOD, Tex.WOOD)
			add_box(Vector3(face_x, floor_y + 3.2, z_mid), Vector3(0.1, 0.45, z_len), band["color"] as Color)
			add_box(Vector3(face_x, floor_y + 1.25, z_mid), Vector3(0.14, 0.08, z_len), C_WHITE)
	add_box(Vector3(0.0, 0.6, SOUTH_EDGE - 0.04), Vector3(HALF_WIDTH * 2.0, 1.2, 0.1), C_WOOD, Tex.WOOD)
	add_box(Vector3(0.0, 3.2, SOUTH_EDGE - 0.04), Vector3(HALF_WIDTH * 2.0, 0.45, 0.1), _band_color(0))
	var north_floor: float = band_y(4)
	add_box(Vector3((-HALF_WIDTH + door_left) * 0.5, north_floor + 0.6, NORTH_EDGE + 0.04), Vector3(door_left + HALF_WIDTH, 1.2, 0.1), C_WOOD, Tex.WOOD)
	add_box(Vector3((door_right + HALF_WIDTH) * 0.5, north_floor + 0.6, NORTH_EDGE + 0.04), Vector3(HALF_WIDTH - door_right, 1.2, 0.1), C_WOOD, Tex.WOOD)
	add_box(Vector3((-HALF_WIDTH + door_left) * 0.5, north_floor + 3.2, NORTH_EDGE + 0.04), Vector3(door_left + HALF_WIDTH, 0.45, 0.1), _band_color(4))
	add_box(Vector3((door_right + HALF_WIDTH) * 0.5, north_floor + 3.2, NORTH_EDGE + 0.04), Vector3(HALF_WIDTH - door_right, 0.45, 0.1), _band_color(4))


func _build_connections() -> void:
	for link: Dictionary in LINKS:
		var from_band: int = link["from"]
		var y_foot: float = band_y(from_band)
		var y_top: float = band_y(from_band + 1)
		var x_center: float = link["x"]
		var foot: float = link["foot"]
		var top: float = link["top"]
		if link["stairs"] as bool:
			_build_slope("Stairs_%d" % from_band, x_center, foot, top, y_foot, y_top, 10)
		else:
			_build_slope("Ramp_%d" % from_band, x_center, foot, top, y_foot, y_top, 0)


## Treppe (steps > 0) oder Rampe (steps == 0): ein glatter konvexer Kollisionskeil unter der
## Nasenlinie der Stufen -> kein Hängenbleiben, die Stufen sind rein optisch.
func _build_slope(
	prop_name: String,
	x_center: float,
	z_foot: float,
	z_top: float,
	y_foot: float,
	y_top: float,
	steps: int
) -> void:
	var x0: float = x_center - CONNECTION_WIDTH * 0.5
	var x1: float = x_center + CONNECTION_WIDTH * 0.5
	begin_prop(prop_name, Vector3.ZERO)
	var wedge: PackedVector2Array = PackedVector2Array([
		Vector2(z_foot, y_foot), Vector2(z_top, y_top), Vector2(z_top, y_foot - 0.6), Vector2(z_foot, y_foot - 0.6),
	])
	col_prism(wedge, x0, x1)
	if steps > 0:
		var dz: float = (z_top - z_foot) / float(steps)
		var rise: float = (y_top - y_foot) / float(steps)
		for step: int in range(steps):
			var tread_top: float = y_foot + (float(step) + 0.5) * rise
			var z_a: float = z_foot + dz * float(step)
			var z_b: float = z_a + dz
			var base: float = y_foot - 0.1
			add_box(
				Vector3(x_center, (tread_top + base) * 0.5, (z_a + z_b) * 0.5),
				Vector3(CONNECTION_WIDTH, tread_top - base, absf(dz)),
				C_WOOD_LIGHT,
				Tex.WOOD
			)
			add_box(
				Vector3(x_center, tread_top + 0.01, z_a - signf(dz) * 0.0 + dz * 0.05),
				Vector3(CONNECTION_WIDTH, 0.03, 0.07),
				C_MUSTARD
			)
	else:
		add_prism(
			PackedVector2Array([
				Vector2(z_foot, y_foot), Vector2(z_top, y_top), Vector2(z_top, y_foot - 0.1), Vector2(z_foot, y_foot - 0.1),
			]),
			x0, x1, C_WOOD_LIGHT, Tex.WOOD
		)
		var slope_tilt: float = atan2(y_top - y_foot, z_foot - z_top)
		var run_length: float = absf(z_top - z_foot)
		var strip_count: int = int(run_length / 1.6)
		for strip: int in range(strip_count):
			var t: float = (float(strip) + 0.5) / float(strip_count)
			var strip_z: float = lerpf(z_foot, z_top, t)
			var strip_y: float = lerpf(y_foot, y_top, t) + 0.02
			add_box(Vector3(x_center, strip_y, strip_z), Vector3(CONNECTION_WIDTH - 0.5, 0.025, 0.14), C_MUSTARD, Tex.NONE, 0.0, Vector3(slope_tilt, 0.0, 0.0))
	# Seitenwangen mit Handlauf: ebenfalls exakte Keile.
	for side: float in [-1.0, 1.0]:
		var wall_x0: float = x0 - 0.3 if side < 0.0 else x1
		var wall_x1: float = x0 if side < 0.0 else x1 + 0.3
		var cheek: PackedVector2Array = PackedVector2Array([
			Vector2(z_foot, y_foot - 0.1), Vector2(z_foot, y_foot + 1.0), Vector2(z_top, y_top + 1.0), Vector2(z_top, y_foot - 0.1),
		])
		col_prism(cheek, wall_x0, wall_x1)
		add_prism(cheek, wall_x0, wall_x1, C_WHITE)
		var handrail: PackedVector2Array = PackedVector2Array([
			Vector2(z_foot, y_foot + 1.0), Vector2(z_foot, y_foot + 1.08), Vector2(z_top, y_top + 1.08), Vector2(z_top, y_top + 1.0),
		])
		add_prism(handrail, wall_x0 - 0.04, wall_x1 + 0.04, C_MUSTARD)
	end_prop()


func _build_edge_railings() -> void:
	## Geländer an der Südkante jeder Terrasse (ausser am Zugang), damit niemand hinunterfällt.
	for index: int in range(1, BANDS.size()):
		var south: float = (BANDS[index]["south"] as float) - 0.15
		var top: float = band_y(index)
		for segment: Vector2 in _edge_segments(index):
			var length: float = segment.y - segment.x
			begin_prop("Railing_%d" % index, Vector3((segment.x + segment.y) * 0.5, top, south))
			col_box(Vector3(0.0, 0.5, 0.0), Vector3(length, 1.0, 0.1))
			add_box(Vector3(0.0, 1.0, 0.0), Vector3(length, 0.07, 0.12), C_WOOD_DARK)
			add_box(Vector3(0.0, 0.65, 0.0), Vector3(length, 0.04, 0.05), C_METAL)
			add_box(Vector3(0.0, 0.3, 0.0), Vector3(length, 0.04, 0.05), C_METAL)
			var post_count: int = int(length / 1.5) + 1
			for post: int in range(post_count):
				var post_x: float = -length * 0.5 + length * float(post) / float(maxi(post_count - 1, 1))
				add_box(Vector3(post_x, 0.5, 0.0), Vector3(0.07, 1.0, 0.07), C_WOOD_DARK)
			end_prop()


func _build_dividers() -> void:
	for divider: Dictionary in DIVIDERS:
		var band: int = divider["band"]
		var x: float = divider["x"]
		var z_a: float = divider["a"]
		var z_b: float = divider["b"]
		var z_mid: float = (z_a + z_b) * 0.5
		var length: float = absf(z_a - z_b)
		var floor_y: float = band_y(band)
		var style: int = [3, 3, 2, 1, 0][band]
		if band == 4:
			prop_pallet_rack(Vector3(x, floor_y, z_mid), PI * 0.5, length, 4.2)
		else:
			prop_shelf_run(Vector3(x - 0.25, floor_y, z_mid), PI * 0.5, length, SHELF_HEIGHT, style, 0.5)
			prop_shelf_run(Vector3(x + 0.25, floor_y, z_mid), -PI * 0.5, length, SHELF_HEIGHT, (style + 1) % 4, 0.5)
		# Farbige Endstütze mit Abteilungsschild am freien Ende der Trennwand.
		var free_end: float = z_b
		var cap_dir: float = signf(z_b - z_a)
		solid_box("DividerCap", Vector3(x, floor_y + SHELF_HEIGHT * 0.5, free_end + cap_dir * 0.35), Vector3(1.2, SHELF_HEIGHT, 0.7), _band_color(band))
		_add_divider_sign(band, x, floor_y, free_end + cap_dir * 0.75)


func _add_divider_sign(band: int, x: float, floor_y: float, z: float) -> void:
	## Pfeil-Schild an der Stirnseite der Trennwand (zeigt zum Durchgang).
	var title: String = "▶ %s" % (BANDS[band]["name"] as String)
	begin_decor(Vector3(x, floor_y + SHELF_HEIGHT + 0.4, z), 0.0)
	add_box(Vector3.ZERO, Vector3(2.0, 0.7, 0.08), _band_color(band).darkened(0.1))
	add_label(title, Vector3(0.0, 0.0, -0.06), PI, 0.006, C_WHITE, C_CHARCOAL, 70, 0.0, 1.8)
	add_label(title, Vector3(0.0, 0.0, 0.06), 0.0, 0.006, C_WHITE, C_CHARCOAL, 70, 0.0, 1.8)
	end_prop()


func _build_wall_decor() -> void:
	# Fenster, Poster und Banner an den Aussenwänden.
	for index: int in range(BANDS.size()):
		var band: Dictionary = BANDS[index]
		var floor_y: float = band["y"]
		var z_a: float = band["south"] if index > 0 else 12.0
		var z_b: float = band["north"] if index < BANDS.size() - 1 else NORTH_EDGE
		var count: int = int(absf(z_a - z_b) / 9.0)
		for window_index: int in range(count):
			var z: float = z_a - (float(window_index) + 0.5) * (z_a - z_b) / float(count)
			prop_window(Vector3(-HALF_WIDTH + 0.02, floor_y + 5.2, z), -PI * 0.5, Vector2(1.6, 1.8))
			prop_window(Vector3(HALF_WIDTH - 0.02, floor_y + 5.2, z), PI * 0.5, Vector2(1.6, 1.8))
		var poster_z: float = (z_a + z_b) * 0.5
		prop_sale_poster(Vector3(-HALF_WIDTH + 0.04, floor_y + 2.1, poster_z + 3.2), -PI * 0.5, "-30%", C_CORAL)
		prop_sale_poster(Vector3(HALF_WIDTH - 0.04, floor_y + 2.1, poster_z - 3.2), PI * 0.5, "SALE", C_TEAL)
		prop_wall_banner(
			Vector3(-HALF_WIDTH + 0.05, floor_y + 7.0, poster_z),
			-PI * 0.5,
			Vector2(7.0, 1.8),
			band["color"] as Color,
			band["name"] as String,
			band["subtitle"] as String
		)
		prop_wall_banner(
			Vector3(HALF_WIDTH - 0.05, floor_y + 7.0, poster_z),
			PI * 0.5,
			Vector2(7.0, 1.8),
			band["color"] as Color,
			band["name"] as String,
			band["subtitle"] as String
		)
	# Banner an den Stufenkanten: weisen den Weg zur nächsten Abteilung.
	for index: int in range(1, BANDS.size()):
		var riser_y: float = band_y(index) - 1.0
		var riser_z: float = (BANDS[index]["south"] as float) + 0.07
		for banner_x: float in [-12.0, 4.0, 20.0]:
			var link_x: float = LINKS[index - 1]["x"] as float
			if absf(banner_x - link_x) < 7.0:
				continue
			prop_wall_banner(
				Vector3(banner_x, riser_y, riser_z),
				PI,
				Vector2(5.4, 1.1),
				_band_color(index),
				"▲ %s" % (BANDS[index]["name"] as String),
				""
			)
	# Südwand-Poster über der Absperrung (nur sichtbar von weitem).
	prop_wall_banner(Vector3(0.0, 6.0, SOUTH_EDGE - 0.05), 0.0, Vector2(14.0, 2.6), C_NAVY, "FURNITURE & HOME", "Willkommen im grössten Möbelhaus der Stadt")


# ---------------------------------------------------------------- Ebene 1: Wohnen

func _dress_wohnen() -> void:
	var y: float = band_y(0)
	tpl_living(Vector3(-23.0, y, -8.5), PI, {}, 0)
	tpl_sofa_row(Vector3(-24.5, y, 10.2), 0.0, {})
	# Eingangsbereich: Wagen, Pflanzen, Kassenwagen
	prop_cart(Vector3(-30.6, y, 1.0), PI * 0.5)
	prop_cart(Vector3(-30.6, y, 2.1), PI * 0.5)
	prop_cart(Vector3(-30.6, y, 10.4), PI * 0.5)
	prop_plant(Vector3(-30.7, y, -3.0), 1.4, C_TEAL)
	prop_plant(Vector3(-30.7, y, 4.0), 1.1, C_MUSTARD)
	prop_plant(Vector3(-30.7, y, 9.0), 1.1, C_CORAL)
	prop_sign_pylon(Vector3(-18.0, y, 3.2), 0.0, "WOHNEN ▶", C_TEAL)
	# Raum B
	tpl_tv_lounge(Vector3(-6.5, y, -1.0), PI, {})
	tpl_living(Vector3(-6.5, y, 5.4), PI, {"armchair": &"armchair"}, 3)
	tpl_lamp_gallery(Vector3(-6.5, y, 9.6), 0.0)
	# Raum C
	tpl_living(Vector3(9.8, y, -8.4), PI, {}, 2)
	tpl_tv_lounge(Vector3(9.8, y, -0.2), PI, {})
	tpl_lamp_gallery(Vector3(9.8, y, 9.8), 0.0)
	# Raum D
	tpl_living(Vector3(20.6, y, -8.4), PI, {"sofa": &"sofa"}, 1)
	tpl_sofa_row(Vector3(24.0, y, 10.2), 0.0, {})
	tpl_folding_chair_rack(Vector3(29.0, y, 1.0), PI * 0.5, {"chair_2": &"folding"})
	prop_plant(Vector3(19.5, y, 0.5), 1.2, C_CORAL)
	prop_plant(Vector3(22.5, y, 1.4), 0.9, C_TEAL)
	prop_floor_lamp(Vector3(18.5, y, 2.6), C_SKY)


# ---------------------------------------------------------------- Ebene 2: Küche & Essen

func _dress_kueche() -> void:
	var y: float = band_y(1)
	# Raum D
	tpl_kitchen_bar(Vector3(24.0, y, -26.6), PI, {"stool_c": &"stool"})
	tpl_dining(Vector3(21.5, y, -21.6), 0.0, {"chair_b": &"folding"})
	tpl_dining(Vector3(28.6, y, -21.6), 0.0, {})
	# Raum C
	tpl_dining(Vector3(6.5, y, -21.0), 0.0, {"chair_a": &"folding", "chair_f": &"folding"})
	prop_kitchen_run(Vector3(7.0, y, -29.55), PI, 10.0, C_TEAL.lightened(0.15), true)
	# Raum B
	tpl_kitchen_bar(Vector3(-9.0, y, -26.6), PI, {"stool_a": &"stool", "stool_c": &"stool"})
	tpl_dining(Vector3(-9.0, y, -20.2), 0.0, {})
	# Raum A
	tpl_dining(Vector3(-21.0, y, -22.3), 0.0, {"chair_c": &"folding"})
	tpl_kitchen_bar(Vector3(-20.3, y, -26.6), PI, {})
	prop_plant(Vector3(-17.8, y, -18.0), 1.2, C_MUSTARD)
	prop_sign_pylon(Vector3(20.0, y, -17.5), 0.0, "KÜCHE & ESSEN", C_MUSTARD.darkened(0.15))
	for planter_x: float in [-26.0, -10.0, 4.0, 18.0]:
		prop_planter_barrier(Vector3(planter_x, y, -13.2), 0.0, 3.0)


# ---------------------------------------------------------------- Ebene 3: Schlafen

func _dress_schlafen() -> void:
	var y: float = band_y(2)
	# Raum A
	tpl_bedroom(Vector3(-21.0, y, -40.5), PI, {"armchair": &"armchair"}, 0)
	tpl_bath(Vector3(-21.0, y, -34.5), PI)
	for wardrobe_z: float in [-33.5, -36.0, -38.5, -41.0]:
		prop_wardrobe(Vector3(-31.2, y, wardrobe_z), -PI * 0.5, 2.0, 2.4, C_WHITE)
	# Raum B
	tpl_bedroom(Vector3(-7.5, y, -44.4), PI, {}, 2)
	tpl_kids(Vector3(-7.0, y, -37.8), PI, {"chair_a": &"folding"})
	# Raum C
	tpl_bedroom(Vector3(9.5, y, -40.5), PI, {"recliner": &"recliner"}, 4)
	tpl_office(Vector3(9.5, y, -34.3), PI, {})
	# Raum D
	tpl_bedroom(Vector3(23.5, y, -36.5), PI, {"recliner": &"recliner"}, 1)
	prop_plant(Vector3(30.0, y, -33.0), 1.3, C_CORAL)
	prop_sign_pylon(Vector3(-24.0, y, -32.5), 0.0, "SCHLAFEN", C_PLUM)


# ---------------------------------------------------------------- Ebene 4: Büro & Kinder

func _dress_buero() -> void:
	var y: float = band_y(3)
	# Raum D (Nord)
	tpl_office(Vector3(21.5, y, -62.8), PI, {"chair_a": &"chair", "chair_b": &"chair"})
	tpl_office(Vector3(28.4, y, -62.8), PI, {})
	tpl_conference(Vector3(24.0, y, -57.4), 0.0, {"chair_a": &"chair"})
	# Raum C
	tpl_kids(Vector3(6.5, y, -57.8), PI, {"chair_a": &"folding", "chair_b": &"folding"})
	# Raum B
	tpl_office(Vector3(-8.0, y, -62.8), PI, {"chair_b": &"chair"})
	tpl_conference(Vector3(-8.5, y, -57.4), 0.0, {"chair_c": &"chair", "chair_a": &"chair"})
	# Raum A
	tpl_office(Vector3(-21.0, y, -62.8), PI, {})
	tpl_living(Vector3(-20.7, y, -57.3), PI, {"sofa": &"mortar"}, 4)
	prop_sign_pylon(Vector3(20.0, y, -53.0), 0.0, "BÜRO & KINDER", C_CORAL)


# ---------------------------------------------------------------- Ebene 5: Lager, Bistro, Kasse

func _dress_lager() -> void:
	var y: float = band_y(4)
	# Raum A + B: Lagergänge mit Palettenregalen
	tpl_storage_aisle(Vector3(-21.0, y, -77.0), PI, 7.0)
	tpl_storage_aisle(Vector3(-7.0, y, -77.5), PI, 9.0)
	tpl_storage_aisle(Vector3(-21.0, y, -71.5), 0.0, 7.0)
	prop_box_pile(Vector3(-7.0, y, -72.5), 0.2, 3, 3)
	# Raum C: Bistro
	tpl_bistro(Vector3(9.8, y, -76.4), PI, {"stool_c": &"stool", "chair_0_1": &"folding", "chair_1_2": &"folding"})
	tpl_sofa_row(Vector3(9.8, y, -69.4), PI, {"sofa_1": &"mortar"})
	# Raum D: Kassen, Regale, Notausgang
	tpl_cashier(Vector3(23.0, y, -72.0), PI)
	tpl_storage_aisle(Vector3(21.0, y, -76.8), PI, 6.0)
	prop_plant(Vector3(30.5, y, -81.0), 1.5, C_CORAL)
	prop_plant(Vector3(21.0, y, -83.0), 1.2, C_TEAL)
	prop_sign_pylon(Vector3(18.0, y, -77.0), 0.0, "AUSGANG ▶", C_LEAF.darkened(0.1))


func _spot_free(center: Vector2, half: Vector2, floor_y: float) -> bool:
	for entry: Dictionary in colliders:
		var bounds: AABB = entry["aabb"] as AABB
		if (entry["name"] as String).begins_with("Floor_"):
			continue
		if bounds.position.y > floor_y + 2.6 or bounds.end.y < floor_y + 0.2:
			continue
		if center.x - half.x < bounds.end.x and center.x + half.x > bounds.position.x \
				and center.y - half.y < bounds.end.z and center.y + half.y > bounds.position.z:
			return false
	return true


func _dress_outer_walls() -> void:
	## Möbel und Bilder entlang der Aussenwände, nur wo noch Platz ist.
	for index: int in range(BANDS.size()):
		var floor_y: float = band_y(index)
		var z_start: float = (BANDS[index]["south"] as float) - 2.0 if index > 0 else 10.5
		var z_end: float = (BANDS[index]["north"] as float) + 2.0 if index < BANDS.size() - 1 else NORTH_EDGE + 2.0
		var z: float = z_start
		while z > z_end:
			for side: float in [-1.0, 1.0]:
				var wall_x: float = side * (HALF_WIDTH - 0.45)
				var yaw: float = -side * PI * 0.5
				var roll: float = rng.randf()
				var half: Vector2 = Vector2(0.3, 1.0)
				if not _spot_free(Vector2(wall_x, z), half, floor_y):
					continue
				if roll < 0.3:
					prop_bookcase(Vector3(wall_x, floor_y, z), yaw, 1.6, 2.1)
				elif roll < 0.5:
					prop_dresser(Vector3(wall_x, floor_y, z), yaw, 1.6)
					prop_frame(Vector3(side * (HALF_WIDTH - 0.06), floor_y + 1.9, z), yaw, Vector2(1.0, 0.8), _pick(FABRICS))
				elif roll < 0.65:
					prop_plant(Vector3(wall_x, floor_y, z), 1.3, _pick(FABRICS))
				elif roll < 0.85:
					prop_wardrobe(Vector3(wall_x, floor_y, z), yaw, 1.6, 2.2, _pick(FABRICS).lightened(0.4))
				else:
					prop_floor_lamp(Vector3(wall_x, floor_y, z), _pick(FABRICS))
			z -= 3.4


func _route_distance(point: Vector2, band: int) -> float:
	var polyline: Array = ROUTES[band]
	var best: float = INF
	for index: int in range(polyline.size() - 1):
		var a: Vector2 = polyline[index]
		var b: Vector2 = polyline[index + 1]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
		best = minf(best, point.distance_to(closest))
	return best


func _scatter_filler() -> void:
	## Füllt freie Flächen mit kleinen Möbeln, damit nichts leer wirkt (nie auf dem Kundenweg).
	for index: int in range(BANDS.size()):
		var floor_y: float = band_y(index)
		var z_max: float = 11.0 if index == 0 else (BANDS[index]["south"] as float) - 2.0
		var z_min: float = (BANDS[index]["north"] as float) + 1.5
		var placed: int = 0
		for _attempt: int in range(160):
			if placed >= 26:
				break
			var spot: Vector2 = Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(z_min, z_max))
			if _route_distance(spot, index) < 3.4:
				continue
			if not _spot_free(spot, Vector2(1.1, 1.1), floor_y):
				continue
			var too_close: bool = false
			for request: Dictionary in enemy_requests:
				var enemy_pos: Vector3 = request["position"] as Vector3
				if Vector2(enemy_pos.x, enemy_pos.z).distance_to(spot) < 3.0 and absf(enemy_pos.y - floor_y) < 1.0:
					too_close = true
					break
			if too_close:
				continue
			var pos: Vector3 = Vector3(spot.x, floor_y, spot.y)
			var roll: float = rng.randf()
			if roll < 0.28:
				prop_plant(pos, rng.randf_range(0.9, 1.4), _pick(FABRICS))
			elif roll < 0.48:
				prop_floor_lamp(pos, _pick(FABRICS), rng.randf() < 0.3)
			elif roll < 0.68:
				prop_rug(pos, rng.randf_range(-0.4, 0.4), 2.2, 1.6, _pick(FABRICS).lightened(0.2), _pick(FABRICS))
				prop_armchair(pos + Vector3(0.0, 0.0, 0.3), PI + rng.randf_range(-0.4, 0.4), _pick(FABRICS))
			elif roll < 0.84:
				prop_table(pos, rng.randf_range(0.0, PI), 1.1, 0.7, 0.45, C_WOOD_LIGHT)
				prop_plant(pos + Vector3(0.0, 0.45, 0.0), 0.35, _pick(FABRICS))
			else:
				prop_box_pile(pos, rng.randf_range(-0.5, 0.5), 2, 2)
			placed += 1


# ---------------------------------------------------------------- Fallen-Gassen am Kundenweg
## Entlang des gelben Teppichs entstehen alle ~10 m "Gassen": links und rechts niedrige Regale
## (echte, sichtbare Wände), dazwischen identische Möbel – eines oder zwei davon sind Fallen,
## deren Trigger direkt auf dem Teppich liegen. Man kommt nur durch, wenn man ausweicht.
## Koordinaten einer Gasse: u = entlang des Wegs (0 … STATION_LENGTH), v = quer (0 = Teppichmitte).

enum Station { FOLDING_SLALOM, CHAIR_ALLEY, SOFA_PINCH, STOOL_BAR, ARMCHAIR_DROP, RECLINER_ROW, LAMP_ROW }

const STATION_CYCLE: Array[int] = [
	Station.FOLDING_SLALOM, Station.CHAIR_ALLEY, Station.SOFA_PINCH,
	Station.STOOL_BAR, Station.ARMCHAIR_DROP, Station.RECLINER_ROW,
]
## Fallen-Arten passend zum Thema jeder Ebene (Wohnen, Küche, Schlafen, Büro, Lager/Bistro).
const STATION_THEMES: Array = [
	[Station.SOFA_PINCH, Station.LAMP_ROW, Station.ARMCHAIR_DROP, Station.RECLINER_ROW, Station.FOLDING_SLALOM],
	[Station.STOOL_BAR, Station.LAMP_ROW, Station.FOLDING_SLALOM, Station.CHAIR_ALLEY, Station.ARMCHAIR_DROP],
	[Station.RECLINER_ROW, Station.LAMP_ROW, Station.SOFA_PINCH, Station.ARMCHAIR_DROP, Station.FOLDING_SLALOM],
	[Station.CHAIR_ALLEY, Station.FOLDING_SLALOM, Station.LAMP_ROW, Station.STOOL_BAR, Station.RECLINER_ROW],
	[Station.STOOL_BAR, Station.FOLDING_SLALOM, Station.LAMP_ROW, Station.CHAIR_ALLEY, Station.SOFA_PINCH],
]
const STATION_LENGTH: float = 7.0
const STATION_GAP: float = 1.5
## Abstand zu Kurven/Treppen am Segmentende.
const STATION_END_MARGIN: float = 1.5
## Um Checkpoints bleibt immer eine sichere Zone frei.
const CHECKPOINT_SAFE_RADIUS: float = 3.0
## Innenkante der Möbelwände links/rechts der Teppichmitte (Gang = 4.3 m breit).
const WALL_INNER_V: float = 2.15

var stations: Array[Dictionary] = []


func _build_trap_stations() -> void:
	# Der ganze Gang (Teppich, Ausstellung, Möbelwände) bleibt frei von der Raum-Deko.
	for band: int in range(ROUTES.size()):
		var route: Array = ROUTES[band]
		for segment: int in range(route.size() - 1):
			var corridor: Rect2 = Rect2(route[segment] as Vector2, Vector2.ZERO).expand(route[segment + 1] as Vector2).grow(3.2)
			reserved_zones.append({"y": band_y(band), "rect": corridor})
	var station_index: int = 0
	var band_station_count: int = 0
	for band: int in range(ROUTES.size()):
		band_station_count = 0
		var polyline: Array = ROUTES[band]
		var floor_y: float = band_y(band)
		for segment: int in range(polyline.size() - 1):
			var a: Vector2 = polyline[segment]
			var b: Vector2 = polyline[segment + 1]
			var length: float = a.distance_to(b)
			var along: Vector2 = (b - a) / length
			# Gassen von vorne nach hinten einpassen; wo es nicht passt (Checkpoint, Struktur),
			# in 0.5-m-Schritten weiterrutschen.
			var u: float = STATION_END_MARGIN
			while u + STATION_LENGTH <= length - STATION_END_MARGIN:
				var station: Dictionary = {
					"type": (STATION_THEMES[band] as Array)[band_station_count % (STATION_THEMES[band] as Array).size()],
					"index": station_index, "band": band, "y": floor_y,
					"origin": a + along * u, "along": along, "across": Vector2(-along.y, along.x),
				}
				if _plan_station(station):
					_build_station(station)
					stations.append(station)
					station_index += 1
					band_station_count += 1
					u += STATION_LENGTH + STATION_GAP
				else:
					u += 0.5
	# Wände erst nach den Gassen: einzelne Wandelemente werden zu Fallen, aber nie in einer Gasse.
	_build_route_walls()
	for band: int in range(ROUTES.size()):
		_build_mortar_podium(band)
	_build_corridor_exhibition()
	_build_lamp_rows()
	_build_trolleys()


## Prüft Platz (Struktur wie Regalwände/Treppen) und Checkpoint-Abstand; reserviert die Fläche.
func _plan_station(station: Dictionary) -> bool:
	var band: int = station["band"]
	var start: Vector2 = _sv(station, 0.0, 0.0)
	var end: Vector2 = _sv(station, STATION_LENGTH, 0.0)
	for checkpoint: Dictionary in CHECKPOINTS:
		if checkpoint["band"] != band:
			continue
		var cp: Vector2 = Vector2(checkpoint["x"] as float, checkpoint["z"] as float)
		if cp.distance_to(Geometry2D.get_closest_point_to_segment(cp, start, end)) < CHECKPOINT_SAFE_RADIUS:
			return false
	if not _station_rect_free(station, -1.25, 1.25):
		return false # Teppich selbst blockiert
	station["side_free"] = {1: _station_rect_free(station, 1.25, WALL_INNER_V - 0.05),
		-1: _station_rect_free(station, -(WALL_INNER_V - 0.05), -1.25)}
	var corners: Array[Vector2] = [_sv(station, -0.6, -3.4), _sv(station, STATION_LENGTH + 0.6, 3.4)]
	reserved_zones.append({"y": station["y"], "rect": Rect2(corners[0], Vector2.ZERO).expand(corners[1])})
	return true


func _station_rect_free(station: Dictionary, v_from: float, v_to: float) -> bool:
	var p0: Vector2 = _sv(station, 0.0, v_from)
	var p1: Vector2 = _sv(station, STATION_LENGTH, v_to)
	var rect: Rect2 = Rect2(p0, Vector2.ZERO).expand(p1)
	return _spot_free(rect.get_center(), rect.size * 0.5, station["y"] as float)


func _build_station(station: Dictionary) -> void:
	# Die Gasse hat keine eigenen Wände mehr: die durchgehenden Möbelwände des Gangs begrenzen sie.
	var mirror: float = 1.0 if (station["index"] as int) % 2 == 0 else -1.0
	match station["type"] as int:
		Station.FOLDING_SLALOM:
			_station_folding_slalom(station, mirror)
		Station.CHAIR_ALLEY:
			_station_chair_alley(station, mirror)
		Station.SOFA_PINCH:
			_station_sofa_pinch(station, mirror)
		Station.STOOL_BAR:
			_station_stool_bar(station, mirror if _side_free(station, mirror) else -mirror)
		Station.ARMCHAIR_DROP:
			_station_armchair_drop(station)
		Station.RECLINER_ROW:
			_station_recliner_row(station, mirror if _side_free(station, mirror) else -mirror)
		Station.LAMP_ROW:
			_station_lamp_row(station, mirror)


## Klappstuhl-Slalom: Klappstühle stehen versetzt AUF dem Teppich, zwei davon schnappen zu,
## sobald man an ihrer offenen Seite vorbeigeht.
func _station_folding_slalom(station: Dictionary, mirror: float) -> void:
	var traps: Array = [1, 3] if mirror > 0.0 else [0, 2]
	for index: int in range(4):
		var side: float = mirror if index % 2 == 0 else -mirror
		var u: float = 1.0 + index * 1.7
		var pos: Vector3 = _sw(station, u, side * 0.55)
		var yaw: float = _face_carpet_yaw(station, side) # Front zeigt zur freien Lücke
		if index in traps:
			var props: Dictionary = {"lunge_radius": 2.0, "lunge_distance": 0.9}
			# Trigger 1.6 m VOR dem Stuhl: wer weiterläuft, ist beim Zuschnappen genau davor.
			props.merge(_trigger_props(station, pos, yaw, u - 1.6, -side * 1.35, 1.6, 2.4, 2.0))
			_station_enemy(station, &"folding", pos, yaw, props, [&"prop_folding_chair", [C_ENEMY_FOLDING]])
		else:
			prop_folding_chair(pos, yaw, C_ENEMY_FOLDING)


## Bürostuhl-Gasse: auf beiden Seiten Bürostühle mit Blick zum Teppich; einer (in langen
## Gassen zwei) schiesst quer über den Weg.
func _station_chair_alley(station: Dictionary, mirror: float) -> void:
	var enemy_slots: Dictionary = {Vector2(4, mirror): true}
	if (station["index"] as int) % 3 == 1:
		enemy_slots[Vector2(1, -mirror)] = true
	for side: float in [1.0, -1.0]:
		if not _side_free(station, side):
			continue
		for index: int in range(5):
			var u: float = 0.9 + index * 1.3
			var pos: Vector3 = _sw(station, u, side * 1.75)
			var yaw: float = _face_carpet_yaw(station, side)
			if enemy_slots.has(Vector2(index, side)):
				var trigger_u: float = clampf(u - 1.0, 1.5, STATION_LENGTH - 1.5)
				_station_enemy(station, &"chair", pos, yaw, _trigger_props(station, pos, yaw, trigger_u, 0.0, 3.0, 2.6, 2.5), [&"prop_office_chair", []])
			else:
				prop_office_chair(pos, yaw)


## Sofa-Engstelle: zwei Sofas gegenüber; eines bläst sich nach vorne auf und verschliesst die Gasse.
func _station_sofa_pinch(station: Dictionary, mirror: float) -> void:
	var trap_side: float = mirror if _side_free(station, mirror) else -mirror
	if not _side_free(station, trap_side):
		_station_folding_slalom(station, mirror) # kein Platz für Sofas: Slalom stattdessen
		return
	var u: float = STATION_LENGTH * 0.5
	var pos: Vector3 = _sw(station, u, trap_side * 1.65)
	var yaw: float = _face_carpet_yaw(station, trap_side)
	var props: Dictionary = {"grow_forward": true, "expand_scale": Vector3(1.35, 1.35, 3.4), "swollen_time": 4.0}
	# Knarzen 4.5 m vor dem Sofa: wer weiterläuft, steckt beim Aufblasen mittendrin.
	props.merge(_trigger_props(station, pos, yaw, u - 4.5, 0.0, 2.0, 3.0, 2.5))
	_station_enemy(station, &"sofa", pos, yaw, props, [&"prop_sofa", [2.2, C_ENEMY_SOFA]])
	_price_tag(pos, yaw, "899.-")
	if _side_free(station, -trap_side):
		var twin: Vector3 = _sw(station, u, -trap_side * 1.65)
		var twin_yaw: float = _face_carpet_yaw(station, -trap_side)
		prop_sofa(twin, twin_yaw, 2.2, C_ENEMY_SOFA)
		_price_tag(twin, twin_yaw, "899.-")


## Bar-Theke: Hocker zwischen Theke und Teppich; einer wirbelt im Zickzack quer durch die Gasse.
func _station_stool_bar(station: Dictionary, side: float) -> void:
	var enemy_indices: Array = [2] if (station["index"] as int) % 2 == 0 else [1, 3]
	for index: int in range(5):
		var u: float = 0.5 + index * 1.5
		var pos: Vector3 = _sw(station, u, side * 1.75)
		if index in enemy_indices:
			var yaw: float = _face_carpet_yaw(station, side)
			# Surren ~3.5 m vor dem Hocker, dann schiesst er im 1.2-s-Takt quer über den Teppich
			# und zurück (wie ein Kolben). Wer weiterläuft, wird erwischt; wer den Takt abwartet, nicht.
			var props: Dictionary = {"amplitude": 0.5, "reach": 3.2, "period": 1.2, "pass_count": 4,
				"trigger_radius": 0.0, "damage_radius": 0.8}
			props.merge(_trigger_props(station, pos, yaw, u - 3.4, 0.0, 3.0, 3.0, 2.5))
			_station_enemy(station, &"stool", pos, yaw, props, [&"prop_stool", [0.72, C_ENEMY_STOOL]])
		else:
			prop_stool(pos, 0.72, C_ENEMY_STOOL)


## Sessel-Abwurfzone: über dem Teppich lauern zwei unsichtbare Flugsessel (Schatten = Warnung).
func _station_armchair_drop(station: Dictionary) -> void:
	for side: float in [1.0, -1.0]:
		if not _side_free(station, side):
			continue
		for u: float in [0.9, STATION_LENGTH - 0.9]:
			prop_armchair(_sw(station, u, side * 1.6), _face_carpet_yaw(station, side), C_ENEMY_ARMCHAIR)
	for u: float in [2.4, 4.8]:
		var pos: Vector3 = _sw(station, u, 0.0)
		var yaw: float = _along_yaw(station)
		# Fällt auf die eigene Stelle. Trigger-Streifen 1–6.4 m davor: wer am Anfang hineinläuft
		# und weitergeht, ist nach Tell + Sturz (1.25 s bei 5 m/s ≈ 6 m) genau unter dem Sessel.
		var props: Dictionary = {"drop_on_self": true}
		props.merge(_trigger_props(station, pos, yaw, u - 3.7, 0.0, 5.4, 3.2, 3.0))
		_station_enemy(station, &"armchair", pos, yaw, props, [&"prop_armchair", [C_ENEMY_ARMCHAIR]])


## Fernsehsessel-Reihe: ein Sessel verschwindet beim Vorbeigehen und taucht hinter einem auf.
func _station_recliner_row(station: Dictionary, side: float) -> void:
	for index: int in range(3):
		var u: float = 1.0 + index * 2.5
		var pos: Vector3 = _sw(station, u, side * 1.5)
		var yaw: float = _face_carpet_yaw(station, side)
		if index == 1:
			_station_enemy(station, &"recliner", pos, yaw, _trigger_props(station, pos, yaw, u, 0.0, 1.6, 4.6, 2.5), [&"prop_recliner_static", [C_ENEMY_RECLINER]])
		else:
			prop_recliner_static(pos, yaw, C_ENEMY_RECLINER)


## Lampen-Reihe: vier gleiche Hängelampen über dem Teppich (leicht versetzt); zwei davon reissen ab.
## Ihr Lichtkreis flackert vorher auf – wer stehen bleibt oder zur Seite geht, wird nicht getroffen.
func _station_lamp_row(station: Dictionary, mirror: float) -> void:
	var traps: Array = [1, 3] if mirror > 0.0 else [0, 2]
	var shade: Color = LAMP_SHADES[station["band"] as int]
	for index: int in range(4):
		var u: float = 0.8 + index * 1.8
		var v: float = 0.6 * mirror * (1.0 if index % 2 == 0 else -1.0)
		var pos: Vector3 = _sw(station, u, v)
		if index in traps:
			var tell: float = 0.6 if index < 2 else 0.75
			var ahead: float = RUN_SPEED * (tell + 0.3) + 0.2
			var props: Dictionary = {"tell_duration": tell, "impact_radius": 1.1}
			props.merge(_trigger_props(station, pos, 0.0, u - ahead, 0.0, 1.6, WALL_INNER_V * 2.0, 3.0))
			_station_enemy(station, &"lamp", pos, 0.0, props, [&"prop_pendant_lamp", [shade]])
		else:
			prop_pendant_lamp(pos, shade)
	for side: float in [1.0, -1.0]:
		if _side_free(station, side):
			prop_floor_lamp(_sw(station, STATION_LENGTH * 0.5, side * 1.75), shade)


## Am Ende des längsten Wegstücks jeder Ebene: Mörser-Sofa auf einem Podest, schiesst den Weg entlang.
func _build_mortar_podium(band: int) -> void:
	var polyline: Array = ROUTES[band]
	var best: int = -1
	var best_length: float = 13.9
	for segment: int in range(polyline.size() - 2):
		var length: float = (polyline[segment] as Vector2).distance_to(polyline[segment + 1])
		if length > best_length:
			best_length = length
			best = segment
	if best < 0:
		return
	var a: Vector2 = polyline[best]
	var b: Vector2 = polyline[best + 1]
	var along: Vector2 = (b - a).normalized()
	var next_dir: Vector2 = ((polyline[best + 2] as Vector2) - b).normalized()
	var floor_y: float = band_y(band)
	var candidates: Array[Vector2] = []
	for back: float in [2.2, -1.0, -3.0, -5.0]:
		for side_distance: float in [2.8, 3.5]:
			for side_sign: float in [-1.0, 1.0]:
				candidates.append(b + along * back + next_dir * side_sign * side_distance)
	for spot: Vector2 in candidates:
		if _route_distance(spot, band) < 2.4 or not _spot_free(spot, Vector2(1.6, 1.6), floor_y):
			continue
		var yaw: float = atan2(along.x, along.y) # Front (-Z) blickt den Weg zurück
		solid_box("MortarPodium", Vector3(spot.x, floor_y + 0.4, spot.y), Vector3(2.8, 0.8, 1.6), C_WOOD_DARK, Tex.WOOD)
		var pos: Vector3 = Vector3(spot.x, floor_y + 0.8, spot.y)
		var center: Vector2 = b - along * 7.5
		var basis_inv: Basis = Basis(Vector3.UP, yaw).inverse()
		var offset: Vector3 = basis_inv * (Vector3(center.x, floor_y, center.y) - pos)
		offset.y = -0.8 + 2.5
		var local_along: Vector3 = basis_inv * Vector3(along.x, 0.0, along.y)
		var size: Vector3 = Vector3(absf(local_along.x) * 13.0 + absf(local_along.z) * 6.0, 5.0, absf(local_along.z) * 13.0 + absf(local_along.x) * 6.0)
		request_enemy(&"mortar", pos, yaw, "", [], {"trigger_offset": offset, "trigger_size": size,
			"volley_count": 3, "shots_per_volley": 2, "visual_builder": &"prop_sofa", "visual_args": [2.2, C_ENEMY_MORTAR]})
		reserved_zones.append({"y": floor_y, "rect": Rect2(spot - Vector2(1.8, 1.8), Vector2(3.6, 3.6))})
		return


# ---------------------------------------------------------------- Möbelwände & Ausstellung im Gang
## Links und rechts des ganzen Kundenwegs stehen lückenlos hohe Ausstellungsmöbel (Regale,
## Schränke, Palettenregale – je nach Thema der Ebene). Sie sind höher als ein Sprung (~1 m),
## also kann man keine Falle umgehen. Wo schon Struktur steht (Regalwand, Treppe, Aussenwand,
## Möbelwand eines Nachbar-Wegstücks), wird nichts gestellt – die Struktur ist dort die Wand.

func _build_route_walls() -> void:
	for band: int in range(ROUTES.size()):
		var floor_y: float = band_y(band)
		for side: float in [1.0, -1.0]:
			var line: Array[Vector2] = _offset_polyline(ROUTES[band], side * WALL_INNER_V)
			var module_index: int = 0
			for index: int in range(line.size() - 1):
				module_index = _build_wall_run(line[index], line[index + 1], side, floor_y, band, module_index)


## Parallele Linie im Abstand `distance` (positiv = links) mit Gehrung an den Ecken.
func _offset_polyline(route: Array, distance: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for index: int in range(route.size()):
		var point: Vector2 = route[index]
		var normal_in: Vector2 = Vector2.ZERO
		var normal_out: Vector2 = Vector2.ZERO
		if index > 0:
			var dir_in: Vector2 = (point - (route[index - 1] as Vector2)).normalized()
			normal_in = Vector2(-dir_in.y, dir_in.x)
		if index < route.size() - 1:
			var dir_out: Vector2 = ((route[index + 1] as Vector2) - point).normalized()
			normal_out = Vector2(-dir_out.y, dir_out.x)
		if normal_in == Vector2.ZERO:
			normal_in = normal_out
		if normal_out == Vector2.ZERO:
			normal_out = normal_in
		result.append(point + (normal_in + normal_out) * distance / (1.0 + normal_in.dot(normal_out)))
	return result


## Füllt die Innenkante a -> b mit gleich breiten Elementen EINES Wandsystems (Front zum Teppich).
## Pro gerade Strecke eine Farbe/Front – so wirkt jede Wand wie ein geplantes Stück Ausstellung.
func _build_wall_run(a: Vector2, b: Vector2, side: float, floor_y: float, band: int, module_index: int) -> int:
	var length: float = a.distance_to(b)
	if length < 0.3:
		return module_index
	var direction: Vector2 = (b - a) / length
	var outward: Vector2 = Vector2(-direction.y, direction.x) * side
	var target: float = [1.2, 1.2, 1.0, 1.2, 2.4][band]
	var count: int = maxi(int(round(length / target)), 1)
	var width: float = length / float(count)
	var yaw: float = atan2(outward.x, outward.y) # Front (-Z) zeigt zum Teppich (= -outward)
	var depth: float = _wall_depth(band)
	var run_id: int = absi(int(round(a.x * 3.0 + a.y * 5.0 + side * 11.0)))
	for index: int in range(count):
		var center: Vector2 = a + direction * (width * (float(index) + 0.5)) + outward * (depth * 0.5)
		# Nur frei, wenn nichts (Struktur/andere Wand) im Weg ist; kleine Berührungen zählen nicht.
		var half: Vector2 = Vector2(absf(direction.x) * (width * 0.5 - 0.08) + absf(direction.y) * (depth * 0.5 - 0.05),
			absf(direction.y) * (width * 0.5 - 0.08) + absf(direction.x) * (depth * 0.5 - 0.05))
		if not _spot_free(center, half, floor_y):
			continue
		_trap_cursor[band] = (_trap_cursor.get(band, 0.0) as float) + width
		var u_mid: float = width * (float(index) + 0.5)
		var frame: Dictionary = {"origin": a - outward * WALL_INNER_V, "along": direction,
			"across": Vector2(-direction.y, direction.x), "y": floor_y}
		if (_trap_cursor[band] as float) >= WALL_TRAP_SPACING[band] and _wall_trap(band, run_id, module_index + index, frame, u_mid, length, outward, yaw, width):
			_trap_cursor[band] = 0.0
			continue
		_wall_module(band, run_id, module_index + index, Vector3(center.x, floor_y, center.y), yaw, width, count, index)
	return module_index + count


# ---------------------------------------------------------------- Fallen in den Wänden
## Etwa alle WALL_TRAP_SPACING Meter wird ein Wandelement zur Falle – es sieht genau aus wie
## seine Nachbarn (gleiches Möbel, gleiche Farbe). Welche Falle, hängt vom Wandsystem ab.
## Die Vorwarnzeit wechselt von Falle zu Falle (kurz/mittel/lang), der Trigger liegt passend
## weit davor: wer stur weiterläuft, wird erwischt – wer auf den Tell reagiert, nicht.
const WALL_TRAP_SPACING: Array[float] = [6.5, 6.0, 6.0, 6.5, 7.5]
const WALL_TRAP_KINDS: Array = [
	[&"books", &"wardrobe"],
	[&"drawers", &"drawers", &"books"],
	[&"wardrobe", &"drawers", &"wardrobe"],
	[&"books", &"wardrobe", &"drawers"],
	[&"wardrobe"],
]
const TELL_VARIANTS: Array[float] = [1.0, 1.25, 0.8, 1.1]
const RUN_SPEED: float = 5.0
var _trap_cursor: Dictionary = {}
var _trap_counter: int = 0
## Positionen aller Fallen (für Abstände zwischen verschiedenen Fallen-Arten).
var danger_points: Array[Vector3] = []


func _wall_trap(band: int, run_id: int, module: int, frame: Dictionary, u: float, run_length: float,
		outward: Vector2, yaw: float, width: float) -> bool:
	var kinds: Array = WALL_TRAP_KINDS[band]
	var kind: StringName = kinds[_trap_counter % kinds.size()]
	var tell_scale: float = TELL_VARIANTS[_trap_counter % TELL_VARIANTS.size()]
	var floor_y: float = frame["y"]
	var visual: Array = []
	var size: Vector3 = Vector3.ZERO
	match band:
		0:
			visual = [&"prop_bookcase", [width, 2.2]]
			size = Vector3(width, 2.2, 0.42)
		1:
			var front: Color = KITCHEN_FRONTS[run_id % KITCHEN_FRONTS.size()]
			visual = [&"prop_kitchen_wall", [width, front, 0]] if kind == &"drawers" else [&"prop_bookcase", [width, 2.2]]
			size = Vector3(width, 2.3, 0.62) if kind == &"drawers" else Vector3(width, 2.2, 0.42)
		2:
			visual = [&"prop_wardrobe_wall", [width, WARDROBE_FINISHES[run_id % WARDROBE_FINISHES.size()], module]]
			size = Vector3(width, 2.21, 0.6)
		3:
			visual = [&"prop_cube_shelf", [width, 1.55, C_WHITE, module]]
			size = Vector3(width, 1.55, 0.42)
		_:
			visual = [&"prop_pallet_rack", [width, 2.0, true]]
			size = Vector3(width, 2.35, 1.1)
	var base_tell: float = {&"books": 0.65, &"wardrobe": 0.7, &"drawers": 0.6}[kind]
	var tell: float = snappedf(base_tell * tell_scale, 0.05)
	var delay: float = {&"books": 0.3, &"wardrobe": 0.28, &"drawers": 0.11}[kind]
	var ahead: float = RUN_SPEED * (tell + delay) + 0.2
	var trigger_u: float = u - ahead
	if trigger_u < 0.6 or u > run_length - 0.6:
		return false
	var inner: Vector2 = _sv(frame, u, 0.0)
	var trigger_point: Vector2 = _sv(frame, trigger_u, 0.0)
	for station: Dictionary in stations:
		if station["band"] != band:
			continue
		var corners: Array[Vector2] = [_sv(station, -1.5, -3.4), _sv(station, STATION_LENGTH + 1.5, 3.4)]
		var rect: Rect2 = Rect2(corners[0], Vector2.ZERO).expand(corners[1])
		if rect.has_point(inner) or rect.has_point(trigger_point):
			return false
	for checkpoint: Dictionary in CHECKPOINTS:
		if checkpoint["band"] != band:
			continue
		var cp: Vector2 = Vector2(checkpoint["x"] as float, checkpoint["z"] as float)
		if cp.distance_to(inner) < 3.5 or cp.distance_to(trigger_point) < 3.0:
			return false
	var center: Vector2 = _sv(frame, u, 0.0) + outward * (WALL_INNER_V + size.z * 0.5)
	var pos: Vector3 = Vector3(center.x, floor_y, center.y)
	var props: Dictionary = {"tell_duration": tell}
	match kind:
		&"wardrobe":
			props["piece_size"] = size
		&"drawers":
			props["cabinet_size"] = size
			props["cabinet_depth"] = size.z
			props["drawer_width"] = minf(width - 0.2, 1.0)
			props["drawer_color"] = (visual[1][1] as Color) if band == 1 else (C_CORAL if band == 3 else (visual[1][1] as Color).darkened(0.08))
			props["reach"] = 3.4
		&"books":
			props["shelf_size"] = size
			props["launch_height"] = minf(1.1, size.y - 0.4)
			props["front_offset"] = size.z * 0.5 + 0.1
	props.merge(_trigger_props(frame, pos, yaw, trigger_u, 0.0, 1.8, WALL_INNER_V * 2.0, 2.5))
	_station_enemy(frame, kind, pos, yaw, props, visual)
	danger_points.append(Vector3(inner.x, floor_y, inner.y))
	_trap_counter += 1
	return true


func _in_station(band: int, point: Vector2, margin: float) -> bool:
	for station: Dictionary in stations:
		if station["band"] != band:
			continue
		var corners: Array[Vector2] = [_sv(station, -margin, -3.4), _sv(station, STATION_LENGTH + margin, 3.4)]
		if Rect2(corners[0], Vector2.ZERO).expand(corners[1]).has_point(point):
			return true
	return false


func _near_checkpoint(band: int, point: Vector2, radius: float) -> bool:
	for checkpoint: Dictionary in CHECKPOINTS:
		if checkpoint["band"] == band and Vector2(checkpoint["x"] as float, checkpoint["z"] as float).distance_to(point) < radius:
			return true
	return false


func _near_danger(floor_y: float, point: Vector2, radius: float) -> bool:
	for danger: Vector3 in danger_points:
		if absf(danger.y - floor_y) < 1.0 and Vector2(danger.x, danger.z).distance_to(point) < radius:
			return true
	return false


# ---------------------------------------------------------------- Hängelampen über dem Gang
## Reihen gleicher Hängelampen über der Gangmitte; etwa jede dritte (mit Abstand) ist eine Falle.
const LAMP_SHADES: Array[Color] = [Color(0.93, 0.72, 0.22), Color(0.2, 0.5, 0.5), Color(0.95, 0.94, 0.9),
	Color(0.89, 0.4, 0.28), Color(0.2, 0.36, 0.7)]


func _build_lamp_rows() -> void:
	for band: int in range(ROUTES.size()):
		var route: Array = ROUTES[band]
		var floor_y: float = band_y(band)
		var shade: Color = LAMP_SHADES[band]
		var since_trap: float = 4.0
		var lamp_index: int = 0
		for segment: int in range(route.size() - 1):
			var a: Vector2 = route[segment]
			var b: Vector2 = route[segment + 1]
			var length: float = a.distance_to(b)
			var along: Vector2 = (b - a) / length
			var frame: Dictionary = {"origin": a, "along": along, "across": Vector2(-along.y, along.x), "y": floor_y}
			var u: float = 2.0
			while u <= length - 1.5:
				var spot: Vector2 = _sv(frame, u, 0.0)
				u += 4.2
				if _in_station(band, spot, 0.3) or _near_checkpoint(band, spot, 1.5):
					continue
				lamp_index += 1
				since_trap += 4.2
				var tell: float = snappedf(0.85 * TELL_VARIANTS[(lamp_index + band) % TELL_VARIANTS.size()], 0.05)
				var ahead: float = RUN_SPEED * (tell + 0.3) + 0.3
				var trigger_u: float = u - 4.2 - ahead
				var trigger_point: Vector2 = _sv(frame, trigger_u, 0.0)
				var is_trap: bool = since_trap >= 8.4 and trigger_u >= 0.5 \
					and not _near_checkpoint(band, spot, 3.5) and not _near_checkpoint(band, trigger_point, 3.0) \
					and not _near_danger(floor_y, spot, 3.0) and not _in_station(band, trigger_point, 0.5)
				var pos: Vector3 = Vector3(spot.x, floor_y, spot.y)
				if is_trap:
					var props: Dictionary = {"tell_duration": tell}
					props.merge(_trigger_props(frame, pos, 0.0, trigger_u, 0.0, 1.8, WALL_INNER_V * 2.0, 3.0))
					_station_enemy(frame, &"lamp", pos, 0.0, props, [&"prop_pendant_lamp", [shade]])
					danger_points.append(pos)
					since_trap = 0.0
				else:
					prop_pendant_lamp(pos, shade)


# ---------------------------------------------------------------- Einkaufswagen
## Am Ende langer gerader Wegstücke parkt ein Einkaufswagen auf einer Gangseite (Front zum Spieler).
func _build_trolleys() -> void:
	for band: int in range(ROUTES.size()):
		var route: Array = ROUTES[band]
		var floor_y: float = band_y(band)
		var placed: int = 0
		for segment: int in range(route.size() - 1):
			var a: Vector2 = route[segment]
			var b: Vector2 = route[segment + 1]
			var length: float = a.distance_to(b)
			if length < 12.0 or placed >= (2 if band == 4 else 1):
				continue
			var along: Vector2 = (b - a) / length
			var frame: Dictionary = {"origin": a, "along": along, "across": Vector2(-along.y, along.x), "y": floor_y}
			var side: float = 1.0 if (band + segment) % 2 == 0 else -1.0
			var home_u: float = length - 1.5
			while home_u > length - 5.0 and (_near_checkpoint(band, _sv(frame, home_u, 0.0), 3.0) or _in_station(band, _sv(frame, home_u, 0.0), 0.5)):
				home_u -= 0.5
			var home: Vector2 = _sv(frame, home_u, side * 0.6)
			var trigger_u: float = home_u - 7.5
			if home_u <= length - 5.0 or trigger_u < 1.0 or _near_checkpoint(band, _sv(frame, trigger_u, 0.0), 3.0) \
					or not _spot_free(home, Vector2(0.45, 0.45), floor_y):
				continue
			var pos: Vector3 = Vector3(home.x, floor_y, home.y)
			var yaw: float = atan2(along.x, along.y) # Front (-Z) zeigt den Weg zurück
			var props: Dictionary = {"tell_duration": 0.6 if placed == 0 else 0.75, "roll_distance": minf(10.0, home_u - 1.0)}
			props.merge(_trigger_props(frame, pos, yaw, trigger_u, 0.0, 4.0, WALL_INNER_V * 2.0, 2.5))
			_station_enemy(frame, &"trolley", pos, yaw, props, [&"prop_cart", []])
			danger_points.append(pos)
			placed += 1


## Tiefe des Wandsystems je Ebene (Innenkante bleibt bei WALL_INNER_V).
func _wall_depth(band: int) -> float:
	return [0.2, 0.62, 0.6, 0.42, 1.1][band]


## Ruhige Wandfarben je Ebene; eine Farbe pro gerader Strecke.
const WALL_PAINTS: Array[Color] = [Color(0.86, 0.8, 0.7), Color(0.66, 0.74, 0.64), Color(0.62, 0.7, 0.78),
	Color(0.84, 0.66, 0.56), Color(0.9, 0.87, 0.8)]
const KITCHEN_FRONTS: Array[Color] = [Color(0.56, 0.66, 0.55), Color(0.94, 0.93, 0.9), Color(0.2, 0.3, 0.42),
	Color(0.83, 0.68, 0.48)]
const WARDROBE_FINISHES: Array[Color] = [Color(0.95, 0.94, 0.91), Color(0.82, 0.66, 0.45), Color(0.95, 0.94, 0.91),
	Color(0.66, 0.66, 0.66)]


func _wall_module(band: int, run_id: int, module: int, pos: Vector3, yaw: float, width: float, count: int, index: int) -> void:
	match band:
		0: # Wohnen: gestrichene Ausstellungswände mit Bildern, Regalen und Leuchten
			var deco: int = [0, 4, 1, 4, 2, 3, 4][module % 7]
			prop_partition_wall(pos, yaw, width, 2.3, 0.2, WALL_PAINTS[run_id % WALL_PAINTS.size()], deco)
		1: # Küche: durchgehende Küchenzeilen; an den Enden Hochschränke
			var variant: int = 0
			if index == 0 or index == count - 1:
				variant = 3 if (run_id + index) % 2 == 0 else 4
			elif index % 4 == 2:
				variant = 1 if (run_id + index) % 8 < 4 else 2
			prop_kitchen_wall(pos, yaw, width, KITCHEN_FRONTS[run_id % KITCHEN_FRONTS.size()], variant)
		2: # Schlafen: Einbau-Kleiderschränke
			prop_wardrobe_wall(pos, yaw, width, WARDROBE_FINISHES[run_id % WARDROBE_FINISHES.size()], module)
		3: # Büro & Kinder: Würfelregale
			prop_cube_shelf(pos, yaw, width, 1.55, C_WHITE, module)
		_: # Lager: Palettenregale
			prop_pallet_rack(pos, yaw, width, 2.0, module % 4 != 3)


func _fabric_soft(index: int) -> Color:
	return (FABRICS[absi(index) % FABRICS.size()] as Color).lightened(0.35)


## Ausstellung IM Gang: zwischen den Fallen-Gassen stehen Möbel des Ebenen-Themas an den Wänden,
## mit Front zum Teppich – darunter viele Zwillinge der Fallen (Bürostühle, Hocker, Sessel).
## So läuft man mitten durch die Möbelausstellung, und Fallen fallen nicht auf.
func _build_corridor_exhibition() -> void:
	for band: int in range(ROUTES.size()):
		var route: Array = ROUTES[band]
		var floor_y: float = band_y(band)
		var item: int = band * 3
		var twins: int = 0
		for segment: int in range(route.size() - 1):
			var a: Vector2 = route[segment]
			var b: Vector2 = route[segment + 1]
			var length: float = a.distance_to(b)
			var along: Vector2 = (b - a) / length
			var across: Vector2 = Vector2(-along.y, along.x)
			# Pseudo-Gasse = dieses Wegstück, damit die Gassen-Helfer (_sw, _trigger_props) passen.
			var frame: Dictionary = {"origin": a, "along": along, "across": across, "y": floor_y}
			var u: float = 2.8
			while u <= length - 2.8:
				var side: float = 1.0 if item % 2 == 0 else -1.0
				var spot: Vector2 = a + along * u + across * side * 1.65
				if _exhibition_spot_ok(spot, band, floor_y):
					var yaw: float = atan2(across.x * side, across.y * side)
					var pos: Vector3 = Vector3(spot.x, floor_y, spot.y)
					var trap_kind: StringName = _exhibition_trap_kind(band, item)
					# Jeder zweite Fallen-Zwilling ist echt (Einzel-Falle mit Trigger kurz davor).
					if trap_kind != &"" and twins % 2 == 1 and u > 4.0:
						_exhibition_trap(frame, trap_kind, pos, yaw, u, side)
					else:
						_exhibition_item(band, item, pos, yaw, along)
					if trap_kind != &"":
						twins += 1
					item += 1
				u += 2.3


## Welcher Fallen-Typ steckt in diesem Ausstellungsstück? (&"" = reine Deko)
func _exhibition_trap_kind(band: int, item: int) -> StringName:
	match band:
		0:
			return [&"armchair", &"", &"recliner", &"", &""][item % 5]
		1:
			return [&"stool", &"folding", &"", &"stool"][item % 4]
		2:
			return [&"", &"armchair", &"", &"recliner"][item % 4]
		3:
			return [&"chair", &"", &"chair", &"folding"][item % 4]
		_:
			return [&"", &"stool", &"", &"folding"][item % 4]


## Einzel-Falle in der Ausstellung: sieht aus wie die Deko daneben, Trigger kurz vor ihr.
func _exhibition_trap(frame: Dictionary, kind: StringName, pos: Vector3, yaw: float, u: float, side: float) -> void:
	match kind:
		&"folding":
			var props: Dictionary = {"lunge_radius": 2.0, "lunge_distance": 0.9}
			props.merge(_trigger_props(frame, pos, yaw, u - 1.6, -side * 0.5, 1.6, 2.6, 2.0))
			_station_enemy(frame, &"folding", pos, yaw, props, [&"prop_folding_chair", [C_ENEMY_FOLDING]])
		&"chair":
			_station_enemy(frame, &"chair", pos, yaw, _trigger_props(frame, pos, yaw, u - 2.0, 0.0, 3.0, 2.6, 2.5), [&"prop_office_chair", []])
		&"stool":
			var props: Dictionary = {"amplitude": 0.5, "reach": 3.0, "period": 1.2, "pass_count": 4,
				"trigger_radius": 0.0, "damage_radius": 0.8}
			props.merge(_trigger_props(frame, pos, yaw, u - 3.4, 0.0, 3.0, 3.0, 2.5))
			_station_enemy(frame, &"stool", pos, yaw, props, [&"prop_stool", [0.72, C_ENEMY_STOOL]])
		&"recliner":
			_station_enemy(frame, &"recliner", pos, yaw, _trigger_props(frame, pos, yaw, u, 0.0, 1.6, 4.3, 2.5), [&"prop_recliner_static", [C_ENEMY_RECLINER]])
		&"armchair":
			# Der Sessel an der Wand ist Deko; über dem Teppich daneben lauert ein Flugsessel.
			prop_armchair(pos, yaw, C_ENEMY_ARMCHAIR)
			var drop: Vector3 = _sw(frame, u, 0.0)
			var props: Dictionary = {"drop_on_self": true}
			props.merge(_trigger_props(frame, drop, 0.0, u - 3.7, 0.0, 5.4, 3.2, 3.0))
			_station_enemy(frame, &"armchair", drop, 0.0, props, [&"prop_armchair", [C_ENEMY_ARMCHAIR]])


func _exhibition_spot_ok(spot: Vector2, band: int, floor_y: float) -> bool:
	for station: Dictionary in stations:
		if station["band"] != band:
			continue
		var corners: Array[Vector2] = [_sv(station, -0.8, -2.2), _sv(station, STATION_LENGTH + 0.8, 2.2)]
		if Rect2(corners[0], Vector2.ZERO).expand(corners[1]).has_point(spot):
			return false
	for checkpoint: Dictionary in CHECKPOINTS:
		if checkpoint["band"] == band and Vector2(checkpoint["x"] as float, checkpoint["z"] as float).distance_to(spot) < 2.6:
			return false
	return _spot_free(spot, Vector2(0.45, 0.45), floor_y)


func _exhibition_item(band: int, item: int, pos: Vector3, yaw: float, along: Vector2) -> void:
	var along_yaw: float = atan2(-along.y, along.x)
	match band:
		0: # Wohnen
			match item % 5:
				0:
					prop_armchair(pos, yaw, C_ENEMY_ARMCHAIR)
				1:
					prop_floor_lamp(pos, C_MUSTARD)
				2:
					prop_recliner_static(pos, yaw, C_ENEMY_RECLINER)
				3:
					prop_plant(pos, 1.2, C_TEAL)
				_:
					prop_armchair(pos, yaw, _fabric_soft(item))
		1: # Küche & Essen
			match item % 4:
				0:
					prop_stool(pos, 0.72, C_ENEMY_STOOL)
				1:
					prop_folding_chair(pos, yaw, C_ENEMY_FOLDING)
				2:
					prop_plant(pos, 1.0, C_MUSTARD)
				_:
					prop_stool(pos, 0.72, C_ENEMY_STOOL)
		2: # Schlafen
			match item % 4:
				0:
					prop_nightstand(pos, yaw)
				1:
					prop_armchair(pos, yaw, C_ENEMY_ARMCHAIR)
				2:
					prop_dresser(pos, yaw, 0.8)
				_:
					prop_recliner_static(pos, yaw, C_ENEMY_RECLINER)
		3: # Büro & Kinder
			match item % 4:
				0:
					prop_office_chair(pos, yaw)
				1:
					prop_filing_cabinet(pos, yaw)
				2:
					prop_office_chair(pos, yaw)
				_:
					prop_folding_chair(pos, yaw, C_ENEMY_FOLDING)
		_: # Lager & Bistro
			match item % 4:
				0:
					prop_box_pile(pos, yaw, 2, 1)
				1:
					prop_stool(pos, 0.72, C_ENEMY_STOOL)
				2:
					prop_cart(pos, along_yaw)
				_:
					prop_folding_chair(pos, yaw, C_ENEMY_FOLDING)


# --- Hilfsfunktionen der Gassen

## Gassen-Koordinaten (u, v) -> Welt (x, z).
func _sv(station: Dictionary, u: float, v: float) -> Vector2:
	return (station["origin"] as Vector2) + (station["along"] as Vector2) * u + (station["across"] as Vector2) * v


func _sw(station: Dictionary, u: float, v: float) -> Vector3:
	var point: Vector2 = _sv(station, u, v)
	return Vector3(point.x, station["y"] as float, point.y)


## Drehung, mit der ein Möbel auf Seite `side` (Vorderseite = lokal -Z) zum Teppich blickt.
func _face_carpet_yaw(station: Dictionary, side: float) -> float:
	var across: Vector2 = station["across"]
	return atan2(across.x * side, across.y * side)


## Drehung, bei der lokal +X entlang des Wegs zeigt (für Regale/Theken).
func _along_yaw(station: Dictionary) -> float:
	var along: Vector2 = station["along"]
	return atan2(-along.y, along.x)


func _side_free(station: Dictionary, side: float) -> bool:
	return (station["side_free"] as Dictionary)[int(side)]


## Trigger-Box in Gassen-Koordinaten (Mitte u/v, Länge entlang, Breite quer) -> lokale Gegner-Exports.
func _trigger_props(station: Dictionary, enemy_pos: Vector3, enemy_yaw: float, u: float, v: float,
		size_along: float, size_across: float, height: float) -> Dictionary:
	var basis_inv: Basis = Basis(Vector3.UP, enemy_yaw).inverse()
	var offset: Vector3 = basis_inv * (_sw(station, u, v) - enemy_pos)
	offset.y = height * 0.5
	var along: Vector2 = station["along"]
	var local_along: Vector3 = basis_inv * Vector3(along.x, 0.0, along.y)
	var size: Vector3 = Vector3(
		absf(local_along.x) * size_along + absf(local_along.z) * size_across, height,
		absf(local_along.z) * size_along + absf(local_along.x) * size_across)
	return {"trigger_offset": offset, "trigger_size": size}


func _station_enemy(_station: Dictionary, kind: StringName, pos: Vector3, yaw: float, props: Dictionary, visual: Array) -> void:
	var all_props: Dictionary = props.duplicate()
	all_props["visual_builder"] = visual[0]
	all_props["visual_args"] = visual[1]
	request_enemy(kind, pos, yaw, "", [], all_props)


func _price_tag(furniture_pos: Vector3, yaw: float, text: String) -> void:
	begin_decor(furniture_pos + Basis(Vector3.UP, yaw) * Vector3(0.8, 0.72, -0.55), yaw)
	add_box(Vector3.ZERO, Vector3(0.34, 0.2, 0.03), C_CREAM)
	add_label(text, Vector3(0.0, 0.0, -0.02), PI, 0.0035, C_CHARCOAL, C_CREAM, 72)
	end_prop()


# ---------------------------------------------------------------- Tor, Ausgang, Wegmarkierung

func _build_gate_and_exit() -> void:
	# Eingangstor am Ladeneingang: niedriger Rahmen (verdeckt nichts), Begrüssung als Fussmatte.
	var gate_pos: Vector3 = Vector3(-29.0, 0.0, 7.5)
	var gate_yaw: float = PI * 0.5
	begin_prop("StartGate", gate_pos, gate_yaw)
	col_box(Vector3(0.0, 1.2, -2.4), Vector3(0.36, 2.4, 0.36))
	col_box(Vector3(0.0, 1.2, 2.4), Vector3(0.36, 2.4, 0.36))
	add_box(Vector3(0.0, 1.2, -2.4), Vector3(0.36, 2.4, 0.36), C_WOOD, Tex.WOOD)
	add_box(Vector3(0.0, 1.2, 2.4), Vector3(0.36, 2.4, 0.36), C_WOOD, Tex.WOOD)
	add_box(Vector3(0.0, 2.55, 0.0), Vector3(0.4, 0.3, 5.16), C_NAVY)
	add_box(Vector3(0.0, 2.55, 0.0), Vector3(0.42, 0.12, 5.0), C_MUSTARD)
	add_label("EINGANG", Vector3(-0.22, 2.55, 0.0), -PI * 0.5, 0.0045, C_WHITE, C_NAVY.darkened(0.5), 64, 0.0, 3.0)
	end_prop()
	begin_decor(Vector3(-29.0, 0.0, 9.4), 0.0)
	add_box(Vector3(0.0, 0.012, 0.0), Vector3(4.0, 0.02, 2.4), C_NAVY)
	add_box(Vector3(0.0, 0.02, 0.0), Vector3(3.8, 0.02, 2.2), C_MUSTARD.darkened(0.1))
	add_box(Vector3(0.0, 0.028, 0.0), Vector3(3.6, 0.02, 2.0), C_NAVY)
	add_label("WILLKOMMEN", Vector3(0.0, 0.05, -0.3), 0.0, 0.008, C_WHITE, C_NAVY.darkened(0.5), 100, -PI * 0.5, 3.3)
	add_label("folgt dem Weg!  -  Notausgang ganz oben", Vector3(0.0, 0.05, 0.45), 0.0, 0.0042, C_MUSTARD, C_NAVY.darkened(0.5), 72, -PI * 0.5, 3.3)
	end_prop()
	# Notausgang: Öffnung in der Nordwand mit Vorraum und Tageslicht.
	var y: float = band_y(4)
	var door_left: float = EXIT_X - DOOR_WIDTH * 0.5
	var door_right: float = EXIT_X + DOOR_WIDTH * 0.5
	var recess_z: float = NORTH_EDGE - WALL_THICKNESS - 1.5
	solid_box("ExitHallFloor", Vector3(EXIT_X, y - 0.5, NORTH_EDGE - 2.25), Vector3(DOOR_WIDTH, 1.0, 4.5), C_WHITE)
	solid_box("ExitHallWestWall", Vector3(door_left - 0.25, y + 2.0, recess_z), Vector3(0.5, 6.0, 3.0 + WALL_THICKNESS), C_WALL)
	solid_box("ExitHallEastWall", Vector3(door_right + 0.25, y + 2.0, recess_z), Vector3(0.5, 6.0, 3.0 + WALL_THICKNESS), C_WALL)
	solid_box("ExitHallBackWall", Vector3(EXIT_X, y + 2.0, NORTH_EDGE - WALL_THICKNESS - 3.25), Vector3(DOOR_WIDTH + 1.0, 6.0, 0.5), C_WALL)
	begin_decor(Vector3(EXIT_X, y + 1.4, NORTH_EDGE - WALL_THICKNESS - 2.95), 0.0)
	add_box(Vector3.ZERO, Vector3(DOOR_WIDTH - 0.2, 2.8, 0.05), Color(1.0, 0.98, 0.9), Tex.GLOW)
	end_prop()
	add_omni(Vector3(EXIT_X, y + 2.0, NORTH_EDGE - 1.5), Color(0.8, 1.0, 0.85), 8.0, 1.2)
	begin_decor(Vector3(EXIT_X, y + 3.2, NORTH_EDGE + 0.1), 0.0)
	add_box(Vector3.ZERO, Vector3(3.2, 0.7, 0.1), Color(0.1, 0.65, 0.3), Tex.GLOW)
	end_prop()
	add_label("NOTAUSGANG", Vector3(EXIT_X, y + 3.2, NORTH_EDGE + 0.2), 0.0, 0.0085, Color.WHITE, Color(0.0, 0.3, 0.1), 80, 0.0, 2.9)
	add_label("→ EXIT", Vector3(EXIT_X, y + 2.65, NORTH_EDGE + 0.2), 0.0, 0.006, Color(0.7, 1.0, 0.75), Color(0.0, 0.3, 0.1), 70, 0.0, 2.9)
	# Ausgangs-Trigger
	var exit_area: Area3D = Area3D.new()
	exit_area.name = "ExitZone"
	exit_area.collision_layer = 0
	exit_area.collision_mask = 1
	exit_area.position = Vector3(EXIT_X, y + 1.2, NORTH_EDGE - 1.2)
	exit_area.set_script(EXIT_SCRIPT)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(DOOR_WIDTH, 2.6, 2.4)
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.shape = shape
	exit_area.add_child(shape_node)
	add_child(exit_area)


func _route_world_points() -> void:
	route_points.clear()
	for band_index: int in range(ROUTES.size()):
		var floor_y: float = band_y(band_index)
		var polyline: Array = ROUTES[band_index]
		for point: Vector2 in polyline:
			route_points.append(Vector3(point.x, floor_y, point.y))
		if band_index < LINKS.size():
			var link: Dictionary = LINKS[band_index]
			route_points.append(Vector3(link["x"] as float, band_y(band_index + 1), link["top"] as float))


func _build_route_markings() -> void:
	_route_world_points()
	var runner_color: Color = Color(0.99, 0.84, 0.5)
	var edge_color: Color = Color(0.95, 0.62, 0.28)
	for band_index: int in range(ROUTES.size()):
		var floor_y: float = band_y(band_index)
		var polyline: Array = ROUTES[band_index]
		for index: int in range(polyline.size() - 1):
			var a: Vector2 = polyline[index]
			var b: Vector2 = polyline[index + 1]
			var delta: Vector2 = b - a
			var length: float = delta.length()
			var yaw: float = atan2(-delta.y, delta.x)
			var center: Vector3 = Vector3((a.x + b.x) * 0.5, floor_y + 0.012, (a.y + b.y) * 0.5)
			add_box(center, Vector3(length + 2.0, 0.024, 2.0), edge_color, Tex.NONE, yaw)
			add_box(center + Vector3(0.0, 0.006, 0.0), Vector3(length + 1.8, 0.024, 1.7), runner_color, Tex.NONE, yaw)


func _build_checkpoints() -> void:
	for data: Dictionary in CHECKPOINTS:
		var checkpoint: Area3D = Area3D.new()
		checkpoint.name = "Checkpoint_%s" % (data["name"] as String)
		checkpoint.collision_layer = 0
		checkpoint.collision_mask = 1
		checkpoint.position = Vector3(data["x"] as float, band_y(data["band"] as int), data["z"] as float)
		checkpoint.set_script(CHECKPOINT_SCRIPT)
		checkpoint.set("checkpoint_name", data["name"])
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(5.0, 2.0, 5.0)
		var shape_node: CollisionShape3D = CollisionShape3D.new()
		shape_node.shape = shape
		shape_node.position = Vector3(0.0, 1.0, 0.0)
		checkpoint.add_child(shape_node)
		add_child(checkpoint)


# ---------------------------------------------------------------- Navigation & Gegner

func _bake_navigation() -> void:
	var nav_mesh: NavigationMesh = NavigationMesh.new()
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_max_climb = 0.25
	nav_mesh.agent_max_slope = 45.0
	nav_mesh.region_min_size = 1.0
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 1
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, self)
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion"
	add_child(nav_region)
	NavigationServer3D.bake_from_source_geometry_data_async(nav_mesh, source, _on_navigation_baked.bind(nav_mesh))


func _on_navigation_baked(nav_mesh: NavigationMesh) -> void:
	nav_region.navigation_mesh = nav_mesh
	nav_ready = true
	navigation_ready.emit()


func _spawn_enemies() -> void:
	for request: Dictionary in enemy_requests:
		var kind: StringName = request["kind"]
		if not ENEMY_SCENES.has(kind):
			push_warning("Unbekannter Gegnertyp: %s" % kind)
			continue
		var scene_path: String = ENEMY_SCENES[kind]
		if not ResourceLoader.exists(scene_path):
			push_warning("Gegner-Szene fehlt: %s" % scene_path)
			continue
		var scene: PackedScene = load(scene_path) as PackedScene
		var enemy: Node3D = scene.instantiate() as Node3D
		enemy.position = request["position"] as Vector3
		enemy.rotation.y = request["yaw"] as float
		var props: Dictionary = request.get("props", {})
		for property: String in props.keys():
			enemy.set(property, props[property])
		add_child(enemy)
		enemy_nodes.append(enemy)


## Für Tests/Debugging: Geometrie, Weg und Gegner als Daten.
func debug_dump() -> Dictionary:
	var boxes: Array = []
	for entry: Dictionary in colliders:
		var bounds: AABB = entry["aabb"] as AABB
		boxes.append([entry["name"], bounds.position.x, bounds.position.y, bounds.position.z, bounds.size.x, bounds.size.y, bounds.size.z, entry["id"]])
	var enemies: Array = []
	for request: Dictionary in enemy_requests:
		var pos: Vector3 = request["position"] as Vector3
		enemies.append([str(request["kind"]), pos.x, pos.y, pos.z])
	var route: Array = []
	for point: Vector3 in route_points:
		route.append([point.x, point.y, point.z])
	return {"boxes": boxes, "enemies": enemies, "route": route}
