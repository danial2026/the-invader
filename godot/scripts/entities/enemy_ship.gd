class_name EnemyShip
extends Node2D

var alien_name: String = ""
var data_index: int = 0
var bio_data: Dictionary = {}
var personality: int = BioLoader.Personality.CHAOTIC
var pos: Vector2 = Vector2.ZERO
var size: Vector2 = Vector2(20, 14)
var alive: bool = true
var active_in_arena: bool = true
var wave_index: int = 0
var points: int = 100
var ammo: int = 100

var entering: bool = false
var entry_target_y: float = 30.0
var is_telegraphing: bool = false
var telegraph_ticks: int = 0
var telegraph_max: int = 0

var _sprite_rect: Rect2
var _alt_rect: Rect2
var _sprite: Sprite2D
var _name_label: Label
var _ammo_label: Label


func setup(
	start_pos: Vector2,
	sprite_idx: int,
	bio: Dictionary,
	idx: int,
	sprite_sheet: Texture2D
) -> void:
	pos = start_pos
	bio_data = bio
	data_index = idx
	alien_name = str(bio.get("name", "Unit"))
	personality = BioLoader.map_personality(str(bio.get("personality", "")))
	alive = true
	active_in_arena = true
	entering = false
	is_telegraphing = false
	telegraph_ticks = 0
	points = 100
	ammo = 100

	var s_idx := posmod(sprite_idx, GameConfig.ALIEN_SPRITES.size())
	_sprite_rect = GameConfig.ALIEN_SPRITES[s_idx]
	_alt_rect = GameConfig.ALIEN_ALT_SPRITES[s_idx]
	size = _sprite_rect.size
	position = pos

	_sprite = get_node_or_null("Sprite2D")
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite2D"
		add_child(_sprite)
	_sprite.texture = sprite_sheet
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.region_rect = _sprite_rect
	_sprite.modulate = Color.WHITE

	_name_label = get_node_or_null("NameLabel")
	if _name_label == null:
		_name_label = Label.new()
		_name_label.name = "NameLabel"
		add_child(_name_label)
	_name_label.position = Vector2(0, -13)
	_name_label.text = alien_name
	_name_label.add_theme_font_size_override("font_size", 9)
	_name_label.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))

	_ammo_label = get_node_or_null("AmmoLabel")
	if _ammo_label == null:
		_ammo_label = Label.new()
		_ammo_label.name = "AmmoLabel"
		add_child(_ammo_label)
	_ammo_label.position = Vector2(0, size.y + 1)
	_ammo_label.add_theme_font_size_override("font_size", 9)
	_ammo_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25, 1.0))
	refresh_visuals(0)


func set_reserved(reserved: bool, target_y: float) -> void:
	active_in_arena = not reserved
	visible = not reserved
	entry_target_y = target_y
	if reserved:
		pos.y = -22.0
		entering = false
	else:
		entering = pos.y < target_y - 1.0
	position = pos


func begin_wave_entry() -> void:
	active_in_arena = true
	visible = true
	pos.y = -22.0
	entering = true
	position = pos


func step_wave_entry() -> bool:
	if not entering:
		return false
	pos.y = minf(entry_target_y, pos.y + 2.5)
	position = pos
	if pos.y >= entry_target_y - 0.5:
		pos.y = entry_target_y
		entering = false
	return entering


func begin_telegraph(ticks: int) -> void:
	if not alive or not active_in_arena or entering:
		return
	if ticks <= 0:
		ticks = 1
	is_telegraphing = true
	telegraph_ticks = ticks
	telegraph_max = ticks
	queue_redraw()


func step_telegraph() -> bool:
	if not is_telegraphing:
		return false
	telegraph_ticks -= 1
	queue_redraw()
	if telegraph_ticks <= 0:
		is_telegraphing = false
		return true
	return false


func bounds_rect() -> Rect2:
	return Rect2(pos, size)


func kill() -> void:
	alive = false
	active_in_arena = false
	is_telegraphing = false
	telegraph_ticks = 0
	visible = true
	if _sprite != null:
		_sprite.region_rect = _sprite_rect
		_sprite.modulate = Color(0.35, 0.35, 0.35, 0.55)
	if _name_label != null:
		_name_label.visible = false
	if _ammo_label != null:
		_ammo_label.visible = false
	queue_redraw()


func refresh_visuals(frame_loop: int) -> void:
	position = pos
	if not alive:
		return
	if _sprite != null:
		_sprite.region_rect = _alt_rect if (frame_loop % 40) < 20 else _sprite_rect
		if is_telegraphing:
			_sprite.modulate = Color(1.0, 0.85, 0.55, 1.0)
		else:
			_sprite.modulate = Color.WHITE
	if _ammo_label != null:
		_ammo_label.text = "[%d]" % ammo


func _draw() -> void:
	if not alive or not is_telegraphing:
		return
	var ratio := 1.0 - (float(telegraph_ticks) / float(maxi(1, telegraph_max)))
	var warn_col := Color(1.0, 0.7 - 0.5 * ratio, 0.1, 0.55 + 0.45 * ratio)
	draw_rect(Rect2(-3, -3, size.x + 6, size.y + 6), warn_col, false, 1.5)
	var cx := size.x * 0.5
	draw_line(Vector2(cx, size.y + 2), Vector2(cx, size.y + 8 + ratio * 4.0), Color(1.0, 0.35, 0.15, 0.9), 2.0)
