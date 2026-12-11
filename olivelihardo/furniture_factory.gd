extends RefCounted
## Gemeinsame Möbelfabrik: Deko und Gegner werden über dieselben `prop_*`-Funktionen gebaut
## (level_props.gd). Ein Gegner ist damit "ein normales Möbelstück + Gegner-Skript".

const KIT_SCRIPT: Script = preload("res://level_props.gd")

static var _kit: Node3D


## Hängt die Meshes des Möbelstücks `builder` (z. B. &"prop_sofa") unter `root`.
## `args` sind die Parameter nach (pos, yaw), z. B. [2.2, Color(...)] für prop_sofa.
static func attach_visual(root: Node3D, builder: StringName, args: Array) -> void:
	if _kit == null:
		_kit = KIT_SCRIPT.new() as Node3D
		_kit.call("init_kit")
	_kit.call("build_visual_into", root, builder, args)
