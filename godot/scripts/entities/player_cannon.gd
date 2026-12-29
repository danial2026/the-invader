class_name PlayerCannon
extends Node2D

var pos: Vector2 = Vector2.ZERO
var size: Vector2 = GameConfig.CANNON_SPRITE.size
var alive: bool = true
var ammo: int = 100
var shields: int = GameConfig.MAX_SHIELDS
var max_shields: int = GameConfig.MAX_SHIELDS
var hitbox_forgiveness: float = 2.0
var shield_cooldown: int = 0
var primary_cooldown: int = 0
var secondary_cooldown: int = 0
var ammo_regen_timer: int = 0
var hit_flash_ticks: int = 0
var anim_tick: int = 0

var _sprite: Sprite2D
var _ammo_label: Label
var _last_ammo_shown: int = -1
var _last_alive_shown: bool = false
var _last_flash_active: bool = false
var _last_shields_shown: int = -1


func setup(start_pos: Vector2, sprite_sheet: Texture2D) -> void:
	pos = start_pos
	size = GameConfig.CANNON_SPRITE.size
	alive = true
	ammo = 100
	max_shields = GameConfig.MAX_SHIELDS
	shields = max_shields
	shield_cooldown = 0
	primary_cooldown = 0
	secondary_cooldown = 0
	ammo_regen_timer = 0
	hit_flash_ticks = 0
	position = pos

	_sprite = get_node_or_null("Sprite2D")
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite2D"
		add_child(_sprite)
	_sprite.texture = sprite_sheet
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.region_rect = GameConfig.CANNON_SPRITE
	_sprite.modulate = Color.WHITE

	_ammo_label = get_node_or_null("AmmoLabel")
	if _ammo_label == null:
		_ammo_label = Label.new()
		_ammo_label.name = "AmmoLabel"
		add_child(_ammo_label)
	_ammo_label.position = Vector2(0, 16)
	_ammo_label.add_theme_font_size_override("font_size", 10)
	_ammo_label.add_theme_color_override("font_color", Color(0.0, 1.0, 1.0, 1.0))
	_update_visuals()


func apply_difficulty(diff: DifficultySettings, reset_shields: bool = false) -> void:
	if diff == null:
		return
	max_shields = maxi(1, diff.starting_shields)
	hitbox_forgiveness = diff.cannon_hitbox_forgiveness
	if reset_shields:
		shields = max_shields
	else:
		shields = mini(shields, max_shields)
	_update_visuals()


func move_by(dx: float, dy: float, game_width: float, window_height: float) -> void:
	pos.x = clampf(pos.x + dx, 0.0, maxf(0.0, game_width - size.x))
	pos.y = clampf(pos.y + dy, 0.0, maxf(0.0, window_height - 50.0))
	position = pos


func hitbox() -> Rect2:
	var r := Rect2(pos, size)
	if shields > 0:
		return r.grow(1.5)
	var f := clampf(hitbox_forgiveness, 0.0, minf(size.x, size.y) * 0.35)
	return r.grow(-f)


func trigger_hit_flash() -> void:
	hit_flash_ticks = 14
	queue_redraw()


func step_tick(frame_loop: int) -> void:
	anim_tick = frame_loop
	if primary_cooldown > 0:
		primary_cooldown -= 1
	if secondary_cooldown > 0:
		secondary_cooldown -= 1
	if shield_cooldown > 0:
		shield_cooldown -= 1
	if hit_flash_ticks > 0:
		hit_flash_ticks -= 1
	if alive and ammo < 12:
		ammo_regen_timer += 1
		if ammo_regen_timer >= 12:
			ammo += 1
			ammo_regen_timer = 0
	elif alive and ammo < 100:
		ammo_regen_timer += 1
		if ammo_regen_timer >= 45:
			ammo += 1
			ammo_regen_timer = 0
	_update_visuals()


func kill() -> void:
	alive = false
	hit_flash_ticks = 18
	if _sprite != null:
		_sprite.region_rect = GameConfig.CANNON_EXPLODE
		_sprite.modulate = Color(1.0, 0.55, 0.3, 1.0)
	_update_visuals()


func _update_visuals() -> void:
	position = pos
	if _sprite != null and alive:
		if hit_flash_ticks > 0:
			_sprite.modulate = Color(1.0, 0.4, 0.4, 1.0)
		elif shield_cooldown > 0 and (shield_cooldown % 4) < 2:
			_sprite.modulate = Color(0.7, 1.0, 1.0, 0.65)
		else:
			_sprite.modulate = Color.WHITE
	if _ammo_label != null and (_last_ammo_shown != ammo or _last_alive_shown != alive):
		_last_ammo_shown = ammo
		_last_alive_shown = alive
		_ammo_label.visible = alive
		if alive:
			_ammo_label.text = "AMMO: %d" % ammo
	var flash_now := hit_flash_ticks > 0
	if alive and (shields > 0 or flash_now or _last_flash_active or _last_shields_shown != shields):
		_last_flash_active = flash_now
		_last_shields_shown = shields
		queue_redraw()
	elif not alive and _last_shields_shown != -1:
		_last_flash_active = false
		_last_shields_shown = -1
		queue_redraw()


func _draw() -> void:
	if not alive:
		return
	if hit_flash_ticks > 0:
		draw_rect(Rect2(-6, -6, size.x + 12, size.y + 12), Color(1.0, 0.2, 0.2, 0.45), false, 2.0)

	if shields <= 0:
		return
	var pulse := anim_tick % 30
	var alpha := (130.0 + float(pulse) * 4.0) / 255.0
	var col: Color
	if shields >= 4:
		col = Color(0.3, 1.0, 0.75, alpha)
	elif shields == 3:
		col = Color(0.0, 1.0, 1.0, alpha)
	elif shields == 2:
		col = Color(1.0, 1.0, 0.0, alpha)
	else:
		col = Color(1.0, 0.27, 0.27, alpha)

	draw_rect(Rect2(-2, -2, size.x + 4, size.y + 4), col, false, 2.0)
	if shields >= 3:
		draw_rect(Rect2(-4, -4, size.x + 8, size.y + 8), Color(0.0, 0.71, 0.86, 0.43), false, 1.0)
