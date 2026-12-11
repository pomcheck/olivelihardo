extends Label
## Kleine FPS-Anzeige oben rechts. F3 blendet sie ein/aus.

func _ready() -> void:
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	add_theme_constant_override("outline_size", 6)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -140.0
	offset_top = 8.0
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	text = "%d FPS" % Engine.get_frames_per_second()


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		visible = not visible
