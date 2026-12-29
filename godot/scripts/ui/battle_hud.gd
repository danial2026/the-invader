class_name BattleHUD
extends Control

const MAX_SHIELD_SLOTS := 4
const CARD_SLOTS := 7

var _panel: ColorRect
var _score_label: Label
var _mode_label: Label
var _shield_bars: Array[ColorRect] = []
var _cards_container: VBoxContainer
var _card_slots: Array[Dictionary] = []

var _pause_overlay: Control
var _confirm_overlay: Control
var _gameover_overlay: Control
var _gameover_label: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(GameConfig.WINDOW_WIDTH, GameConfig.WINDOW_HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _build_ui() -> void:
	if get_child_count() > 0:
		return

	_panel = ColorRect.new()
	_panel.position = Vector2(GameConfig.GAME_WIDTH, 0)
	_panel.size = Vector2(GameConfig.UI_WIDTH, GameConfig.WINDOW_HEIGHT)
	_panel.color = Color(0.0, 0.078, 0.0, 1.0)
	add_child(_panel)

	var divider := ColorRect.new()
	divider.position = Vector2(0, 0)
	divider.size = Vector2(2, GameConfig.WINDOW_HEIGHT)
	divider.color = Color(0.0, 1.0, 0.0, 1.0)
	_panel.add_child(divider)

	_score_label = Label.new()
	_score_label.position = Vector2(12, 12)
	_score_label.text = "SCORE: 00000"
	_score_label.add_theme_font_size_override("font_size", 14)
	_score_label.add_theme_color_override("font_color", Color.WHITE)
	_panel.add_child(_score_label)

	var sh_lbl := Label.new()
	sh_lbl.position = Vector2(195, 12)
	sh_lbl.text = "SHIELDS:"
	sh_lbl.add_theme_font_size_override("font_size", 14)
	sh_lbl.add_theme_color_override("font_color", Color.WHITE)
	_panel.add_child(sh_lbl)

	for i in MAX_SHIELD_SLOTS:
		var bar := ColorRect.new()
		bar.position = Vector2(272 + i * 22, 15)
		bar.size = Vector2(16, 10)
		bar.color = Color(0.0, 1.0, 1.0, 1.0)
		_panel.add_child(bar)
		_shield_bars.append(bar)

	_mode_label = Label.new()
	_mode_label.position = Vector2(12, 35)
	_mode_label.text = "DIFF: STANDARD | PHASE: 1/3 OPENING | MODE: 1P"
	_mode_label.add_theme_font_size_override("font_size", 12)
	_mode_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85, 1.0))
	_panel.add_child(_mode_label)

	var hdr_info := Label.new()
	hdr_info.position = Vector2(12, 64)
	hdr_info.text = "TARGET INFO:"
	hdr_info.add_theme_font_size_override("font_size", 13)
	hdr_info.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	_panel.add_child(hdr_info)

	var col_div := ColorRect.new()
	col_div.position = Vector2(210, 64)
	col_div.size = Vector2(2, GameConfig.WINDOW_HEIGHT - 68)
	col_div.color = Color(0.0, 0.4, 0.0, 1.0)
	_panel.add_child(col_div)

	var hdr_stories := Label.new()
	hdr_stories.position = Vector2(220, 64)
	hdr_stories.text = "STORIES:"
	hdr_stories.add_theme_font_size_override("font_size", 13)
	hdr_stories.add_theme_color_override("font_color", Color(0.0, 1.0, 1.0, 1.0))
	_panel.add_child(hdr_stories)

	_cards_container = VBoxContainer.new()
	_cards_container.position = Vector2(12, 92)
	_cards_container.size = Vector2(GameConfig.UI_WIDTH - 20, GameConfig.WINDOW_HEIGHT - 100)
	_cards_container.add_theme_constant_override("separation", 6)
	_panel.add_child(_cards_container)

	_init_card_pool()
	_build_overlays()


func _init_card_pool() -> void:
	for _i in CARD_SLOTS:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(GameConfig.UI_WIDTH - 24, 64)
		row.add_theme_constant_override("separation", 12)
		row.visible = false
		_cards_container.add_child(row)

		var left_col := VBoxContainer.new()
		left_col.custom_minimum_size = Vector2(196, 62)
		left_col.add_theme_constant_override("separation", 1)
		row.add_child(left_col)

		var name_lbl := Label.new()
		name_lbl.add_theme_font_size_override("font_size", 11)
		left_col.add_child(name_lbl)

		var trait_lbl := Label.new()
		trait_lbl.add_theme_font_size_override("font_size", 10)
		left_col.add_child(trait_lbl)

		var bio_lbl := Label.new()
		bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bio_lbl.add_theme_font_size_override("font_size", 9)
		left_col.add_child(bio_lbl)

		var right_col := VBoxContainer.new()
		right_col.custom_minimum_size = Vector2(268, 62)
		right_col.add_theme_constant_override("separation", 1)
		row.add_child(right_col)

		var st_title := Label.new()
		st_title.add_theme_font_size_override("font_size", 10)
		right_col.add_child(st_title)

		var st_person := Label.new()
		st_person.add_theme_font_size_override("font_size", 10)
		right_col.add_child(st_person)

		var st_text := Label.new()
		st_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st_text.max_lines_visible = 2
		st_text.add_theme_font_size_override("font_size", 9)
		right_col.add_child(st_text)

		_card_slots.append({
			"row": row,
			"name_lbl": name_lbl,
			"trait_lbl": trait_lbl,
			"bio_lbl": bio_lbl,
			"st_title": st_title,
			"st_person": st_person,
			"st_text": st_text,
			"name_col": Color(-1, -1, -1, -1),
			"trait_col": Color(-1, -1, -1, -1),
			"bio_col": Color(-1, -1, -1, -1),
			"st_title_col": Color(-1, -1, -1, -1),
			"st_person_col": Color(-1, -1, -1, -1),
			"st_text_col": Color(-1, -1, -1, -1),
		})


func _build_overlays() -> void:
	_pause_overlay = _make_modal_box(Vector2(450, 128), Color(0.04, 0.06, 0.04, 0.92), Color.WHITE)
	var p_lbl := Label.new()
	p_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p_lbl.text = "PAUSED\n\n'P' RESUME  |  '1/2/3' DIFFICULTY  |  'C' QUIT"
	p_lbl.add_theme_font_size_override("font_size", 14)
	p_lbl.add_theme_color_override("font_color", Color.WHITE)
	_pause_overlay.add_child(p_lbl)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	_confirm_overlay = _make_modal_box(Vector2(420, 110), Color(0.2, 0.0, 0.0, 0.95), Color(1.0, 0.0, 0.0, 1.0))
	var c_lbl := Label.new()
	c_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c_lbl.text = "ARE YOU SURE YOU WANT TO QUIT?\n\nPRESS 'C' AGAIN TO LEAVE"
	c_lbl.add_theme_font_size_override("font_size", 15)
	c_lbl.add_theme_color_override("font_color", Color.WHITE)
	_confirm_overlay.add_child(c_lbl)
	_confirm_overlay.visible = false
	add_child(_confirm_overlay)

	_gameover_overlay = _make_modal_box(Vector2(740, 420), Color(0.07, 0.085, 0.07, 0.96), Color.WHITE)
	var g_vbox := VBoxContainer.new()
	g_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	g_vbox.offset_left = 20
	g_vbox.offset_right = -20
	g_vbox.offset_top = 18
	g_vbox.offset_bottom = -16
	g_vbox.add_theme_constant_override("separation", 12)
	_gameover_overlay.add_child(g_vbox)

	_gameover_label = Label.new()
	_gameover_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gameover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gameover_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gameover_label.add_theme_font_size_override("font_size", 14)
	_gameover_label.add_theme_color_override("font_color", Color.WHITE)
	g_vbox.add_child(_gameover_label)

	var footer := Label.new()
	footer.text = "PRESS 'C' OR [ENTER] TO QUIT  |  'R' TO PLAY AGAIN"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 13)
	footer.add_theme_color_override("font_color", Color(0.55, 0.72, 0.55, 1.0))
	g_vbox.add_child(footer)

	_gameover_overlay.visible = false
	add_child(_gameover_overlay)


func _make_modal_box(box_size: Vector2, fill_col: Color, border_col: Color) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = box_size
	box.size = box_size
	box.position = Vector2((GameConfig.WINDOW_WIDTH - box_size.x) * 0.5, (GameConfig.WINDOW_HEIGHT - box_size.y) * 0.5)

	var style := StyleBoxFlat.new()
	style.bg_color = fill_col
	style.border_color = border_col
	style.set_border_width_all(2)
	box.add_theme_stylebox_override("panel", style)
	return box


func update_hud(
	score: int,
	shields: int,
	max_shields: int,
	ai_mode: bool,
	diff_name: String,
	phase_label: String,
	page: int,
	total_pages: int,
	cards: Array[Dictionary]
) -> void:
	if _score_label == null:
		return
	var next_score := "SCORE: %05d" % score
	if _score_label.text != next_score:
		_score_label.text = next_score

	var mode_str := "AI" if ai_mode else "1P"
	var header := "DIFF: %s | %s | MODE: %s" % [diff_name.to_upper(), phase_label, mode_str]
	if total_pages > 1:
		header += " | P%d/%d" % [page + 1, total_pages]
	if _mode_label.text != header:
		_mode_label.text = header

	var sh_col := Color(0.0, 1.0, 1.0, 1.0)
	if shields >= 4:
		sh_col = Color(0.3, 1.0, 0.75, 1.0)
	elif shields == 2:
		sh_col = Color(1.0, 1.0, 0.0, 1.0)
	elif shields <= 1:
		sh_col = Color(1.0, 0.1, 0.1, 1.0)

	for i in _shield_bars.size():
		var bar := _shield_bars[i]
		bar.visible = i < max_shields
		if bar.visible:
			bar.color = sh_col if i < shields else Color(0.16, 0.16, 0.16, 1.0)

	_update_card_pool(cards)


func _update_card_pool(cards: Array[Dictionary]) -> void:
	for idx in CARD_SLOTS:
		var slot: Dictionary = _card_slots[idx]
		var row: HBoxContainer = slot["row"]
		if idx >= cards.size():
			row.visible = false
			continue

		row.visible = true
		var card: Dictionary = cards[idx]
		var alive: bool = bool(card.get("alive", true))
		var in_arena: bool = bool(card.get("in_arena", true))

		var tag := ""
		if not alive:
			tag = " [MIA]"
		elif not in_arena:
			tag = " [INBOUND]"

		var name_lbl: Label = slot["name_lbl"]
		var next_name := str(card.get("name", "")) + tag
		if name_lbl.text != next_name:
			name_lbl.text = next_name
		var n_col := Color(1.0, 1.0, 0.0, 1.0)
		if not alive:
			n_col = Color(0.55, 0.55, 0.55, 1.0)
		elif not in_arena:
			n_col = Color(0.55, 0.85, 0.55, 1.0)
		if slot["name_col"] != n_col:
			slot["name_col"] = n_col
			name_lbl.add_theme_color_override("font_color", n_col)

		var trait_lbl: Label = slot["trait_lbl"]
		var next_trait := "Trait: " + str(card.get("personality", ""))
		if trait_lbl.text != next_trait:
			trait_lbl.text = next_trait
		var t_col := Color(0.8, 0.8, 0.8, 1.0) if alive else Color(0.4, 0.4, 0.4, 1.0)
		if slot["trait_col"] != t_col:
			slot["trait_col"] = t_col
			trait_lbl.add_theme_color_override("font_color", t_col)

		var bio_lbl: Label = slot["bio_lbl"]
		var bio_short := str(card.get("bio", ""))
		if bio_short.length() > 32:
			bio_short = bio_short.substr(0, 32) + "..."
		if bio_lbl.text != bio_short:
			bio_lbl.text = bio_short
		var b_col := Color.WHITE if alive else Color(0.4, 0.4, 0.4, 1.0)
		if slot["bio_col"] != b_col:
			slot["bio_col"] = b_col
			bio_lbl.add_theme_color_override("font_color", b_col)

		var alpha: float = float(card.get("alpha", 1.0))
		var title_col: Color = card.get("title_color", Color(0.4, 1.0, 0.4, 1.0))
		if not alive:
			title_col = Color(0.4, 0.4, 0.4, 1.0)
		title_col.a = alpha

		var st_title: Label = slot["st_title"]
		var next_st_title := str(card.get("story_title", ""))
		if st_title.text != next_st_title:
			st_title.text = next_st_title
		if slot["st_title_col"] != title_col:
			slot["st_title_col"] = title_col
			st_title.add_theme_color_override("font_color", title_col)

		var st_person: Label = slot["st_person"]
		var next_person := str(card.get("story_person", ""))
		if st_person.text != next_person:
			st_person.text = next_person
		var p_col := Color.WHITE if alive else Color(0.4, 0.4, 0.4, 1.0)
		p_col.a = alpha
		if slot["st_person_col"] != p_col:
			slot["st_person_col"] = p_col
			st_person.add_theme_color_override("font_color", p_col)

		var st_text: Label = slot["st_text"]
		var next_text := str(card.get("story_text", ""))
		if st_text.text != next_text:
			st_text.text = next_text
		var s_col := Color(0.8, 0.8, 0.8, 1.0) if alive else Color(0.32, 0.32, 0.32, 1.0)
		s_col.a = alpha
		if slot["st_text_col"] != s_col:
			slot["st_text_col"] = s_col
			st_text.add_theme_color_override("font_color", s_col)


func set_overlay_state(paused: bool, confirm_quit: bool, game_over: bool, game_over_text: String = "") -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = paused
	if _confirm_overlay != null:
		_confirm_overlay.visible = confirm_quit
	if _gameover_overlay != null:
		_gameover_overlay.visible = game_over
	if game_over and _gameover_label != null:
		_gameover_label.text = game_over_text
