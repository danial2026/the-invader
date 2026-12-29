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
var size: Vector2 = Vector2(2, 8)
var kind: int = Kind.PRIMARY
var damage: int = 1
var max_life: int = 60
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
	ttl: int = 60,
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
	if not alive or _sprite != null:
		return
	match kind:
		Kind.PRIMARY:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.39, 1.0, 0.39, 1.0))
		Kind.SECONDARY:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.90, 1.0, 1.0))
		Kind.ENEMY_BOLT:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.63, 0.16, 1.0))
		Kind.ENEMY_BOMB:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, 1.0))
