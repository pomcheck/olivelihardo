extends "res://level_props.gd"
## Möbelhaus-Vorlagen ("Vignetten"). Jede Vorlage wird mit Ursprung + Drehung platziert.
## Vorlagen-Koordinaten: Rückwand bei +Z, Möbel blicken nach -Z (bei yaw = PI blickt alles nach Süden,
## mit dem Rücken zur Nordwand). `slots` ordnet Plätzen einen Gegnertyp zu (Gegner tarnen sich als Möbel).

var _tpl_origin: Vector3 = Vector3.ZERO
var _tpl_yaw: float = 0.0


func _tpl_begin(origin: Vector3, yaw: float) -> void:
	_tpl_origin = origin
	_tpl_yaw = yaw


func _tp(local: Vector3) -> Vector3:
	return _tpl_origin + Basis(Vector3.UP, _tpl_yaw) * local


func _ty(local_yaw: float) -> float:
	return _tpl_yaw + local_yaw


## visual = [builder, args]: Aussehen des Gegners = exakt das Möbel, das sonst hier stünde.
func _slot(slots: Dictionary, key: String, local: Vector3, local_yaw: float, price: String = "", visual: Array = []) -> bool:
	if not slots.has(key):
		return false
	var props: Dictionary = {}
	if visual.size() == 2:
		props = {"visual_builder": visual[0], "visual_args": visual[1]}
	request_enemy(slots[key] as StringName, _tp(local), _ty(local_yaw), price, [], props)
	return true


func _price(local: Vector3, text: String) -> void:
	var tag_pos: Vector3 = _tp(local)
	begin_decor(tag_pos, _tpl_yaw)
	add_box(Vector3(0.0, 0.0, 0.0), Vector3(0.34, 0.2, 0.03), C_CREAM)
	add_label(text, Vector3(0.0, 0.0, -0.02), PI, 0.0035, C_CHARCOAL, C_CREAM, 72)
	end_prop()


func _fabric(index: int) -> Color:
	return FABRICS[index % FABRICS.size()]


func tpl_living(origin: Vector3, yaw: float, slots: Dictionary = {}, tone: int = 0) -> void:
	_tpl_begin(origin, yaw)
	prop_rug(_tp(Vector3(0.0, 0.0, -0.2)), _ty(0.0), 5.2, 3.6, _fabric(tone + 2), C_TEAL)
	var sofa_color: Color = _fabric(tone)
	if not _slot(slots, "sofa", Vector3(0.0, 0.0, 2.7), 0.0, "899.-", [&"prop_sofa", [2.6, sofa_color]]):
		prop_sofa(_tp(Vector3(0.0, 0.0, 2.7)), _ty(0.0), 2.6, sofa_color)
	_price(Vector3(1.0, 0.72, 2.15), "899.-") # auch beim Gegner, sonst verrät ihn das fehlende Schild
	prop_table(_tp(Vector3(0.0, 0.0, 0.6)), _ty(0.0), 1.3, 0.8, 0.42, C_WOOD_LIGHT)
	begin_decor(_tp(Vector3(0.0, 0.42, 0.6)), _ty(0.0))
	_vb(Vector3(-0.2, 0.03, 0.0), Vector3(0.3, 0.05, 0.22), C_CORAL)
	_vb(Vector3(0.25, 0.07, 0.05), Vector3(0.18, 0.14, 0.18), C_CREAM)
	end_prop()
	if not _slot(slots, "armchair", Vector3(2.9, 0.0, 0.7), PI * 0.5, "449.-"):
		prop_armchair(_tp(Vector3(2.9, 0.0, 0.7)), _ty(PI * 0.5), _fabric(tone + 1))
	prop_armchair(_tp(Vector3(-2.9, 0.0, 0.7)), _ty(-PI * 0.5), _fabric(tone + 1))
	prop_floor_lamp(_tp(Vector3(-3.0, 0.0, 2.9)), C_MUSTARD)
	prop_plant(_tp(Vector3(3.1, 0.0, 2.9)), 1.0)
	prop_frame(_tp(Vector3(0.0, 1.85, 3.3)), _ty(0.0), Vector2(1.6, 1.0), C_TEAL)
	_tpl_end()


func tpl_tv_lounge(origin: Vector3, yaw: float, slots: Dictionary = {}) -> void:
	_tpl_begin(origin, yaw)
	prop_rug(_tp(Vector3(0.0, 0.0, 0.2)), _ty(0.0), 4.4, 3.4, C_NAVY.lightened(0.15), C_CREAM)
	prop_tv_unit(_tp(Vector3(0.0, 0.0, 2.9)), _ty(0.0), 2.2)
	prop_bookcase(_tp(Vector3(-2.2, 0.0, 3.0)), _ty(0.0), 1.0, 2.1)
	prop_bookcase(_tp(Vector3(2.2, 0.0, 3.0)), _ty(0.0), 1.0, 2.1)
	if not _slot(slots, "recliner", Vector3(0.0, 0.0, -1.0), PI, "649.-"):
		prop_recliner_static(_tp(Vector3(0.0, 0.0, -1.0)), _ty(PI), C_ENEMY_RECLINER)
	prop_sofa(_tp(Vector3(-2.6, 0.0, 0.2)), _ty(-PI * 0.5), 2.0, C_NAVY.lightened(0.2))
	prop_plant(_tp(Vector3(3.0, 0.0, -1.2)), 0.9, C_MUSTARD)
	_tpl_end()


func tpl_sofa_row(origin: Vector3, yaw: float, slots: Dictionary = {}) -> void:
	_tpl_begin(origin, yaw)
	for index: int in range(3):
		var sofa_x: float = -3.3 + 3.3 * index
		var key: String = "sofa_%d" % index
		var sofa_color: Color = _fabric(index * 2 + 1)
		if index == 1:
			sofa_color = C_ENEMY_MORTAR
		var sofa_length: float = 2.6 if index != 1 else 2.2
		_price(Vector3(sofa_x + 0.9, 0.72, 1.05), "%d.-" % (599 + index * 100)) # auch beim Gegner
		if _slot(slots, key, Vector3(sofa_x, 0.0, 1.6), 0.0, "%d.-" % (599 + index * 100), [&"prop_sofa", [sofa_length, sofa_color]]):
			continue
		prop_sofa(_tp(Vector3(sofa_x, 0.0, 1.6)), _ty(0.0), sofa_length, sofa_color)
	prop_floor_lamp(_tp(Vector3(-5.2, 0.0, 1.9)), C_CORAL)
	prop_floor_lamp(_tp(Vector3(5.2, 0.0, 1.9)), C_SKY)
	prop_rug(_tp(Vector3(0.0, 0.0, 0.0)), _ty(0.0), 9.4, 1.8, C_CREAM, C_TEAL)
	_tpl_end()


func tpl_dining(origin: Vector3, yaw: float, slots: Dictionary = {}, chair_color: Color = C_ENEMY_FOLDING) -> void:
	_tpl_begin(origin, yaw)
	prop_rug(_tp(Vector3.ZERO), _ty(0.0), 4.4, 3.4, C_MUSTARD.lightened(0.2), C_CORAL)
	prop_table(_tp(Vector3.ZERO), _ty(0.0), 2.2, 1.0, 0.76, C_WOOD_LIGHT)
	begin_decor(_tp(Vector3(0.0, 0.76, 0.0)), _ty(0.0))
	add_cylinder(Vector3(0.0, 0.0, 0.0), 0.12, 0.09, 0.2, C_SKY, Tex.NONE, 8)
	add_sphere(Vector3(0.0, 0.3, 0.0), Vector3(0.14, 0.14, 0.14), C_LEAF_LIGHT, Tex.NONE, 3, 6)
	for plate_x: float in [-0.7, 0.7]:
		for plate_z: float in [-0.3, 0.3]:
			add_cylinder(Vector3(plate_x, 0.0, plate_z), 0.11, 0.11, 0.015, C_WHITE, Tex.NONE, 8)
	end_prop()
	var keys: Array[String] = ["chair_a", "chair_b", "chair_c", "chair_d", "chair_e", "chair_f"]
	for index: int in range(6):
		var column: int = index % 3
		var side: float = -1.0 if index < 3 else 1.0
		var chair_pos: Vector3 = Vector3(-0.7 + 0.7 * column, 0.0, side * 0.95)
		var chair_yaw: float = PI if side < 0.0 else 0.0
		if _slot(slots, keys[index], chair_pos, chair_yaw, "39.-"):
			continue
		prop_folding_chair(_tp(chair_pos), _ty(chair_yaw), chair_color)
	_tpl_end()


func tpl_kitchen_bar(origin: Vector3, yaw: float, slots: Dictionary = {}) -> void:
	_tpl_begin(origin, yaw)
	prop_fridge(_tp(Vector3(-2.4, 0.0, 2.55)), _ty(0.0))
	prop_kitchen_run(_tp(Vector3(-0.1, 0.0, 2.7)), _ty(0.0), 3.4, C_TEAL.lightened(0.1))
	prop_stove(_tp(Vector3(2.0, 0.0, 2.7)), _ty(0.0))
	prop_kitchen_run(_tp(Vector3(3.0, 0.0, 2.7)), _ty(0.0), 1.2, C_TEAL.lightened(0.1), false)
	prop_kitchen_island(_tp(Vector3(0.0, 0.0, 0.2)), _ty(0.0), 3.2, C_MUSTARD.darkened(0.1))
	var keys: Array[String] = ["stool_a", "stool_b", "stool_c"]
	for index: int in range(3):
		var stool_pos: Vector3 = Vector3(-1.0 + index * 1.0, 0.0, -1.1)
		if _slot(slots, keys[index], stool_pos, 0.0, "59.-"):
			continue
		prop_stool(_tp(stool_pos), 0.72, C_ENEMY_STOOL)
	_tpl_end()


func tpl_bedroom(origin: Vector3, yaw: float, slots: Dictionary = {}, tone: int = 0) -> void:
	_tpl_begin(origin, yaw)
	prop_rug(_tp(Vector3(0.0, 0.0, 0.2)), _ty(0.0), 3.6, 3.0, _fabric(tone + 3), C_CREAM)
	prop_bed(_tp(Vector3(0.0, 0.0, 2.2)), _ty(0.0), 1.7, 2.1, _fabric(tone))
	prop_nightstand(_tp(Vector3(-1.4, 0.0, 3.0)), _ty(0.0))
	prop_nightstand(_tp(Vector3(1.4, 0.0, 3.0)), _ty(0.0))
	begin_decor(_tp(Vector3(0.0, 0.52, 3.0)), _ty(0.0))
	prop_table_lamp(Vector3(-1.4, 0.0, 0.0))
	prop_table_lamp(Vector3(1.4, 0.0, 0.0))
	add_omni(Vector3(0.0, 0.8, 0.0), Color(1.0, 0.85, 0.6), 5.0, 0.6)
	end_prop()
	prop_wardrobe(_tp(Vector3(-3.4, 0.0, 2.7)), _ty(0.0), 1.8, 2.3)
	prop_dresser(_tp(Vector3(3.3, 0.0, 2.9)), _ty(0.0), 1.4)
	prop_mirror(_tp(Vector3(2.0, 0.0, 3.3)), _ty(0.0))
	if not _slot(slots, "recliner", Vector3(2.9, 0.0, -0.3), PI * 0.5, "649.-", [&"prop_armchair", [_fabric(tone + 4)]]):
		prop_armchair(_tp(Vector3(2.9, 0.0, -0.3)), _ty(PI * 0.5), _fabric(tone + 4))
	if not _slot(slots, "armchair", Vector3(-2.9, 0.0, -0.4), -PI * 0.5, "449.-"):
		prop_armchair(_tp(Vector3(-2.9, 0.0, -0.4)), _ty(-PI * 0.5), C_ENEMY_ARMCHAIR)
	prop_plant(_tp(Vector3(3.3, 0.0, -2.0)), 1.1, C_MUSTARD)
	_tpl_end()


func tpl_kids(origin: Vector3, yaw: float, slots: Dictionary = {}) -> void:
	_tpl_begin(origin, yaw)
	prop_rug(_tp(Vector3(0.0, 0.0, 0.0)), _ty(0.0), 5.2, 4.0, C_SKY.lightened(0.2), C_CORAL)
	prop_play_tent(_tp(Vector3(-2.3, 0.0, 2.3)), _ty(0.0), C_CORAL, C_CREAM)
	prop_ball_pit(_tp(Vector3(1.6, 0.0, 2.2)), Vector2(2.6, 2.2))
	prop_bunk_bed(_tp(Vector3(3.6, 0.0, 0.0)), _ty(PI * 0.5), C_TEAL)
	prop_toy_blocks(_tp(Vector3(-1.2, 0.0, 0.3)), _ty(0.3))
	prop_toy_blocks(_tp(Vector3(0.2, 0.0, -0.4)), _ty(-0.2))
	prop_table(_tp(Vector3(-1.9, 0.0, -1.3)), _ty(0.0), 1.1, 0.7, 0.5, C_MUSTARD)
	if not _slot(slots, "chair_a", Vector3(-1.9, 0.0, -1.95), PI, "19.-"):
		prop_folding_chair(_tp(Vector3(-1.9, 0.0, -1.95)), _ty(PI), C_ENEMY_FOLDING)
	if not _slot(slots, "chair_b", Vector3(-1.9, 0.0, -0.65), 0.0, "19.-"):
		prop_folding_chair(_tp(Vector3(-1.9, 0.0, -0.65)), _ty(0.0), C_ENEMY_FOLDING)
	prop_plant(_tp(Vector3(-3.3, 0.0, 0.4)), 0.8, C_SKY)
	_tpl_end()


func tpl_office(origin: Vector3, yaw: float, slots: Dictionary = {}) -> void:
	_tpl_begin(origin, yaw)
	prop_rug(_tp(Vector3(0.0, 0.0, 0.4)), _ty(0.0), 4.6, 3.0, C_NAVY.lightened(0.1), C_CHARCOAL.lightened(0.2))
	for index: int in range(2):
		var desk_x: float = -0.95 + index * 1.9
		prop_desk(_tp(Vector3(desk_x, 0.0, 1.0)), _ty(0.0), 1.7)
		var key: String = "chair_a" if index == 0 else "chair_b"
		# Der Stuhl blickt zum Schreibtisch, also nach +Z.
		if _slot(slots, key, Vector3(desk_x, 0.0, -0.2), PI, "129.-"):
			continue
		prop_office_chair(_tp(Vector3(desk_x, 0.0, -0.2)), _ty(PI))
	prop_filing_cabinet(_tp(Vector3(-2.7, 0.0, 2.8)), _ty(0.0))
	prop_filing_cabinet(_tp(Vector3(2.7, 0.0, 2.8)), _ty(0.0), C_TEAL)
	prop_whiteboard(_tp(Vector3(0.0, 0.0, 3.1)), _ty(0.0))
	prop_plant(_tp(Vector3(2.8, 0.0, -1.0)), 1.0, C_CORAL)
	_tpl_end()


func tpl_conference(origin: Vector3, yaw: float, slots: Dictionary = {}) -> void:
	_tpl_begin(origin, yaw)
	prop_rug(_tp(Vector3.ZERO), _ty(0.0), 4.2, 4.2, C_PLUM.lightened(0.25), C_CREAM)
	prop_round_table(_tp(Vector3.ZERO), 0.9, 0.74, C_WOOD_LIGHT)
	var keys: Array[String] = ["chair_a", "chair_b", "chair_c", "chair_d"]
	for index: int in range(4):
		var angle: float = PI * 0.5 * index + PI * 0.25
		var chair_pos: Vector3 = Vector3(sin(angle) * 1.5, 0.0, cos(angle) * 1.5)
		# Blickrichtung zum Tisch: -Z des Stuhls zeigt zur Mitte.
		var chair_yaw: float = angle
		if _slot(slots, keys[index], chair_pos, chair_yaw, "129.-"):
			continue
		prop_office_chair(_tp(chair_pos), _ty(chair_yaw))
	_tpl_end()


func tpl_bath(origin: Vector3, yaw: float) -> void:
	_tpl_begin(origin, yaw)
	prop_rug(_tp(Vector3(0.0, 0.0, 0.0)), _ty(0.0), 3.2, 2.4, C_SKY.lightened(0.15), C_WHITE)
	prop_bathtub(_tp(Vector3(-1.2, 0.0, 1.6)), _ty(0.0))
	prop_vanity(_tp(Vector3(1.3, 0.0, 1.9)), _ty(0.0))
	prop_plant(_tp(Vector3(2.4, 0.0, 0.2)), 0.8, C_WHITE)
	_tpl_end()


func tpl_bistro(origin: Vector3, yaw: float, slots: Dictionary = {}) -> void:
	_tpl_begin(origin, yaw)
	prop_counter(_tp(Vector3(0.0, 0.0, 2.8)), _ty(0.0), 6.0, C_NAVY, 0.9)
	begin_decor(_tp(Vector3(0.0, 1.05, 2.8)), _ty(0.0))
	_vb(Vector3(0.0, 0.7, 0.2), Vector3(2.4, 0.7, 0.06), C_CHARCOAL)
	add_label("BISTRO", Vector3(0.0, 0.8, 0.16), PI, 0.01, C_MUSTARD, C_CHARCOAL, 90)
	add_label("Köttbullar 5.-   Kaffee 1.-", Vector3(0.0, 0.58, 0.16), PI, 0.0052, C_WHITE, C_CHARCOAL, 70)
	end_prop()
	var keys: Array[String] = ["stool_a", "stool_b", "stool_c"]
	for index: int in range(3):
		var stool_pos: Vector3 = Vector3(-1.4 + index * 1.4, 0.0, 1.5)
		if _slot(slots, keys[index], stool_pos, 0.0, "49.-", [&"prop_stool", [0.76, C_ENEMY_STOOL]]):
			continue
		prop_stool(_tp(stool_pos), 0.76, C_ENEMY_STOOL)
	for table_index: int in range(2):
		var table_x: float = -2.2 + table_index * 4.4
		prop_round_table(_tp(Vector3(table_x, 0.0, -0.8)), 0.55, 0.75, C_WHITE)
		for chair_index: int in range(3):
			var angle: float = TAU * float(chair_index) / 3.0 + 0.6 + table_index
			var chair_pos: Vector3 = Vector3(table_x + sin(angle) * 0.95, 0.0, -0.8 + cos(angle) * 0.95)
			var key: String = "chair_%d_%d" % [table_index, chair_index]
			if _slot(slots, key, chair_pos, angle, "29.-"):
				continue
			prop_folding_chair(_tp(chair_pos), _ty(angle), C_ENEMY_FOLDING)
	_tpl_end()


func tpl_cashier(origin: Vector3, yaw: float) -> void:
	_tpl_begin(origin, yaw)
	for index: int in range(2):
		var lane_x: float = -2.6 + index * 5.2
		prop_register(_tp(Vector3(lane_x, 0.0, 1.0)), _ty(0.0))
		prop_conveyor(_tp(Vector3(lane_x, 0.0, -0.3)), _ty(PI * 0.5), 2.0)
		prop_barrier_post(_tp(Vector3(lane_x - 1.2, 0.0, -1.7)))
		prop_barrier_post(_tp(Vector3(lane_x + 1.2, 0.0, -1.7)))
	_tpl_end()


func tpl_storage_aisle(origin: Vector3, yaw: float, length: float = 7.2) -> void:
	_tpl_begin(origin, yaw)
	prop_pallet_rack(_tp(Vector3(0.0, 0.0, 2.3)), _ty(0.0), length, 4.0)
	prop_pallet(_tp(Vector3(-length * 0.3, 0.0, 0.1)), _ty(0.2), 0.9)
	prop_pallet(_tp(Vector3(length * 0.15, 0.0, 0.2)), _ty(-0.1), 0.0)
	prop_box_pile(_tp(Vector3(length * 0.38, 0.0, 0.3)), _ty(0.1), 2, 3)
	prop_cart(_tp(Vector3(-length * 0.05, 0.0, -0.8)), _ty(0.5))
	_tpl_end()


func tpl_lamp_gallery(origin: Vector3, yaw: float) -> void:
	_tpl_begin(origin, yaw)
	var shades: Array[Color] = [C_MUSTARD, C_CORAL, C_SKY, C_SAGE, C_PLUM]
	for index: int in range(5):
		prop_floor_lamp(_tp(Vector3(-3.2 + index * 1.6, 0.0, 1.2 + (index % 2) * 0.7)), shades[index], index % 2 == 0)
	prop_rug(_tp(Vector3(0.0, 0.0, 0.9)), _ty(0.0), 8.0, 2.0, C_CREAM, C_MUSTARD)
	_tpl_end()


func tpl_folding_chair_rack(origin: Vector3, yaw: float, slots: Dictionary = {}) -> void:
	## Klappstühle stehen in einer Reihe an der Wand - einer davon ist nicht ganz harmlos.
	_tpl_begin(origin, yaw)
	for index: int in range(5):
		var chair_pos: Vector3 = Vector3(-2.0 + index * 1.0, 0.0, 2.2)
		var key: String = "chair_%d" % index
		if _slot(slots, key, chair_pos, 0.0, "19.-"):
			continue
		prop_folding_chair(_tp(chair_pos), _ty(0.0), C_ENEMY_FOLDING)
	prop_plant(_tp(Vector3(-3.4, 0.0, 2.3)), 1.0, C_TEAL)
	prop_wall_banner(_tp(Vector3(0.0, 1.9, 3.3)), _ty(0.0), Vector2(3.4, 0.9), C_CORAL, "KLAPPSTÜHLE", "stapelbar - 19.-")
	_tpl_end()


func tpl_wall_shelving(origin: Vector3, yaw: float, length: float, height: float, style: int) -> void:
	_tpl_begin(origin, yaw)
	prop_shelf_run(_tp(Vector3.ZERO), _ty(0.0), length, height, style, 0.7)
	_tpl_end()


func _tpl_end() -> void:
	pass
