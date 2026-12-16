extends "res://level_kit.gd"
## Möbel- und Dekobausteine des Möbelhauses. Alle Funktionen arbeiten mit Welt-Koordinaten:
## `pos` = Mitte der Grundfläche auf dem Boden, `yaw` = Drehung um Y (Vorderseite = -Z).

const C_WALL: Color = Color(0.88, 0.82, 0.72)
const C_WALL_DARK: Color = Color(0.78, 0.7, 0.58)
const C_WOOD_LIGHT: Color = Color(0.9, 0.74, 0.5)
const C_WOOD: Color = Color(0.74, 0.52, 0.3)
const C_WOOD_DARK: Color = Color(0.42, 0.28, 0.17)
const C_WHITE: Color = Color(0.95, 0.94, 0.9)
const C_CREAM: Color = Color(0.96, 0.9, 0.76)
const C_CHARCOAL: Color = Color(0.2, 0.21, 0.24)
const C_METAL: Color = Color(0.6, 0.63, 0.66)
const C_TEAL: Color = Color(0.2, 0.5, 0.5)
const C_MUSTARD: Color = Color(0.93, 0.72, 0.22)
const C_CORAL: Color = Color(0.89, 0.4, 0.28)
const C_NAVY: Color = Color(0.15, 0.27, 0.46)
const C_SAGE: Color = Color(0.56, 0.69, 0.52)
const C_PLUM: Color = Color(0.5, 0.3, 0.46)
const C_SKY: Color = Color(0.55, 0.78, 0.92)
const C_LEAF: Color = Color(0.24, 0.5, 0.28)
const C_LEAF_LIGHT: Color = Color(0.4, 0.66, 0.3)
const C_CARDBOARD: Color = Color(0.74, 0.58, 0.38)
const C_ORANGE_RACK: Color = Color(0.93, 0.5, 0.15)
const C_BLUE_RACK: Color = Color(0.2, 0.36, 0.7)

# Gegner-Zwillinge: dieselben Farben wie die Gegner-Szenen, damit sie sich tarnen.
const C_ENEMY_CHAIR: Color = Color(0.08, 0.24, 0.62)
const C_ENEMY_SOFA: Color = Color(0.24, 0.43, 0.42)
const C_ENEMY_ARMCHAIR: Color = Color(0.48, 0.16, 0.12)
const C_ENEMY_FOLDING: Color = Color(0.62, 0.16, 0.12)
const C_ENEMY_STOOL: Color = Color(0.83, 0.48, 0.12)
const C_ENEMY_RECLINER: Color = Color(0.45, 0.28, 0.5)
const C_ENEMY_MORTAR: Color = Color(0.85, 0.62, 0.18)

const FABRICS: Array[Color] = [
	Color(0.78, 0.36, 0.26),
	Color(0.27, 0.5, 0.67),
	Color(0.84, 0.68, 0.34),
	Color(0.4, 0.58, 0.44),
	Color(0.62, 0.42, 0.6),
	Color(0.86, 0.82, 0.72),
]
const BOOK_COLORS: Array[Color] = [
	Color(0.8, 0.3, 0.25), Color(0.25, 0.45, 0.65), Color(0.9, 0.75, 0.3),
	Color(0.35, 0.6, 0.4), Color(0.9, 0.88, 0.8), Color(0.45, 0.3, 0.5),
]

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Von den Möbel-Vorlagen befüllt: Gegner, die an ihrem Platz "getarnt" starten.
var enemy_requests: Array[Dictionary] = []


func _vb(center: Vector3, size: Vector3, color: Color, tex: int = Tex.NONE) -> void:
	add_box(center, size, color, tex)


func _cb(center: Vector3, size: Vector3) -> void:
	col_box(center, size)


func _pick(colors: Array[Color]) -> Color:
	return colors[rng.randi_range(0, colors.size() - 1)]


## Meldet einen Gegner an: Position/Drehung in Vorlagen-Koordinaten, kind = Szenenname.
func request_enemy(
	kind: StringName,
	local_pos: Vector3,
	local_yaw: float,
	price: String = "",
	patrol: Array[Vector3] = [],
	props: Dictionary = {}
) -> void:
	var world: Vector3 = _prop_xf * local_pos
	if _suppressed or is_reserved(world):
		return
	enemy_requests.append({
		"kind": kind,
		"position": world,
		"yaw": local_yaw + _prop_yaw,
		"price": price,
		"patrol": patrol,
		"props": props, # Export-Werte, die vor add_child gesetzt werden (Trigger, Aussehen …)
	})


# ---------------------------------------------------------------- Sitzmöbel

func prop_sofa(pos: Vector3, yaw: float, length: float, color: Color, accent: Color = C_CREAM) -> void:
	begin_prop("Sofa", pos, yaw)
	var half: float = length * 0.5
	for leg_x: float in [-half + 0.12, half - 0.12]:
		for leg_z: float in [-0.34, 0.34]:
			_vb(Vector3(leg_x, 0.06, leg_z), Vector3(0.09, 0.12, 0.09), C_WOOD_DARK)
	_vb(Vector3(0.0, 0.3, 0.0), Vector3(length, 0.36, 0.95), color, Tex.FABRIC)
	_vb(Vector3(0.0, 0.78, 0.36), Vector3(length, 0.6, 0.23), color, Tex.FABRIC)
	for arm_x: float in [-half + 0.11, half - 0.11]:
		_vb(Vector3(arm_x, 0.64, 0.0), Vector3(0.22, 0.32, 0.95), color.darkened(0.08), Tex.FABRIC)
	var cushions: int = maxi(int(round(length / 0.85)), 1)
	var cushion_width: float = (length - 0.5) / float(cushions)
	for index: int in range(cushions):
		var cushion_x: float = -half + 0.25 + cushion_width * (float(index) + 0.5)
		_vb(Vector3(cushion_x, 0.54, -0.06), Vector3(cushion_width - 0.04, 0.12, 0.72), color.lightened(0.1), Tex.FABRIC)
		add_box(Vector3(cushion_x, 0.9, 0.2), Vector3(cushion_width - 0.06, 0.44, 0.14), color.lightened(0.05), Tex.FABRIC, 0.0, Vector3(-0.22, 0.0, 0.0))
	add_box(Vector3(half - 0.45, 0.72, 0.0), Vector3(0.42, 0.4, 0.14), accent, Tex.FABRIC, 0.5, Vector3(-0.3, 0.0, 0.1))
	_cb(Vector3(0.0, 0.3, 0.0), Vector3(length, 0.6, 0.95))
	_cb(Vector3(0.0, 0.8, 0.36), Vector3(length, 0.5, 0.23))
	end_prop()


func prop_armchair(pos: Vector3, yaw: float, color: Color) -> void:
	begin_prop("Armchair", pos, yaw)
	for leg_x: float in [-0.4, 0.4]:
		for leg_z: float in [-0.35, 0.35]:
			_vb(Vector3(leg_x, 0.06, leg_z), Vector3(0.09, 0.12, 0.09), C_WOOD_DARK)
	_vb(Vector3(0.0, 0.3, 0.0), Vector3(1.0, 0.36, 0.95), color, Tex.FABRIC)
	_vb(Vector3(0.0, 0.84, 0.36), Vector3(1.0, 0.72, 0.23), color, Tex.FABRIC)
	for arm_x: float in [-0.42, 0.42]:
		_vb(Vector3(arm_x, 0.62, 0.0), Vector3(0.2, 0.3, 0.95), color.darkened(0.1), Tex.FABRIC)
	_vb(Vector3(0.0, 0.54, -0.06), Vector3(0.6, 0.12, 0.7), color.lightened(0.1), Tex.FABRIC)
	_cb(Vector3(0.0, 0.3, 0.0), Vector3(1.0, 0.6, 0.95))
	_cb(Vector3(0.0, 0.85, 0.36), Vector3(1.0, 0.7, 0.23))
	end_prop()


func prop_recliner_static(pos: Vector3, yaw: float, color: Color) -> void:
	begin_prop("Recliner", pos, yaw)
	_vb(Vector3(0.0, 0.1, 0.0), Vector3(0.9, 0.2, 0.9), C_CHARCOAL)
	_vb(Vector3(0.0, 0.4, -0.05), Vector3(1.0, 0.4, 0.95), color, Tex.FABRIC)
	add_box(Vector3(0.0, 0.85, 0.4), Vector3(1.0, 0.95, 0.25), color, Tex.FABRIC, 0.0, Vector3(0.28, 0.0, 0.0))
	_vb(Vector3(0.0, 0.3, -0.7), Vector3(0.7, 0.2, 0.4), color.darkened(0.12), Tex.FABRIC)
	for arm_x: float in [-0.46, 0.46]:
		_vb(Vector3(arm_x, 0.62, -0.05), Vector3(0.2, 0.28, 0.9), color.darkened(0.1), Tex.FABRIC)
	_cb(Vector3(0.0, 0.4, -0.15), Vector3(1.0, 0.8, 1.3))
	_cb(Vector3(0.0, 0.95, 0.45), Vector3(1.0, 0.7, 0.3))
	end_prop()


func prop_dining_chair(pos: Vector3, yaw: float, color: Color) -> void:
	begin_prop("DiningChair", pos, yaw)
	for leg_x: float in [-0.19, 0.19]:
		for leg_z: float in [-0.19, 0.19]:
			_vb(Vector3(leg_x, 0.22, leg_z), Vector3(0.05, 0.44, 0.05), C_WOOD)
	_vb(Vector3(0.0, 0.46, 0.0), Vector3(0.46, 0.06, 0.46), color, Tex.FABRIC)
	_vb(Vector3(0.0, 0.8, 0.21), Vector3(0.44, 0.5, 0.05), C_WOOD)
	_vb(Vector3(0.0, 0.8, 0.205), Vector3(0.3, 0.32, 0.06), color, Tex.FABRIC)
	_cb(Vector3(0.0, 0.25, 0.0), Vector3(0.46, 0.5, 0.46))
	_cb(Vector3(0.0, 0.82, 0.21), Vector3(0.44, 0.5, 0.06))
	end_prop()


func prop_office_chair(pos: Vector3, yaw: float, color: Color = C_ENEMY_CHAIR) -> void:
	begin_prop("OfficeChair", pos, yaw)
	_vb(Vector3(0.0, 0.62, 0.0), Vector3(0.62, 0.1, 0.6), color, Tex.FABRIC)
	_vb(Vector3(0.0, 1.0, 0.3), Vector3(0.58, 0.6, 0.1), color, Tex.FABRIC)
	add_cylinder(Vector3(0.0, 0.2, 0.0), 0.05, 0.05, 0.42, C_CHARCOAL, Tex.NONE, 6)
	for index: int in range(5):
		var angle: float = TAU * float(index) / 5.0
		var arm_dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		add_box(arm_dir * 0.2 + Vector3(0.0, 0.14, 0.0), Vector3(0.4, 0.04, 0.05), C_CHARCOAL, Tex.NONE, -angle)
		_vb(arm_dir * 0.38 + Vector3(0.0, 0.06, 0.0), Vector3(0.08, 0.1, 0.08), C_METAL)
	_cb(Vector3(0.0, 0.3, 0.0), Vector3(0.6, 0.6, 0.6))
	_cb(Vector3(0.0, 1.0, 0.3), Vector3(0.58, 0.6, 0.1))
	end_prop()


func prop_stool(pos: Vector3, height: float, color: Color) -> void:
	begin_prop("BarStool", pos)
	add_cylinder(Vector3(0.0, 0.0, 0.0), 0.3, 0.3, 0.05, C_CHARCOAL, Tex.NONE, 10)
	add_cylinder(Vector3(0.0, 0.05, 0.0), 0.06, 0.06, height - 0.12, C_METAL, Tex.NONE, 6)
	add_cylinder(Vector3(0.0, height - 0.08, 0.0), 0.26, 0.26, 0.1, color, Tex.FABRIC, 10)
	col_cylinder(Vector3.ZERO, 0.28, height)
	end_prop()


func prop_folding_chair(pos: Vector3, yaw: float, color: Color) -> void:
	begin_prop("FoldingChair", pos, yaw)
	for leg_x: float in [-0.2, 0.2]:
		add_box(Vector3(leg_x, 0.22, -0.12), Vector3(0.04, 0.5, 0.04), C_METAL, Tex.NONE, 0.0, Vector3(0.22, 0.0, 0.0))
		add_box(Vector3(leg_x, 0.22, 0.12), Vector3(0.04, 0.5, 0.04), C_METAL, Tex.NONE, 0.0, Vector3(-0.22, 0.0, 0.0))
	_vb(Vector3(0.0, 0.45, 0.0), Vector3(0.44, 0.04, 0.42), color)
	_vb(Vector3(0.0, 0.78, 0.2), Vector3(0.42, 0.34, 0.03), color)
	_cb(Vector3(0.0, 0.25, 0.0), Vector3(0.44, 0.5, 0.42))
	_cb(Vector3(0.0, 0.78, 0.2), Vector3(0.42, 0.34, 0.04))
	end_prop()


# ---------------------------------------------------------------- Tische & Ablagen

func prop_table(pos: Vector3, yaw: float, width: float, depth: float, height: float, top_color: Color = C_WOOD_LIGHT) -> void:
	begin_prop("Table", pos, yaw)
	_vb(Vector3(0.0, height - 0.04, 0.0), Vector3(width, 0.08, depth), top_color, Tex.WOOD)
	for leg_x: float in [-width * 0.5 + 0.1, width * 0.5 - 0.1]:
		for leg_z: float in [-depth * 0.5 + 0.1, depth * 0.5 - 0.1]:
			_vb(Vector3(leg_x, (height - 0.08) * 0.5, leg_z), Vector3(0.07, height - 0.08, 0.07), C_WOOD_DARK)
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth))
	end_prop()


func prop_round_table(pos: Vector3, radius: float, height: float, top_color: Color = C_WHITE) -> void:
	begin_prop("RoundTable", pos)
	add_cylinder(Vector3(0.0, height - 0.06, 0.0), radius, radius, 0.06, top_color, Tex.NONE, 14)
	add_cylinder(Vector3(0.0, 0.0, 0.0), 0.25, 0.25, 0.05, C_CHARCOAL, Tex.NONE, 8)
	add_cylinder(Vector3(0.0, 0.05, 0.0), 0.06, 0.06, height - 0.11, C_METAL, Tex.NONE, 6)
	col_cylinder(Vector3.ZERO, radius, height)
	end_prop()


func prop_nightstand(pos: Vector3, yaw: float) -> void:
	begin_prop("Nightstand", pos, yaw)
	_vb(Vector3(0.0, 0.26, 0.0), Vector3(0.5, 0.52, 0.42), C_WOOD_LIGHT, Tex.WOOD)
	_vb(Vector3(0.0, 0.34, -0.215), Vector3(0.42, 0.18, 0.02), C_WOOD)
	_vb(Vector3(0.0, 0.34, -0.23), Vector3(0.14, 0.03, 0.02), C_MUSTARD)
	_cb(Vector3(0.0, 0.26, 0.0), Vector3(0.5, 0.52, 0.42))
	end_prop()


func prop_dresser(pos: Vector3, yaw: float, width: float = 1.4) -> void:
	begin_prop("Dresser", pos, yaw)
	_vb(Vector3(0.0, 0.45, 0.0), Vector3(width, 0.9, 0.5), C_WOOD_LIGHT, Tex.WOOD)
	for row: int in range(3):
		_vb(Vector3(0.0, 0.18 + 0.28 * row, -0.255), Vector3(width - 0.12, 0.24, 0.02), C_WOOD)
		_vb(Vector3(0.0, 0.18 + 0.28 * row, -0.27), Vector3(0.2, 0.04, 0.02), C_MUSTARD)
	_cb(Vector3(0.0, 0.45, 0.0), Vector3(width, 0.9, 0.5))
	end_prop()


func prop_tv_unit(pos: Vector3, yaw: float, width: float = 2.0) -> void:
	begin_prop("TVUnit", pos, yaw)
	_vb(Vector3(0.0, 0.25, 0.0), Vector3(width, 0.5, 0.46), C_WOOD_DARK, Tex.WOOD)
	for door: int in range(3):
		var door_x: float = -width * 0.33 + width * 0.33 * door
		_vb(Vector3(door_x, 0.25, -0.235), Vector3(width * 0.3, 0.4, 0.02), C_WOOD)
	_vb(Vector3(0.0, 0.56, 0.0), Vector3(0.5, 0.06, 0.25), C_CHARCOAL)
	_vb(Vector3(0.0, 1.05, 0.0), Vector3(1.3, 0.76, 0.07), C_CHARCOAL)
	add_box(Vector3(0.0, 1.05, -0.04), Vector3(1.22, 0.68, 0.02), Color(0.4, 0.75, 0.95), Tex.GLOW)
	_cb(Vector3(0.0, 0.25, 0.0), Vector3(width, 0.5, 0.46))
	_cb(Vector3(0.0, 1.0, 0.0), Vector3(1.3, 0.8, 0.12))
	end_prop()


func prop_bookcase(pos: Vector3, yaw: float, width: float, height: float, filled: bool = true) -> void:
	begin_prop("Bookcase", pos, yaw)
	_vb(Vector3(0.0, height * 0.5, 0.2), Vector3(width, height, 0.04), C_WOOD_DARK)
	for side: float in [-1.0, 1.0]:
		_vb(Vector3(side * (width * 0.5 - 0.025), height * 0.5, 0.0), Vector3(0.05, height, 0.42), C_WOOD, Tex.WOOD)
	var shelf_count: int = int(height / 0.42)
	for shelf: int in range(shelf_count + 1):
		var shelf_y: float = 0.05 + shelf * (height - 0.1) / float(shelf_count)
		_vb(Vector3(0.0, shelf_y, 0.0), Vector3(width - 0.05, 0.04, 0.42), C_WOOD, Tex.WOOD)
		if not filled or shelf == shelf_count:
			continue
		var cursor: float = -width * 0.5 + 0.1
		while cursor < width * 0.5 - 0.2:
			var run: int = rng.randi_range(2, 5)
			var book_height: float = rng.randf_range(0.22, 0.34)
			var book_color: Color = _pick(BOOK_COLORS)
			if rng.randf() < 0.18:
				_vb(Vector3(cursor + 0.1, shelf_y + 0.1, 0.0), Vector3(0.2, 0.16, 0.26), C_CARDBOARD)
				cursor += 0.26
				continue
			for _book: int in range(run):
				if cursor > width * 0.5 - 0.12:
					break
				_vb(Vector3(cursor + 0.025, shelf_y + 0.02 + book_height * 0.5, 0.02), Vector3(0.045, book_height, 0.24), book_color)
				cursor += 0.05
			cursor += rng.randf_range(0.0, 0.14)
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, 0.42))
	end_prop()


func prop_wardrobe(pos: Vector3, yaw: float, width: float, height: float, color: Color = C_WHITE) -> void:
	begin_prop("Wardrobe", pos, yaw)
	_vb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, 0.62), color)
	var doors: int = maxi(int(round(width / 0.55)), 2)
	var door_width: float = width / float(doors)
	for door: int in range(doors):
		var door_x: float = -width * 0.5 + door_width * (float(door) + 0.5)
		_vb(Vector3(door_x, height * 0.5, -0.32), Vector3(door_width - 0.03, height - 0.1, 0.03), color.darkened(0.05))
		var handle_side: float = 0.35 if door % 2 == 0 else -0.35
		_vb(Vector3(door_x + handle_side * door_width * 0.5, height * 0.5, -0.35), Vector3(0.04, 0.5, 0.04), C_METAL)
	_vb(Vector3(0.0, height + 0.03, 0.0), Vector3(width + 0.06, 0.06, 0.66), C_WOOD_LIGHT, Tex.WOOD)
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height + 0.06, 0.64))
	end_prop()


func prop_mirror(pos: Vector3, yaw: float) -> void:
	begin_prop("Mirror", pos, yaw)
	_vb(Vector3(0.0, 0.95, 0.0), Vector3(0.7, 1.7, 0.05), C_WOOD)
	_vb(Vector3(0.0, 0.95, -0.03), Vector3(0.6, 1.6, 0.02), C_SKY.lightened(0.3), Tex.GLOW)
	_cb(Vector3(0.0, 0.95, 0.0), Vector3(0.7, 1.7, 0.1))
	end_prop()


# ---------------------------------------------------------------- Betten, Teppiche, Pflanzen

func prop_bed(pos: Vector3, yaw: float, width: float, length: float, linen: Color) -> void:
	begin_prop("Bed", pos, yaw)
	_vb(Vector3(0.0, 0.2, 0.0), Vector3(width, 0.3, length), C_WOOD, Tex.WOOD)
	_vb(Vector3(0.0, 0.46, -0.04), Vector3(width - 0.1, 0.22, length - 0.2), C_WHITE)
	_vb(Vector3(0.0, 0.6, -length * 0.18), Vector3(width - 0.06, 0.12, length * 0.58), linen, Tex.FABRIC)
	_vb(Vector3(0.0, 0.67, -length * 0.46), Vector3(width - 0.06, 0.05, 0.28), linen.darkened(0.15), Tex.FABRIC)
	_vb(Vector3(0.0, 0.7, length * 0.5 - 0.04), Vector3(width, 1.0, 0.08), C_WOOD_DARK, Tex.WOOD)
	var pillow_count: int = 2 if width > 1.2 else 1
	var pillow_width: float = (width - 0.2) / float(pillow_count)
	for index: int in range(pillow_count):
		var pillow_x: float = -width * 0.5 + 0.1 + pillow_width * (float(index) + 0.5)
		add_box(Vector3(pillow_x, 0.66, length * 0.5 - 0.35), Vector3(pillow_width - 0.06, 0.14, 0.42), C_CREAM, Tex.FABRIC, 0.0, Vector3(0.0, 0.0, 0.0))
	_cb(Vector3(0.0, 0.3, 0.0), Vector3(width, 0.6, length))
	_cb(Vector3(0.0, 0.7, length * 0.5 - 0.04), Vector3(width, 1.0, 0.08))
	end_prop()


func prop_bunk_bed(pos: Vector3, yaw: float, linen: Color) -> void:
	begin_prop("BunkBed", pos, yaw)
	for post_x: float in [-0.5, 0.5]:
		for post_z: float in [-0.95, 0.95]:
			_vb(Vector3(post_x, 0.95, post_z), Vector3(0.08, 1.9, 0.08), C_WOOD_DARK)
	for level: int in range(2):
		var level_y: float = 0.3 + level * 1.0
		_vb(Vector3(0.0, level_y, 0.0), Vector3(1.0, 0.1, 2.0), C_WOOD, Tex.WOOD)
		_vb(Vector3(0.0, level_y + 0.15, 0.0), Vector3(0.9, 0.18, 1.88), C_WHITE)
		_vb(Vector3(0.0, level_y + 0.26, -0.3), Vector3(0.9, 0.08, 1.1), linen if level == 0 else linen.lightened(0.15), Tex.FABRIC)
		_vb(Vector3(0.0, level_y + 0.3, 0.8), Vector3(0.6, 0.12, 0.34), C_CREAM, Tex.FABRIC)
	_vb(Vector3(0.0, 1.62, -0.95), Vector3(1.0, 0.3, 0.05), C_WOOD)
	for rung: int in range(4):
		_vb(Vector3(0.56, 0.3 + rung * 0.38, -0.3), Vector3(0.04, 0.05, 0.4), C_WOOD)
	_cb(Vector3(0.0, 0.95, 0.0), Vector3(1.12, 1.9, 2.0))
	end_prop()


func prop_rug(pos: Vector3, yaw: float, width: float, depth: float, base: Color, border: Color) -> void:
	begin_decor(pos, yaw)
	_vb(Vector3(0.0, 0.015, 0.0), Vector3(width, 0.03, depth), border, Tex.FABRIC)
	_vb(Vector3(0.0, 0.025, 0.0), Vector3(width - 0.3, 0.03, depth - 0.3), base, Tex.FABRIC)
	_vb(Vector3(0.0, 0.035, 0.0), Vector3(width * 0.55, 0.03, depth * 0.45), border.lerp(base, 0.4), Tex.FABRIC)
	end_prop()


func prop_plant(pos: Vector3, scale: float = 1.0, pot_color: Color = C_CORAL) -> void:
	begin_prop("Plant", pos)
	add_cylinder(Vector3.ZERO, 0.22 * scale, 0.3 * scale, 0.5 * scale, pot_color, Tex.NONE, 8)
	add_cylinder(Vector3(0.0, 0.5 * scale, 0.0), 0.03, 0.03, 0.4 * scale, C_WOOD_DARK, Tex.NONE, 5)
	add_sphere(Vector3(0.0, 1.0 * scale, 0.0), Vector3(0.42, 0.4, 0.42) * scale, C_LEAF, Tex.NONE, 4, 8)
	add_sphere(Vector3(0.18 * scale, 1.28 * scale, 0.05 * scale), Vector3(0.3, 0.3, 0.3) * scale, C_LEAF_LIGHT, Tex.NONE, 4, 8)
	add_sphere(Vector3(-0.2 * scale, 0.82 * scale, -0.1 * scale), Vector3(0.28, 0.26, 0.28) * scale, C_LEAF_LIGHT, Tex.NONE, 3, 7)
	col_cylinder(Vector3.ZERO, 0.3 * scale, 1.2 * scale)
	end_prop()


func prop_floor_lamp(pos: Vector3, shade: Color = C_MUSTARD, lit: bool = true) -> void:
	begin_prop("FloorLamp", pos)
	add_cylinder(Vector3.ZERO, 0.2, 0.2, 0.05, C_CHARCOAL, Tex.NONE, 8)
	add_cylinder(Vector3(0.0, 0.05, 0.0), 0.025, 0.025, 1.45, C_CHARCOAL, Tex.NONE, 5)
	add_cylinder(Vector3(0.0, 1.35, 0.0), 0.3, 0.2, 0.34, shade, Tex.NONE, 9)
	add_cylinder(Vector3(0.0, 1.33, 0.0), 0.28, 0.28, 0.02, Color(1.0, 0.92, 0.7), Tex.GLOW, 9)
	col_cylinder(Vector3.ZERO, 0.2, 1.7)
	if lit:
		add_omni(Vector3(0.0, 1.5, 0.0), Color(1.0, 0.86, 0.6), 6.5, 0.9)
	end_prop()


func prop_table_lamp(local_center: Vector3, shade: Color = C_CREAM) -> void:
	add_cylinder(local_center, 0.08, 0.08, 0.06, C_WOOD_DARK, Tex.NONE, 6)
	add_cylinder(local_center + Vector3(0.0, 0.06, 0.0), 0.12, 0.08, 0.22, shade, Tex.GLOW, 8)


# ---------------------------------------------------------------- Küche

func prop_kitchen_run(pos: Vector3, yaw: float, length: float, door_color: Color, with_uppers: bool = true) -> void:
	begin_prop("KitchenRun", pos, yaw)
	_vb(Vector3(0.0, 0.46, 0.0), Vector3(length, 0.84, 0.6), C_WHITE)
	_vb(Vector3(0.0, 0.07, -0.31), Vector3(length - 0.04, 0.12, 0.02), C_CHARCOAL)
	var doors: int = maxi(int(round(length / 0.6)), 1)
	var door_width: float = length / float(doors)
	for door: int in range(doors):
		var door_x: float = -length * 0.5 + door_width * (float(door) + 0.5)
		_vb(Vector3(door_x, 0.46, -0.31), Vector3(door_width - 0.03, 0.72, 0.02), door_color)
		_vb(Vector3(door_x, 0.74, -0.33), Vector3(0.14, 0.025, 0.025), C_METAL)
	_vb(Vector3(0.0, 0.89, -0.02), Vector3(length + 0.04, 0.06, 0.68), C_WOOD_LIGHT, Tex.WOOD)
	_cb(Vector3(0.0, 0.46, 0.0), Vector3(length, 0.92, 0.64))
	if with_uppers:
		_vb(Vector3(0.0, 1.78, 0.14), Vector3(length, 0.8, 0.34), C_WHITE)
		for door: int in range(doors):
			var door_x: float = -length * 0.5 + door_width * (float(door) + 0.5)
			_vb(Vector3(door_x, 1.78, -0.04), Vector3(door_width - 0.03, 0.74, 0.02), door_color.lightened(0.05))
			_vb(Vector3(door_x, 1.5, -0.06), Vector3(0.14, 0.025, 0.025), C_METAL)
		_cb(Vector3(0.0, 1.78, 0.14), Vector3(length, 0.8, 0.34))
	end_prop()


func prop_fridge(pos: Vector3, yaw: float) -> void:
	begin_prop("Fridge", pos, yaw)
	_vb(Vector3(0.0, 0.95, 0.0), Vector3(0.78, 1.9, 0.7), C_METAL.lightened(0.25))
	_vb(Vector3(0.0, 1.25, -0.36), Vector3(0.74, 1.2, 0.03), C_METAL.lightened(0.35))
	_vb(Vector3(0.0, 0.45, -0.36), Vector3(0.74, 0.8, 0.03), C_METAL.lightened(0.3))
	_vb(Vector3(0.3, 1.2, -0.39), Vector3(0.04, 0.5, 0.03), C_CHARCOAL)
	_vb(Vector3(0.3, 0.55, -0.39), Vector3(0.04, 0.4, 0.03), C_CHARCOAL)
	_cb(Vector3(0.0, 0.95, 0.0), Vector3(0.78, 1.9, 0.7))
	end_prop()


func prop_stove(pos: Vector3, yaw: float) -> void:
	begin_prop("Stove", pos, yaw)
	_vb(Vector3(0.0, 0.46, 0.0), Vector3(0.62, 0.84, 0.6), C_METAL.lightened(0.2))
	_vb(Vector3(0.0, 0.42, -0.31), Vector3(0.5, 0.4, 0.02), C_CHARCOAL)
	_vb(Vector3(0.0, 0.91, 0.0), Vector3(0.64, 0.04, 0.62), C_CHARCOAL)
	for burner: Vector2 in [Vector2(-0.15, -0.12), Vector2(0.15, -0.12), Vector2(-0.15, 0.14), Vector2(0.15, 0.14)]:
		add_cylinder(Vector3(burner.x, 0.93, burner.y), 0.09, 0.09, 0.015, C_METAL, Tex.NONE, 8)
	_vb(Vector3(0.0, 1.95, 0.2), Vector3(0.7, 0.3, 0.4), C_METAL.lightened(0.15))
	_vb(Vector3(0.0, 2.3, 0.28), Vector3(0.22, 0.45, 0.2), C_METAL)
	_cb(Vector3(0.0, 0.46, 0.0), Vector3(0.62, 0.92, 0.6))
	end_prop()


func prop_kitchen_island(pos: Vector3, yaw: float, length: float, door_color: Color) -> void:
	begin_prop("KitchenIsland", pos, yaw)
	_vb(Vector3(0.0, 0.46, 0.0), Vector3(length, 0.84, 0.9), door_color)
	_vb(Vector3(0.0, 0.46, -0.455), Vector3(length - 0.1, 0.1, 0.02), C_CHARCOAL)
	_vb(Vector3(0.0, 0.89, 0.0), Vector3(length + 0.1, 0.07, 1.0), C_WOOD_LIGHT, Tex.WOOD)
	_vb(Vector3(-length * 0.25, 0.94, 0.0), Vector3(0.5, 0.03, 0.4), C_METAL)
	_vb(Vector3(length * 0.2, 0.97, 0.05), Vector3(0.36, 0.08, 0.28), C_CORAL)
	_cb(Vector3(0.0, 0.46, 0.0), Vector3(length, 0.92, 0.9))
	end_prop()


# ---------------------------------------------------------------- Büro, Bad, Kinder

func prop_desk(pos: Vector3, yaw: float, width: float = 1.6) -> void:
	begin_prop("Desk", pos, yaw)
	_vb(Vector3(0.0, 0.73, 0.0), Vector3(width, 0.05, 0.75), C_WOOD_LIGHT, Tex.WOOD)
	_vb(Vector3(-width * 0.5 + 0.2, 0.36, 0.0), Vector3(0.38, 0.72, 0.7), C_WHITE)
	_vb(Vector3(width * 0.5 - 0.04, 0.36, 0.0), Vector3(0.05, 0.72, 0.7), C_WHITE)
	_vb(Vector3(0.1, 0.94, 0.15), Vector3(0.62, 0.38, 0.04), C_CHARCOAL)
	add_box(Vector3(0.1, 0.94, 0.12), Vector3(0.56, 0.32, 0.02), Color(0.55, 0.78, 0.95), Tex.GLOW)
	_vb(Vector3(0.1, 0.78, 0.15), Vector3(0.1, 0.06, 0.1), C_CHARCOAL)
	_vb(Vector3(0.1, 0.77, -0.15), Vector3(0.44, 0.02, 0.15), C_CHARCOAL.lightened(0.1))
	_vb(Vector3(-width * 0.5 + 0.2, 0.82, -0.05), Vector3(0.22, 0.12, 0.28), C_CORAL)
	_cb(Vector3(0.0, 0.37, 0.0), Vector3(width, 0.75, 0.75))
	_cb(Vector3(0.1, 0.96, 0.15), Vector3(0.62, 0.4, 0.06))
	end_prop()


func prop_filing_cabinet(pos: Vector3, yaw: float, color: Color = C_METAL) -> void:
	begin_prop("FilingCabinet", pos, yaw)
	_vb(Vector3(0.0, 0.65, 0.0), Vector3(0.5, 1.3, 0.6), color)
	for drawer: int in range(3):
		_vb(Vector3(0.0, 0.2 + drawer * 0.4, -0.305), Vector3(0.44, 0.34, 0.02), color.darkened(0.12))
		_vb(Vector3(0.0, 0.3 + drawer * 0.4, -0.325), Vector3(0.16, 0.03, 0.02), C_CHARCOAL)
	_cb(Vector3(0.0, 0.65, 0.0), Vector3(0.5, 1.3, 0.6))
	end_prop()


func prop_whiteboard(pos: Vector3, yaw: float) -> void:
	begin_prop("Whiteboard", pos, yaw)
	_vb(Vector3(0.0, 1.45, 0.0), Vector3(2.0, 1.1, 0.06), C_METAL)
	_vb(Vector3(0.0, 1.45, -0.035), Vector3(1.9, 1.0, 0.02), C_WHITE)
	_vb(Vector3(-0.4, 1.55, -0.05), Vector3(0.7, 0.04, 0.02), C_CORAL)
	_vb(Vector3(0.2, 1.4, -0.05), Vector3(0.9, 0.04, 0.02), C_NAVY)
	_vb(Vector3(0.0, 0.5, 0.15), Vector3(0.04, 1.0, 0.04), C_METAL)
	_cb(Vector3(0.0, 1.45, 0.0), Vector3(2.0, 1.1, 0.12))
	end_prop()


func prop_bathtub(pos: Vector3, yaw: float) -> void:
	begin_prop("Bathtub", pos, yaw)
	_vb(Vector3(0.0, 0.3, 0.0), Vector3(1.7, 0.6, 0.8), C_WHITE)
	_vb(Vector3(0.0, 0.62, 0.0), Vector3(1.5, 0.02, 0.6), Color(0.55, 0.8, 0.95), Tex.GLOW)
	_vb(Vector3(0.6, 0.85, 0.3), Vector3(0.05, 0.4, 0.05), C_METAL)
	_cb(Vector3(0.0, 0.3, 0.0), Vector3(1.7, 0.6, 0.8))
	end_prop()


func prop_vanity(pos: Vector3, yaw: float) -> void:
	begin_prop("Vanity", pos, yaw)
	_vb(Vector3(0.0, 0.4, 0.0), Vector3(1.0, 0.8, 0.5), C_WHITE)
	_vb(Vector3(0.0, 0.82, 0.0), Vector3(1.04, 0.04, 0.54), C_WOOD_LIGHT, Tex.WOOD)
	_vb(Vector3(0.0, 0.85, 0.0), Vector3(0.44, 0.03, 0.34), Color(0.8, 0.9, 0.95))
	_vb(Vector3(0.0, 1.5, 0.23), Vector3(0.8, 0.9, 0.04), C_WOOD)
	_vb(Vector3(0.0, 1.5, 0.2), Vector3(0.72, 0.82, 0.02), C_SKY.lightened(0.3), Tex.GLOW)
	_cb(Vector3(0.0, 0.4, 0.0), Vector3(1.0, 0.8, 0.5))
	_cb(Vector3(0.0, 1.5, 0.23), Vector3(0.8, 0.9, 0.06))
	end_prop()


func prop_toy_blocks(pos: Vector3, yaw: float) -> void:
	begin_prop("ToyBlocks", pos, yaw)
	var palette: Array[Color] = [C_CORAL, C_MUSTARD, C_TEAL, C_SKY]
	_vb(Vector3(-0.2, 0.15, 0.0), Vector3(0.3, 0.3, 0.3), palette[0])
	_vb(Vector3(0.2, 0.15, 0.05), Vector3(0.3, 0.3, 0.3), palette[1])
	add_box(Vector3(0.0, 0.45, 0.02), Vector3(0.3, 0.3, 0.3), palette[2], Tex.NONE, 0.4)
	_vb(Vector3(0.0, 0.7, 0.02), Vector3(0.24, 0.2, 0.24), palette[3])
	_cb(Vector3(0.0, 0.3, 0.0), Vector3(0.75, 0.6, 0.4))
	end_prop()


func prop_play_tent(pos: Vector3, yaw: float, color_a: Color, color_b: Color) -> void:
	begin_prop("PlayTent", pos, yaw)
	var profile: PackedVector2Array = PackedVector2Array([
		Vector2(-0.95, 0.0), Vector2(0.0, 1.5), Vector2(0.95, 0.0),
	])
	add_prism(profile, -0.95, 0.95, color_a, Tex.FABRIC)
	add_prism(PackedVector2Array([Vector2(-0.4, 0.0), Vector2(0.0, 0.7), Vector2(0.4, 0.0)]), -0.96, 0.96, color_b, Tex.NONE)
	col_prism(profile, -0.95, 0.95)
	end_prop()


func prop_ball_pit(pos: Vector3, size: Vector2) -> void:
	begin_prop("BallPit", pos)
	var rim: float = 0.12
	_vb(Vector3(0.0, 0.22, -size.y * 0.5 + rim * 0.5), Vector3(size.x, 0.44, rim), C_TEAL)
	_vb(Vector3(0.0, 0.22, size.y * 0.5 - rim * 0.5), Vector3(size.x, 0.44, rim), C_TEAL)
	_vb(Vector3(-size.x * 0.5 + rim * 0.5, 0.22, 0.0), Vector3(rim, 0.44, size.y - rim * 2.0), C_TEAL)
	_vb(Vector3(size.x * 0.5 - rim * 0.5, 0.22, 0.0), Vector3(rim, 0.44, size.y - rim * 2.0), C_TEAL)
	_vb(Vector3(0.0, 0.18, 0.0), Vector3(size.x - 0.2, 0.1, size.y - 0.2), C_SKY)
	var palette: Array[Color] = [C_CORAL, C_MUSTARD, C_SKY, C_SAGE, C_PLUM]
	for _ball: int in range(26):
		var ball_pos: Vector3 = Vector3(
			rng.randf_range(-size.x * 0.5 + 0.3, size.x * 0.5 - 0.3),
			0.3,
			rng.randf_range(-size.y * 0.5 + 0.3, size.y * 0.5 - 0.3)
		)
		add_sphere(ball_pos, Vector3(0.14, 0.14, 0.14), _pick(palette), Tex.NONE, 3, 5)
	_cb(Vector3(0.0, 0.22, 0.0), Vector3(size.x, 0.44, size.y))
	end_prop()


# ---------------------------------------------------------------- Lager, Kasse, Bistro

func prop_pallet_rack(pos: Vector3, yaw: float, length: float, height: float, loaded: bool = true) -> void:
	begin_prop("PalletRack", pos, yaw)
	var bays: int = maxi(int(round(length / 2.4)), 1)
	var bay_width: float = length / float(bays)
	for post: int in range(bays + 1):
		var post_x: float = -length * 0.5 + bay_width * post
		for post_z: float in [-0.5, 0.5]:
			_vb(Vector3(post_x, height * 0.5, post_z), Vector3(0.1, height, 0.1), C_BLUE_RACK)
	var levels: int = int(height / 1.35)
	for level: int in range(levels):
		var level_y: float = 0.25 + level * 1.3
		for post_z: float in [-0.5, 0.5]:
			_vb(Vector3(0.0, level_y + 0.1, post_z), Vector3(length, 0.14, 0.07), C_ORANGE_RACK)
		_vb(Vector3(0.0, level_y + 0.03, 0.0), Vector3(length - 0.1, 0.03, 0.96), C_WOOD_DARK, Tex.WOOD)
		if not loaded:
			continue
		for bay: int in range(bays):
			var bay_x: float = -length * 0.5 + bay_width * (float(bay) + 0.5)
			if rng.randf() < 0.15:
				continue
			var box_count: int = rng.randi_range(2, 3)
			for slot: int in range(box_count):
				var slot_width: float = (bay_width - 0.2) / float(box_count)
				var box_height: float = rng.randf_range(0.55, 1.0)
				var box_color: Color = C_CARDBOARD.lerp(_pick(FABRICS), rng.randf_range(0.0, 0.18))
				_vb(
					Vector3(bay_x - bay_width * 0.5 + 0.1 + slot_width * (float(slot) + 0.5), level_y + 0.15 + box_height * 0.5, 0.0),
					Vector3(slot_width - 0.06, box_height, 0.82),
					box_color
				)
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, 1.1))
	end_prop()


func prop_shelf_run(pos: Vector3, yaw: float, length: float, height: float, style: int, depth: float = 0.9) -> void:
	## Hohes Lagerregal-Element (Raumteiler). style: 0 Kartons, 1 Bücher/Deko, 2 Stoffe, 3 Körbe & Vasen.
	begin_prop("ShelfRun", pos, yaw)
	var bays: int = maxi(int(round(length / 1.2)), 1)
	var bay_width: float = length / float(bays)
	var shelf_count: int = maxi(int(height / 0.62), 3)
	# Rückwand, Böden und Pfosten bewusst NICHT bündig (sonst Z-Fighting): Pfosten stehen
	# vorne/hinten 1 cm über, Böden und Rückwand sind etwas kürzer als das Regal.
	_vb(Vector3(0.0, height * 0.5, depth * 0.5 - 0.025), Vector3(length - 0.03, height - 0.01, 0.04), C_WOOD_DARK)
	for post: int in range(bays + 1):
		var post_x: float = -length * 0.5 + bay_width * post
		_vb(Vector3(post_x, height * 0.5, 0.0), Vector3(0.07, height, depth + 0.02), C_WHITE if style % 2 == 0 else C_WOOD_LIGHT, Tex.WOOD if style % 2 == 1 else Tex.NONE)
	for level: int in range(shelf_count + 1):
		var level_y: float = 0.08 + level * (height - 0.12) / float(shelf_count)
		_vb(Vector3(0.0, level_y, -0.005), Vector3(length - 0.02, 0.05, depth - 0.03), C_WOOD_LIGHT, Tex.WOOD)
		if level == shelf_count:
			continue
		var slot_height: float = (height - 0.12) / float(shelf_count) - 0.08
		for bay: int in range(bays):
			var bay_x: float = -length * 0.5 + bay_width * (float(bay) + 0.5)
			_fill_shelf_bay(Vector3(bay_x, level_y + 0.025, 0.0), bay_width - 0.12, slot_height, depth - 0.1, style)
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))
	end_prop()


func _fill_shelf_bay(base: Vector3, width: float, slot_height: float, depth: float, style: int) -> void:
	var roll: float = rng.randf()
	if roll < 0.12:
		return
	match style:
		0:
			var count: int = rng.randi_range(1, 3)
			for index: int in range(count):
				var box_width: float = width / float(count)
				var box_height: float = minf(rng.randf_range(0.25, 0.5), slot_height)
				_vb(
					base + Vector3(-width * 0.5 + box_width * (float(index) + 0.5), box_height * 0.5, 0.0),
					Vector3(box_width - 0.05, box_height, depth * 0.9),
					C_CARDBOARD.lerp(_pick(FABRICS), rng.randf_range(0.0, 0.25))
				)
		1:
			var cursor: float = -width * 0.5 + 0.04
			while cursor < width * 0.5 - 0.1:
				var book_height: float = minf(rng.randf_range(0.22, 0.4), slot_height)
				var color: Color = _pick(BOOK_COLORS)
				for _book: int in range(rng.randi_range(2, 4)):
					if cursor > width * 0.5 - 0.06:
						break
					_vb(base + Vector3(cursor + 0.025, book_height * 0.5, 0.0), Vector3(0.05, book_height, depth * 0.7), color)
					cursor += 0.05
				cursor += 0.05
		2:
			var stack_height: float = 0.0
			var color_b: Color = _pick(FABRICS)
			while stack_height < slot_height - 0.12:
				var layer: float = rng.randf_range(0.08, 0.14)
				_vb(base + Vector3(0.0, stack_height + layer * 0.5, 0.0), Vector3(width * 0.8, layer, depth * 0.8), color_b.lerp(_pick(FABRICS), 0.3), Tex.FABRIC)
				stack_height += layer
		_:
			if rng.randf() < 0.5:
				var basket_height: float = minf(0.3, slot_height)
				_vb(base + Vector3(0.0, basket_height * 0.5, 0.0), Vector3(width * 0.6, basket_height, depth * 0.7), C_WOOD, Tex.WOOD)
			else:
				var vase_color: Color = _pick(FABRICS)
				var vase_height: float = minf(rng.randf_range(0.2, 0.4), slot_height)
				add_cylinder(base + Vector3(-width * 0.2, 0.0, 0.0), 0.08, 0.05, vase_height, vase_color, Tex.NONE, 7)
				add_cylinder(base + Vector3(width * 0.2, 0.0, 0.0), 0.06, 0.09, vase_height * 0.8, C_CREAM, Tex.NONE, 7)


func prop_box_pile(pos: Vector3, yaw: float, columns: int, rows: int) -> void:
	begin_prop("BoxPile", pos, yaw)
	var max_height: float = 0.0
	for column: int in range(columns):
		var stack: int = rng.randi_range(1, rows)
		var height: float = 0.0
		for _level: int in range(stack):
			var box_height: float = rng.randf_range(0.34, 0.5)
			_vb(
				Vector3(column * 0.62 - columns * 0.31 + 0.31, height + box_height * 0.5, rng.randf_range(-0.03, 0.03)),
				Vector3(0.58, box_height, 0.6),
				C_CARDBOARD.lerp(C_WOOD_LIGHT, rng.randf_range(0.0, 0.3))
			)
			height += box_height
		max_height = maxf(max_height, height)
	_cb(Vector3(0.0, max_height * 0.5, 0.0), Vector3(columns * 0.62, max_height, 0.64))
	end_prop()


func prop_pallet(pos: Vector3, yaw: float, load_height: float = 0.0) -> void:
	begin_prop("Pallet", pos, yaw)
	for slat: int in range(3):
		_vb(Vector3(-0.45 + slat * 0.45, 0.07, 0.0), Vector3(0.14, 0.14, 1.0), C_WOOD, Tex.WOOD)
	_vb(Vector3(0.0, 0.16, 0.0), Vector3(1.2, 0.04, 1.0), C_WOOD_LIGHT, Tex.WOOD)
	if load_height > 0.0:
		_vb(Vector3(0.0, 0.18 + load_height * 0.5, 0.0), Vector3(1.1, load_height, 0.9), C_CARDBOARD)
		_vb(Vector3(0.0, 0.18 + load_height + 0.01, 0.0), Vector3(1.12, 0.02, 0.92), C_WHITE)
	_cb(Vector3(0.0, (0.18 + load_height) * 0.5, 0.0), Vector3(1.2, 0.18 + load_height, 1.0))
	end_prop()


func prop_cart(pos: Vector3, yaw: float) -> void:
	begin_prop("ShoppingCart", pos, yaw)
	_vb(Vector3(0.0, 0.22, 0.0), Vector3(0.62, 0.04, 0.95), C_METAL)
	for side: float in [-1.0, 1.0]:
		_vb(Vector3(side * 0.31, 0.55, 0.0), Vector3(0.03, 0.62, 0.95), C_METAL)
		_vb(Vector3(side * 0.3, 0.15, -0.38), Vector3(0.06, 0.12, 0.06), C_CHARCOAL)
		_vb(Vector3(side * 0.3, 0.15, 0.38), Vector3(0.06, 0.12, 0.06), C_CHARCOAL)
	_vb(Vector3(0.0, 0.55, 0.47), Vector3(0.62, 0.62, 0.03), C_METAL)
	_vb(Vector3(0.0, 0.62, -0.47), Vector3(0.62, 0.45, 0.03), C_METAL)
	_vb(Vector3(0.0, 0.98, 0.5), Vector3(0.62, 0.05, 0.05), C_CORAL)
	_cb(Vector3(0.0, 0.5, 0.0), Vector3(0.66, 0.72, 0.98))
	end_prop()


func prop_counter(pos: Vector3, yaw: float, length: float, color: Color, depth: float = 0.8) -> void:
	begin_prop("Counter", pos, yaw)
	_vb(Vector3(0.0, 0.5, 0.0), Vector3(length, 1.0, depth), color)
	_vb(Vector3(0.0, 1.03, 0.0), Vector3(length + 0.1, 0.07, depth + 0.1), C_WOOD_LIGHT, Tex.WOOD)
	_vb(Vector3(0.0, 0.5, -depth * 0.5 - 0.01), Vector3(length - 0.2, 0.7, 0.02), color.lightened(0.12))
	_cb(Vector3(0.0, 0.52, 0.0), Vector3(length, 1.05, depth))
	end_prop()


func prop_register(pos: Vector3, yaw: float) -> void:
	begin_prop("CashRegister", pos, yaw)
	_vb(Vector3(0.0, 0.5, 0.0), Vector3(1.6, 1.0, 0.8), C_TEAL)
	_vb(Vector3(0.0, 1.03, 0.0), Vector3(1.7, 0.06, 0.9), C_WHITE)
	_vb(Vector3(-0.2, 1.3, 0.1), Vector3(0.42, 0.34, 0.05), C_CHARCOAL)
	add_box(Vector3(-0.2, 1.3, 0.07), Vector3(0.36, 0.28, 0.02), Color(0.5, 0.95, 0.6), Tex.GLOW)
	_vb(Vector3(0.45, 1.09, 0.0), Vector3(0.5, 0.06, 0.6), C_CHARCOAL)
	_cb(Vector3(0.0, 0.52, 0.0), Vector3(1.7, 1.05, 0.9))
	end_prop()


func prop_conveyor(pos: Vector3, yaw: float, length: float) -> void:
	begin_prop("Conveyor", pos, yaw)
	_vb(Vector3(0.0, 0.42, 0.0), Vector3(length, 0.84, 0.7), C_WHITE)
	_vb(Vector3(0.0, 0.86, 0.0), Vector3(length - 0.1, 0.04, 0.55), C_CHARCOAL)
	_vb(Vector3(0.0, 0.9, 0.0), Vector3(length - 0.1, 0.03, 0.04), C_MUSTARD)
	_cb(Vector3(0.0, 0.44, 0.0), Vector3(length, 0.88, 0.7))
	end_prop()


func prop_barrier_post(pos: Vector3) -> void:
	begin_prop("BarrierPost", pos)
	add_cylinder(Vector3.ZERO, 0.2, 0.2, 0.05, C_METAL, Tex.NONE, 8)
	add_cylinder(Vector3(0.0, 0.05, 0.0), 0.04, 0.04, 0.95, C_METAL, Tex.NONE, 6)
	add_sphere(Vector3(0.0, 1.03, 0.0), Vector3(0.07, 0.07, 0.07), C_MUSTARD, Tex.NONE, 3, 5)
	col_cylinder(Vector3.ZERO, 0.12, 1.05)
	end_prop()


func prop_planter_barrier(pos: Vector3, yaw: float, length: float) -> void:
	## Niedriger Pflanzkasten, trennt Bereiche ab.
	begin_prop("PlanterBox", pos, yaw)
	_vb(Vector3(0.0, 0.4, 0.0), Vector3(length, 0.8, 0.8), C_WOOD, Tex.WOOD)
	_vb(Vector3(0.0, 0.8, 0.0), Vector3(length - 0.1, 0.04, 0.7), Color(0.28, 0.2, 0.14))
	var bushes: int = maxi(int(length / 0.9), 1)
	for bush: int in range(bushes):
		var bush_x: float = -length * 0.5 + length / float(bushes) * (float(bush) + 0.5)
		add_sphere(Vector3(bush_x, 1.0, 0.0), Vector3(0.45, 0.32, 0.4), _pick([C_LEAF, C_LEAF_LIGHT]), Tex.NONE, 3, 7)
	_cb(Vector3(0.0, 0.5, 0.0), Vector3(length, 1.0, 0.8))
	end_prop()


## Hängelampe über dem Gang (Schirm unten bei 2.6 m, Kabel nach oben). Reine Deko ohne Kollision.
func prop_pendant_lamp(pos: Vector3, shade: Color = C_MUSTARD) -> void:
	begin_decor(pos, 0.0)
	add_cylinder(Vector3(0.0, 2.88, 0.0), 0.012, 0.012, 0.9, C_CHARCOAL, Tex.NONE, 4)
	add_cylinder(Vector3(0.0, 3.76, 0.0), 0.09, 0.09, 0.04, C_CHARCOAL, Tex.NONE, 8)
	add_cylinder(Vector3(0.0, 2.6, 0.0), 0.34, 0.07, 0.3, shade, Tex.NONE, 12)
	add_cylinder(Vector3(0.0, 2.84, 0.0), 0.07, 0.07, 0.05, C_CHARCOAL, Tex.NONE, 8)
	add_sphere(Vector3(0.0, 2.63, 0.0), Vector3(0.09, 0.07, 0.09), Color(1.0, 0.95, 0.75), Tex.GLOW, 4, 8)
	end_prop()


# ---------------------------------------------------------------- Gangwände (ein System pro Ebene)
## Alle Gangwand-Elemente: Ursprung = Bodenmitte, Front (-Z) zeigt zum Gang, Breite entlang X.
## Nebeneinander gestellt ergeben gleiche Elemente eine durchgehende, ruhige Wand.

## Wohnen: gestrichene Ausstellungswand mit Sockelleiste, Abdeckleiste und Wanddeko.
## deco: 0 Bild, 1 Wandregal, 2 Wandleuchte, 3 zwei kleine Bilder, sonst leer.
func prop_partition_wall(pos: Vector3, yaw: float, width: float, height: float, depth: float, color: Color, deco: int) -> void:
	begin_prop("PartitionWall", pos, yaw)
	_vb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth), color)
	_vb(Vector3(0.0, 0.055, 0.0), Vector3(width + 0.004, 0.11, depth + 0.03), C_WHITE)
	_vb(Vector3(0.0, height + 0.02, 0.0), Vector3(width + 0.006, 0.04, depth + 0.05), C_WHITE)
	var front: float = -depth * 0.5
	match deco:
		0:
			var accent: Color = FABRICS[absi(int(pos.x * 7.0 + pos.z * 3.0)) % FABRICS.size()]
			_vb(Vector3(0.0, 1.45, front - 0.02), Vector3(minf(width - 0.3, 0.9), 0.65, 0.03), C_WOOD_DARK)
			_vb(Vector3(0.0, 1.45, front - 0.04), Vector3(minf(width - 0.3, 0.9) - 0.1, 0.55, 0.02), C_CREAM)
			_vb(Vector3(-0.12, 1.4, front - 0.055), Vector3(0.3, 0.3, 0.02), accent)
			_vb(Vector3(0.14, 1.5, front - 0.06), Vector3(0.22, 0.24, 0.02), accent.lightened(0.35))
		1:
			_vb(Vector3(0.0, 1.3, front - 0.12), Vector3(minf(width - 0.2, 1.0), 0.04, 0.24), C_WOOD_LIGHT, Tex.WOOD)
			add_cylinder(Vector3(-0.25, 1.32, front - 0.12), 0.06, 0.04, 0.24, C_TEAL.lightened(0.2), Tex.NONE, 7)
			add_cylinder(Vector3(-0.08, 1.32, front - 0.12), 0.045, 0.06, 0.16, C_CREAM, Tex.NONE, 7)
			for book: int in range(4):
				_vb(Vector3(0.14 + book * 0.05, 1.43, front - 0.12), Vector3(0.04, 0.22, 0.17), BOOK_COLORS[book % BOOK_COLORS.size()])
		2:
			_vb(Vector3(0.0, 1.75, front - 0.03), Vector3(0.12, 0.2, 0.05), C_CHARCOAL)
			add_cylinder(Vector3(0.0, 1.8, front - 0.12), 0.09, 0.06, 0.16, C_CREAM, Tex.GLOW, 8)
		3:
			for side: float in [-1.0, 1.0]:
				_vb(Vector3(side * 0.24, 1.5, front - 0.02), Vector3(0.36, 0.44, 0.03), C_WHITE)
				_vb(Vector3(side * 0.24, 1.5, front - 0.04), Vector3(0.28, 0.36, 0.02), (C_SAGE if side < 0.0 else C_SKY).darkened(0.1))
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height + 0.04, depth))
	end_prop()


## Küche: durchgehende Küchenzeile (Unterschränke, Arbeitsplatte, Fliesenspiegel, Oberschränke).
## variant: 0 normal, 1 Spüle, 2 Kochfeld, 3 Kühlschrank-Hochschrank, 4 Backofen-Hochschrank.
func prop_kitchen_wall(pos: Vector3, yaw: float, width: float, front: Color, variant: int) -> void:
	begin_prop("KitchenWall", pos, yaw)
	var depth: float = 0.62
	var back: float = depth * 0.5
	var height: float = 2.3
	_vb(Vector3(0.0, height * 0.5, back - 0.03), Vector3(width, height, 0.06), C_CREAM.lightened(0.3), Tex.TILE)
	if variant >= 3:
		var tower: Color = C_METAL.lightened(0.15) if variant == 3 else front
		_vb(Vector3(0.0, 1.1, 0.02), Vector3(width - 0.01, 2.2, depth - 0.06), tower)
		if variant == 3:
			_vb(Vector3(0.0, 1.5, -back + 0.005), Vector3(width - 0.02, 0.012, 0.02), C_CHARCOAL)
			_vb(Vector3(-0.08, 1.25, -back - 0.01), Vector3(0.03, 0.6, 0.04), C_CHARCOAL)
			_vb(Vector3(0.08, 1.25, -back - 0.01), Vector3(0.03, 0.6, 0.04), C_CHARCOAL)
		else:
			_vb(Vector3(0.0, 1.2, -back - 0.005), Vector3(width - 0.14, 0.55, 0.03), C_CHARCOAL)
			_vb(Vector3(0.0, 1.25, -back - 0.02), Vector3(width - 0.3, 0.3, 0.02), Color(0.35, 0.3, 0.28), Tex.GLOW)
			_vb(Vector3(0.0, 0.5, -back - 0.01), Vector3(width * 0.5, 0.03, 0.04), C_METAL)
		_vb(Vector3(0.0, 2.22, 0.0), Vector3(width, 0.04, depth), C_WHITE)
	else:
		_vb(Vector3(0.0, 0.05, 0.03), Vector3(width, 0.1, depth - 0.1), C_CHARCOAL)
		_vb(Vector3(0.0, 0.48, 0.0), Vector3(width - 0.01, 0.76, depth - 0.04), front)
		var doors: int = maxi(int(round(width / 0.6)), 1)
		for door: int in range(doors):
			var door_x: float = -width * 0.5 + width / float(doors) * (float(door) + 0.5)
			_vb(Vector3(door_x, 0.76, -back + 0.005), Vector3(width / float(doors) * 0.4, 0.025, 0.03), C_METAL)
		_vb(Vector3(0.0, 0.89, -0.01), Vector3(width + 0.002, 0.04, depth + 0.02), C_WOOD_DARK, Tex.WOOD)
		match variant:
			1:
				_vb(Vector3(0.0, 0.915, -0.04), Vector3(0.5, 0.012, 0.38), C_METAL.lightened(0.2))
				add_cylinder(Vector3(0.0, 0.91, 0.18), 0.02, 0.02, 0.3, C_METAL, Tex.NONE, 6)
			2:
				_vb(Vector3(0.0, 0.915, -0.03), Vector3(0.56, 0.012, 0.46), C_CHARCOAL.darkened(0.3))
			_:
				add_cylinder(Vector3(0.2, 0.91, 0.05), 0.07, 0.07, 0.22, C_WOOD, Tex.WOOD, 8)
		_vb(Vector3(0.0, 1.82, back - 0.2), Vector3(width - 0.01, 0.72, 0.34), front)
		_vb(Vector3(0.0, 1.48, back - 0.2), Vector3(width - 0.05, 0.02, 0.3), C_CREAM, Tex.GLOW)
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth))
	end_prop()


## Schlafen: Einbau-Kleiderschrankwand (schmale Türen, jede dritte Tür verspiegelt, Kranzleiste).
func prop_wardrobe_wall(pos: Vector3, yaw: float, width: float, finish: Color, index: int) -> void:
	begin_prop("WardrobeWall", pos, yaw)
	var depth: float = 0.6
	var height: float = 2.15
	_vb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth), finish)
	var doors: int = maxi(int(round(width / 0.5)), 1)
	var door_width: float = width / float(doors)
	for door: int in range(doors):
		var door_x: float = -width * 0.5 + door_width * (float(door) + 0.5)
		var mirrored: bool = (index * doors + door) % 3 == 1
		var panel: Color = C_SKY.lightened(0.45) if mirrored else finish.darkened(0.04)
		_vb(Vector3(door_x, height * 0.5 + 0.02, -depth * 0.5 - 0.012), Vector3(door_width - 0.02, height - 0.12, 0.024), panel, Tex.GLOW if mirrored else Tex.NONE)
		if not mirrored:
			var handle_x: float = door_x + (door_width * 0.5 - 0.07) * (1.0 if door % 2 == 0 else -1.0)
			_vb(Vector3(handle_x, 1.05, -depth * 0.5 - 0.035), Vector3(0.025, 0.3, 0.025), C_METAL)
	_vb(Vector3(0.0, 0.04, -0.01), Vector3(width + 0.003, 0.08, depth + 0.01), finish.darkened(0.25))
	_vb(Vector3(0.0, height + 0.03, -0.01), Vector3(width + 0.004, 0.06, depth + 0.05), finish.darkened(0.12))
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height + 0.06, depth))
	end_prop()


## Büro & Kinder: weisses Würfelregal mit farbigen Boxen, Ordnern und Spielzeug.
func prop_cube_shelf(pos: Vector3, yaw: float, width: float, height: float, frame: Color, index: int) -> void:
	begin_prop("CubeShelf", pos, yaw)
	var depth: float = 0.42
	var columns: int = maxi(int(round(width / 0.4)), 1)
	var rows: int = maxi(int(round(height / 0.38)), 1)
	var cell_w: float = width / float(columns)
	var cell_h: float = height / float(rows)
	_vb(Vector3(0.0, height * 0.5, depth * 0.5 - 0.015), Vector3(width - 0.01, height - 0.01, 0.03), frame.darkened(0.08))
	for column: int in range(columns + 1):
		_vb(Vector3(-width * 0.5 + cell_w * column, height * 0.5, -0.005), Vector3(0.035, height, depth), frame)
	for row: int in range(rows + 1):
		_vb(Vector3(0.0, cell_h * row, -0.006), Vector3(width + 0.03, 0.035, depth + 0.002), frame)
	var box_colors: Array[Color] = [C_CORAL, C_TEAL.lightened(0.15), C_MUSTARD, C_SAGE, C_SKY.darkened(0.1), C_PLUM.lightened(0.2)]
	for row: int in range(rows):
		for column: int in range(columns):
			var cx: float = -width * 0.5 + cell_w * (float(column) + 0.5)
			var cy: float = cell_h * row + 0.02
			var pick: int = (index * 7 + row * 5 + column * 3) % 9
			if pick < 3:
				_vb(Vector3(cx, cy + (cell_h - 0.06) * 0.5, -0.02), Vector3(cell_w - 0.07, cell_h - 0.07, depth - 0.07),
					box_colors[(index + row * 2 + column) % box_colors.size()], Tex.FABRIC)
			elif pick < 6:
				for book: int in range(5):
					var book_h: float = cell_h * (0.62 + 0.06 * float((book + row) % 3))
					_vb(Vector3(cx - cell_w * 0.32 + book * 0.06, cy + book_h * 0.5, 0.0), Vector3(0.05, book_h, depth * 0.7),
						BOOK_COLORS[(book + column + row) % BOOK_COLORS.size()])
			elif pick == 6:
				add_sphere(Vector3(cx, cy + 0.12, -0.02), Vector3(0.1, 0.1, 0.1), box_colors[(row + column) % box_colors.size()], Tex.NONE, 4, 7)
	_cb(Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth))
	end_prop()


# ---------------------------------------------------------------- Beschilderung & Wanddeko

func prop_sign_pylon(pos: Vector3, yaw: float, title: String, color: Color, board_y: float = 3.1) -> void:
	begin_prop("SignPylon", pos, yaw)
	add_cylinder(Vector3.ZERO, 0.3, 0.3, 0.08, C_CHARCOAL, Tex.NONE, 8)
	add_cylinder(Vector3(0.0, 0.08, 0.0), 0.06, 0.06, board_y - 0.1, C_CHARCOAL, Tex.NONE, 6)
	_vb(Vector3(0.0, board_y + 0.3, 0.0), Vector3(2.3, 0.9, 0.06), C_WHITE)
	_vb(Vector3(0.0, board_y + 0.3, 0.0), Vector3(2.2, 0.8, 0.1), color)
	add_label(title, Vector3(0.0, board_y + 0.3, -0.06), PI, 0.0075, C_WHITE, color.darkened(0.5), 80, 0.0, 2.0)
	add_label(title, Vector3(0.0, board_y + 0.3, 0.06), 0.0, 0.0075, C_WHITE, color.darkened(0.5), 80, 0.0, 2.0)
	col_cylinder(Vector3.ZERO, 0.1, board_y)
	end_prop()


func prop_wall_banner(pos: Vector3, yaw: float, size: Vector2, color: Color, title: String, subtitle: String = "") -> void:
	begin_decor(pos, yaw)
	_vb(Vector3.ZERO, Vector3(size.x, size.y, 0.08), C_WHITE)
	_vb(Vector3(0.0, 0.0, -0.03), Vector3(size.x - 0.2, size.y - 0.2, 0.06), color)
	add_label(title, Vector3(0.0, size.y * 0.12 if subtitle != "" else 0.0, -0.075), PI, 0.012, C_WHITE, color.darkened(0.5), 110, 0.0, size.x - 0.6)
	if subtitle != "":
		add_label(subtitle, Vector3(0.0, -size.y * 0.22, -0.075), PI, 0.007, C_CREAM, color.darkened(0.5), 80, 0.0, size.x - 0.6)
	end_prop()


func prop_frame(pos: Vector3, yaw: float, size: Vector2, accent: Color) -> void:
	begin_decor(pos, yaw)
	_vb(Vector3.ZERO, Vector3(size.x, size.y, 0.05), C_WOOD_DARK)
	_vb(Vector3(0.0, 0.0, -0.025), Vector3(size.x - 0.12, size.y - 0.12, 0.02), C_CREAM)
	_vb(Vector3(-size.x * 0.12, -size.y * 0.1, -0.04), Vector3(size.x * 0.4, size.y * 0.45, 0.02), accent)
	_vb(Vector3(size.x * 0.16, size.y * 0.1, -0.045), Vector3(size.x * 0.3, size.y * 0.3, 0.02), C_MUSTARD if accent != C_MUSTARD else C_CORAL)
	end_prop()


func prop_window(pos: Vector3, yaw: float, size: Vector2) -> void:
	begin_decor(pos, yaw)
	_vb(Vector3.ZERO, Vector3(size.x + 0.3, size.y + 0.3, 0.1), C_WHITE)
	_vb(Vector3(0.0, 0.0, -0.04), Vector3(size.x, size.y, 0.05), C_SKY.lightened(0.15), Tex.GLOW)
	_vb(Vector3(0.0, 0.0, -0.07), Vector3(0.08, size.y, 0.05), C_WHITE)
	_vb(Vector3(0.0, 0.0, -0.07), Vector3(size.x, 0.08, 0.05), C_WHITE)
	for side: float in [-1.0, 1.0]:
		_vb(Vector3(side * (size.x * 0.5 + 0.3), -0.1, -0.1), Vector3(0.45, size.y + 0.4, 0.08), C_CORAL, Tex.FABRIC)
	end_prop()


func prop_sale_poster(pos: Vector3, yaw: float, text: String, color: Color) -> void:
	begin_decor(pos, yaw)
	_vb(Vector3.ZERO, Vector3(1.5, 2.0, 0.05), C_WHITE)
	_vb(Vector3(0.0, 0.0, -0.025), Vector3(1.38, 1.88, 0.02), color)
	add_label(text, Vector3(0.0, 0.35, -0.045), PI, 0.0085, C_WHITE, color.darkened(0.5), 100, 0.0, 1.2)
	add_label("nur heute!", Vector3(0.0, -0.45, -0.045), PI, 0.006, C_CREAM, color.darkened(0.5), 80, 0.0, 1.2)
	end_prop()


func add_price_tag(local_position: Vector3, yaw: float, text: String) -> void:
	add_label(text, local_position, yaw, 0.004, C_CHARCOAL, C_CREAM, 72)


func add_floor_decal(texture: Texture2D, position: Vector3, yaw: float, size: Vector2, tint: Color = Color.WHITE) -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = tint
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.4
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = plane
	instance.material_override = material
	instance.position = position
	instance.rotation.y = yaw
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(instance)


## Für furniture_factory.gd: baut das Möbelstück `builder` (z. B. &"prop_sofa") im lokalen
## Raum (Ursprung = Bodenmitte, Front = -Z) und hängt NUR seine Meshes unter `root`.
## Gegner bekommen so exakt dasselbe Aussehen wie ihre Deko-Zwillinge; die Kollision
## liefert die Gegner-Szene selbst. `args` = Parameter nach (pos, yaw); bei Buildern
## ohne yaw-Parameter (z. B. prop_stool) wird yaw automatisch weggelassen.
func build_visual_into(root: Node3D, builder: StringName, args: Array) -> void:
	if not has_method(builder):
		push_warning("Unbekannter Möbel-Builder: %s" % builder)
		return
	var saved_root: Node3D = _world_root
	var temp_root: Node3D = Node3D.new()
	_world_root = temp_root
	var call_args: Array = [Vector3.ZERO]
	for method: Dictionary in get_method_list():
		if method["name"] == String(builder):
			var params: Array = method["args"]
			if params.size() > 1 and params[1]["name"] == "yaw":
				call_args.append(0.0)
			break
	call_args.append_array(args)
	callv(builder, call_args)
	flush_batches()
	for child: Node in temp_root.get_children():
		temp_root.remove_child(child)
		if child is MeshInstance3D:
			root.add_child(child)
		else:
			child.free()
	temp_root.free()
	_world_root = saved_root
