class_name SelectionScreen
extends Control

var _count_label: Label
var _status_label: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(GameConfig.WINDOW_WIDTH, GameConfig.WINDOW_HEIGHT)
	_build_ui()


func _build_ui() -> void:
	if get_child_count() > 0:
		_count_label = get_node_or_null("CenterBox/SelectorRow/CountLabel")
		_status_label = get_node_or_null("CenterBox/StatusLabel")
		return

	var box := VBoxContainer.new()
	box.name = "CenterBox"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -360
	box.offset_right = 360
	box.offset_top = -150
	box.offset_bottom = 150
	box.add_theme_constant_override("separation", 18)
	add_child(box)

	var title := Label.new()
	title.text = "SELECT ENEMY COUNT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	box.add_child(title)

	var row := HBoxContainer.new()
	row.name = "SelectorRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 70)
	box.add_child(row)

	var left := Label.new()
	left.text = "<"
	left.add_theme_font_size_override("font_size", 32)
	left.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(left)

	_count_label = Label.new()
	_count_label.name = "CountLabel"
	_count_label.text = "07"
	_count_label.add_theme_font_size_override("font_size", 34)
	_count_label.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	row.add_child(_count_label)

	var right := Label.new()
	right.text = ">"
	right.add_theme_font_size_override("font_size", 32)
	right.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(right)

	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(0.0, 1.0, 1.0, 1.0))
	box.add_child(_status_label)

	var hint1 := Label.new()
	hint1.text = "USE ARROWS OR A/D TO CHANGE COUNT  |  [V] DIFFICULTY  |  [M] MODE"
	hint1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint1.add_theme_font_size_override("font_size", 13)
	hint1.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(hint1)

	var hint2 := Label.new()
	hint2.text = "PRESS [ENTER] OR [SPACE] TO CONFIRM"
	hint2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint2.add_theme_font_size_override("font_size", 14)
	hint2.add_theme_color_override("font_color", Color(0.85, 0.95, 0.85, 1.0))
	box.add_child(hint2)


func set_count(count: int, max_count: int) -> void:
	if _count_label == null:
		return
	_count_label.text = "%02d" % count
	if count == max_count:
		_count_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4, 1.0))
	else:
		_count_label.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))


func set_setup_info(diff_name: String, ai_mode: bool) -> void:
	if _status_label == null:
		return
	var mode_str := "AUTO-PILOT" if ai_mode else "SINGLE PLAYER"
	_status_label.text = "DIFFICULTY: %s   |   MODE: %s" % [diff_name.to_upper(), mode_str]
