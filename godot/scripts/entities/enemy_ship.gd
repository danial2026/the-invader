class_name EnemyShip
extends Node2D

var alien_name: String = ""
var data_index: int = 0
var bio_data: Dictionary = {}
var personality: int = BioLoader.Personality.CHAOTIC
var pos: Vector2 = Vector2.ZERO
var size: Vector2 = Vector2(20, 14)
var alive: bool = true
var points: int = 100
var ammo: int = 100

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


func bounds_rect() -> Rect2:
	return Rect2(pos, size)


func kill() -> void:
	alive = false
	if _sprite != null:
		_sprite.region_rect = _sprite_rect
		_sprite.modulate = Color(0.35, 0.35, 0.35, 0.6)
	if _name_label != null:
		_name_label.visible = false
	if _ammo_label != null:
		_ammo_label.visible = false


func refresh_visuals(frame_loop: int) -> void:
	position = pos
	if not alive:
		return
	if _sprite != null:
		_sprite.region_rect = _alt_rect if (frame_loop % 40) < 20 else _sprite_rect
	if _ammo_label != null:
		_ammo_label.text = "[%d]" % ammo
