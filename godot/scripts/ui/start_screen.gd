class_name StartScreen
extends Control

var _mode_label: Label
var _diff_label: Label
var _diff_desc_label: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(GameConfig.WINDOW_WIDTH, GameConfig.WINDOW_HEIGHT)
	_build_ui()


func _build_ui() -> void:
	if get_child_count() > 0:
		_mode_label = get_node_or_null("CenterBox/ModeLabel")
		_diff_label = get_node_or_null("CenterBox/DiffLabel")
		_diff_desc_label = get_node_or_null("CenterBox/DiffDescLabel")
		return

	var box := VBoxContainer.new()
	box.name = "CenterBox"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -450
	box.offset_right = 450
	box.offset_top = -255
	box.offset_bottom = 255
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var title := Label.new()
	title.text = "THE INVADER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	box.add_child(title)

	var v1 := Label.new()
	v1.text = "Deliver me, O LORD, from the evil man: preserve me from the violent man;"
	v1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v1.add_theme_font_size_override("font_size", 14)
	v1.add_theme_color_override("font_color", Color(1.0, 0.15, 0.15, 1.0))
	box.add_child(v1)

	var v2 := Label.new()
	v2.text = "Which imagine mischiefs in their heart; continually are they gathered together for war."
	v2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v2.add_theme_font_size_override("font_size", 14)
	v2.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4, 1.0))
	box.add_child(v2)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	box.add_child(spacer)

	var start_lbl := Label.new()
	start_lbl.text = "PRESS [ENTER] OR [SPACE] TO START"
	start_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_lbl.add_theme_font_size_override("font_size", 16)
	start_lbl.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(start_lbl)

	_diff_label = Label.new()
	_diff_label.name = "DiffLabel"
	_diff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_label.add_theme_font_size_override("font_size", 15)
	box.add_child(_diff_label)

	_diff_desc_label = Label.new()
	_diff_desc_label.name = "DiffDescLabel"
	_diff_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_desc_label.add_theme_font_size_override("font_size", 12)
	_diff_desc_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.75, 1.0))
	box.add_child(_diff_desc_label)

	_mode_label = Label.new()
	_mode_label.name = "ModeLabel"
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_label.add_theme_font_size_override("font_size", 14)
	box.add_child(_mode_label)

	var quit_lbl := Label.new()
	quit_lbl.text = "PRESS 'C' TO QUIT"
	quit_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quit_lbl.add_theme_font_size_override("font_size", 13)
	quit_lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85, 1.0))
	box.add_child(quit_lbl)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 6)
	box.add_child(spacer2)

	var ctrl_hdr := Label.new()
	ctrl_hdr.text = "CONTROLS:"
	ctrl_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctrl_hdr.add_theme_font_size_override("font_size", 14)
	ctrl_hdr.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	box.add_child(ctrl_hdr)

	for line in [
		"WASD / ARROWS : MOVE",
		"Q / E         : PRIMARY LASER / DISRUPTOR (INTERCEPTS BOMBS)",
		"1/2/3 OR V    : RELAXED / STANDARD / INTENSE DIFFICULTY",
		"P / M / C     : PAUSE / AUTO-PILOT / QUIT",
	]:
		var l := Label.new()
		l.text = line
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color.WHITE)
		box.add_child(l)


func set_ai_mode(ai_enabled: bool) -> void:
	if _mode_label == null:
		return
	if ai_enabled:
		_mode_label.text = "MODE: AUTONOMOUS PILOT  ([M] OR [TAB] TO SWITCH)"
		_mode_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.0, 1.0))
	else:
		_mode_label.text = "MODE: SINGLE PLAYER  ([M] OR [TAB] TO SWITCH)"
		_mode_label.add_theme_color_override("font_color", Color(0.0, 1.0, 1.0, 1.0))


func set_difficulty(diff: DifficultySettings) -> void:
	if _diff_label == null or diff == null:
		return
	_diff_label.text = "DIFFICULTY: %s  ([V] OR [1/2/3] TO CHANGE)" % diff.display_name.to_upper()
	var col := Color(0.0, 1.0, 1.0, 1.0)
	if diff.difficulty_id == "relaxed":
		col = Color(0.3, 1.0, 0.4, 1.0)
	elif diff.difficulty_id == "intense":
		col = Color(1.0, 0.5, 0.25, 1.0)
	_diff_label.add_theme_color_override("font_color", col)
	if _diff_desc_label != null:
		_diff_desc_label.text = diff.description
