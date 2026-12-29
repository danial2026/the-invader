class_name GameConfig
extends RefCounted

const WINDOW_WIDTH := 1100
const WINDOW_HEIGHT := 600
const GAME_WIDTH := 600
const UI_WIDTH := 500
const ALIENS_PER_ROW := 8
const BOMB_SPEED := 10.0
const MAX_SHIELDS := 3

const PRIMARY_COOLDOWN_TICKS := 6
const SECONDARY_COOLDOWN_TICKS := 18
const MAX_PRIMARY_BEAMS := 6
const MAX_SECONDARY_BEAMS := 3

const CANNON_SPRITE := Rect2(20, 47, 18, 13)
const CANNON_EXPLODE := Rect2(0, 46, 16, 12)
const ALIEN_SPRITES := [
	Rect2(0, 0, 20, 14),
	Rect2(0, 14, 20, 13),
	Rect2(0, 27, 20, 14),
]
const ALIEN_ALT_SPRITES := [
	Rect2(20, 0, 20, 14),
	Rect2(20, 14, 20, 13),
	Rect2(20, 27, 20, 14),
]
const ALIEN_EXPLODE := Rect2(0, 59, 16, 10)
const BEAM_SPRITE := Rect2(20, 60, 3, 5)
const BOMB_SPRITE := Rect2(0, 70, 6, 9)


static func load_sprite_sheet(path: String = "res://assets/imgs/sprites.png") -> Texture2D:
	var img := _load_image_safe(path)
	if img != null:
		return ImageTexture.create_from_image(img)
	return _generate_fallback_sprites()


static func load_matrix_background(path: String = "res://assets/imgs/bg.png") -> Texture2D:
	var img := _load_image_safe(path)
	if img == null:
		img = _generate_fallback_bg_image(WINDOW_WIDTH, WINDOW_HEIGHT)
	else:
		img.resize(WINDOW_WIDTH, WINDOW_HEIGHT, Image.INTERPOLATE_LANCZOS)

	# Apply the Matrix green tint matching internal/renderer/renderer.go.
	var tinted := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var gray := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			tinted.set_pixel(x, y, Color(gray * 0.2, minf(1.0, gray * 1.05), gray * 0.3, c.a))
	return ImageTexture.create_from_image(tinted)


static func _load_image_safe(path: String) -> Image:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			var rimg := tex.get_image()
			if rimg != null and not rimg.is_empty():
				if rimg.is_compressed():
					rimg.decompress()
				return rimg
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			return img
	if path.begins_with("res://"):
		var disk_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(disk_path):
			var dimg := Image.load_from_file(disk_path)
			if dimg != null and not dimg.is_empty():
				return dimg
	return null


static func _generate_fallback_bg_image(width: int, height: int) -> Image:
	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.024, 0.008, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5f3759df
	var star_count := (width * height) / 850
	for _i in star_count:
		var sx := rng.randi_range(0, width - 1)
		var sy := rng.randi_range(0, height - 1)
		var b := rng.randf_range(0.35, 1.0)
		img.set_pixel(sx, sy, Color(b * 0.2, b, b * 0.35, 1.0))
	return img


static func _generate_fallback_sprites() -> Texture2D:
	var img := Image.create(40, 80, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_fill_rect(img, 2, 2, 16, 10, Color(0.9, 0.16, 0.16, 1.0))
	_fill_rect(img, 22, 2, 16, 10, Color(1.0, 0.28, 0.28, 1.0))
	_fill_rect(img, 2, 16, 16, 10, Color(0.92, 0.92, 0.92, 1.0))
	_fill_rect(img, 22, 16, 16, 10, Color(0.78, 0.86, 1.0, 1.0))
	_fill_rect(img, 2, 29, 16, 10, Color(0.94, 0.9, 0.16, 1.0))
	_fill_rect(img, 22, 29, 16, 10, Color(1.0, 0.78, 0.16, 1.0))
	_fill_rect(img, 2, 48, 12, 8, Color(1.0, 0.62, 0.16, 1.0))
	_fill_rect(img, 20, 50, 18, 8, Color(0.94, 0.94, 0.94, 1.0))
	_fill_rect(img, 27, 47, 4, 4, Color(0.94, 0.94, 0.94, 1.0))
	_fill_rect(img, 2, 60, 12, 8, Color(1.0, 0.47, 0.16, 1.0))
	_fill_rect(img, 20, 60, 2, 5, Color(0.39, 1.0, 0.39, 1.0))
	_fill_rect(img, 2, 70, 4, 8, Color(1.0, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(img)


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, c: Color) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			img.set_pixel(x, y, c)
