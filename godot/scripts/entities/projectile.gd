class_name Projectile
extends Node2D

enum Kind {
	PRIMARY,
	SECONDARY,
	ENEMY_BOMB,
	ENEMY_BOLT,
}

var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var size: Vector2 = Vector2(3, 10)
var kind: int = Kind.PRIMARY
var damage: int = 1
var max_life: int = 90
var age: int = 0
var pierce: int = 0
var alive: bool = true

var _sprite: Sprite2D


func setup(
	start_pos: Vector2,
	velocity: Vector2,
	proj_size: Vector2,
	proj_kind: int,
	dmg: int = 1,
	ttl: int = 90,
	pierce_count: int = 0,
	sprite_sheet: Texture2D = null
) -> void:
	pos = start_pos
	vel = velocity
	size = proj_size
	kind = proj_kind
	damage = dmg
	max_life = ttl
	age = 0
	pierce = pierce_count
	alive = true
	position = pos

	if kind == Kind.ENEMY_BOMB and sprite_sheet != null:
		_sprite = Sprite2D.new()
		_sprite.texture = sprite_sheet
		_sprite.centered = false
		_sprite.region_enabled = true
		_sprite.region_rect = GameConfig.BOMB_SPRITE
		add_child(_sprite)
	queue_redraw()


func bounds_rect() -> Rect2:
	return Rect2(pos, size)


func step_tick() -> bool:
	if not alive:
		return false
	pos += vel
	position = pos
	if max_life > 0:
		age += 1
		if age >= max_life:
			kill()
			return false
	return true


func kill() -> void:
	alive = false
	visible = false


func _draw() -> void:
	if not alive:
		return
	match kind:
		Kind.PRIMARY:
			draw_rect(Rect2(Vector2(-1, -1), size + Vector2(2, 2)), Color(0.15, 0.85, 0.25, 0.4))
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 1.0, 0.45, 1.0))
			draw_rect(Rect2(Vector2(0.5, 1), Vector2(maxf(1.0, size.x - 1.0), maxf(2.0, size.y - 2.0))), Color(0.9, 1.0, 0.9, 0.95))
		Kind.SECONDARY:
			draw_rect(Rect2(Vector2(-1.5, -1.5), size + Vector2(3, 3)), Color(0.0, 0.75, 1.0, 0.45))
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.95, 1.0, 1.0))
			draw_rect(Rect2(Vector2(1, 2), Vector2(maxf(1.0, size.x - 2.0), maxf(2.0, size.y - 4.0))), Color.WHITE)
		Kind.ENEMY_BOLT:
			draw_rect(Rect2(Vector2(-1, -1), size + Vector2(2, 2)), Color(1.0, 0.25, 0.1, 0.45))
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.63, 0.16, 1.0))
			draw_rect(Rect2(Vector2(1, 2), Vector2(maxf(1.0, size.x - 2.0), maxf(2.0, size.y - 4.0))), Color(1.0, 0.95, 0.7, 1.0))
		Kind.ENEMY_BOMB:
			# Subtle warm glow behind white bomb sprite for contrast against starfield.
			draw_rect(Rect2(Vector2(-1, -1), size + Vector2(2, 2)), Color(1.0, 0.4, 0.2, 0.35))
			if _sprite == null:
				draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.92, 0.8, 1.0))
