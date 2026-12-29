class_name LoadingScreen
extends Control

const STEPS := [
	"Preparing Game Engine",
	"Initializing AI Systems",
	"Loading Alien Data",
	"Creating AI Controllers",
]

var _bar_fill: ColorRect
var _pct_label: Label
var _step_labels: Array[Label] = []
var _ready_label: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(GameConfig.WINDOW_WIDTH, GameConfig.WINDOW_HEIGHT)
	_build_ui()


func _build_ui() -> void:
	if get_child_count() > 0:
		return

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -240
	box.offset_right = 240
	box.offset_top = -140
	box.offset_bottom = 140
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var title := Label.new()
	title.text = "INITIALIZING SYSTEMS..."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	box.add_child(title)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(400, 22)
	bar_bg.color = Color(0.12, 0.12, 0.12, 1.0)
	box.add_child(bar_bg)

	_bar_fill = ColorRect.new()
	_bar_fill.size = Vector2(0, 22)
	_bar_fill.color = Color(0.0, 1.0, 0.0, 1.0)
	bar_bg.add_child(_bar_fill)

	_pct_label = Label.new()
	_pct_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pct_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pct_label.text = "0%"
	_pct_label.add_theme_font_size_override("font_size", 12)
	_pct_label.add_theme_color_override("font_color", Color.WHITE)
	bar_bg.add_child(_pct_label)

	for step_name in STEPS:
		var lbl := Label.new()
		lbl.text = "[ ] " + step_name
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45, 1.0))
		box.add_child(lbl)
		_step_labels.append(lbl)

	_ready_label = Label.new()
	_ready_label.text = ""
	_ready_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ready_label.add_theme_font_size_override("font_size", 16)
	_ready_label.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	box.add_child(_ready_label)


func set_progress(step_idx: int, complete: bool) -> void:
	if _bar_fill == null:
		return
	var total := STEPS.size()
	var frac := 1.0 if complete else float(step_idx + 1) / float(total)
	_bar_fill.size = Vector2(400.0 * frac, 22.0)
	_pct_label.text = "%d%%" % int(frac * 100.0)

	for i in total:
		var lbl := _step_labels[i]
		if complete or i < step_idx:
			lbl.text = "[✓] " + STEPS[i]
			lbl.add_theme_color_override("font_color", Color.WHITE if complete else Color(0.55, 0.55, 0.55, 1.0))
		elif i == step_idx:
			var dot_frames: Array[String] = [".", "..", "...", ""]
			var dots: String = dot_frames[step_idx % 4]
			lbl.text = "[...] " + STEPS[i] + dots
			lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 0.0, 1.0))
		else:
			lbl.text = "[ ] " + STEPS[i]
			lbl.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45, 1.0))

	_ready_label.text = "READY" if complete else ""
