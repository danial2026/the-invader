class_name ExplosionFx
extends Node2D

var ttl: int = 16
var max_ttl: int = 16
var base_color: Color = Color(1.0, 0.75, 0.2, 1.0)
var max_radius: float = 16.0


func setup(center_pos: Vector2, col: Color, radius: float = 16.0, duration: int = 16) -> void:
	position = center_pos
	base_color = col
	max_radius = radius
	ttl = duration
	max_ttl = maxi(1, duration)
	queue_redraw()


func step_tick() -> bool:
	ttl -= 1
	queue_redraw()
	return ttl > 0


func _draw() -> void:
	if ttl <= 0:
		return
	var prog := 1.0 - float(ttl) / float(max_ttl)
	var col := base_color
	col.a = 1.0 - prog
	var r := 3.0 + prog * max_radius
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, col, 2.0)
	for i in 6:
		var ang := float(i) * TAU / 6.0 + prog * 0.6
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(dir * (r * 0.4), dir * r, col, 1.5)
