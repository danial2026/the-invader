class_name AutoPilot
extends RefCounted

enum Action {
	NONE,
	MOVE_LEFT,
	MOVE_RIGHT,
	SHOOT,
	MOVE_UP,
	MOVE_DOWN,
	SHOOT_SECONDARY,
}

var last_shot: int = 10
var last_secondary_shot: int = 20
var min_shot_gap: int = 8
var secondary_shot_gap: int = 22

var _target_buf: Dictionary = {"pos": Vector2.ZERO, "size": Vector2.ZERO}


func reset() -> void:
	last_shot = 10
	last_secondary_shot = 20


func decide(
	cannon_pos: Vector2,
	cannon_size: Vector2,
	cannon_ammo: int,
	cannon_alive: bool,
	aliens: Array,
	bombs: Array,
	beams: Array,
	bounds: Rect2 = Rect2(0, 0, 600, 550)
) -> int:
	if not cannon_alive:
		return Action.NONE

	last_shot += 1
	last_secondary_shot += 1

	var threat_action := _dodge_threats(cannon_pos, cannon_size, aliens, bombs, bounds)
	if threat_action != Action.NONE:
		return threat_action

	var baseline_y := bounds.end.y - cannon_size.y
	if baseline_y > bounds.position.y and cannon_pos.y < baseline_y - 10.0:
		return Action.MOVE_DOWN

	if not _select_target_into(cannon_pos, cannon_size, aliens, _target_buf):
		return Action.NONE

	var cannon_center_x := cannon_pos.x + cannon_size.x * 0.5
	var tpos: Vector2 = _target_buf["pos"]
	var tsize: Vector2 = _target_buf["size"]
	var target_center_x := tpos.x + tsize.x * 0.5

	if _has_interceptable_bomb(cannon_pos, cannon_size, bombs) and last_secondary_shot >= secondary_shot_gap and cannon_ammo >= 2:
		last_secondary_shot = 0
		return Action.SHOOT_SECONDARY

	if absf(target_center_x - cannon_center_x) <= 8.0 and cannon_ammo > 0:
		if last_secondary_shot >= secondary_shot_gap and cannon_ammo >= 6 and beams.size() < 5 and last_shot >= min_shot_gap:
			last_secondary_shot = 0
			last_shot = 0
			return Action.SHOOT_SECONDARY
		if beams.size() < 4 and last_shot >= min_shot_gap:
			last_shot = 0
			return Action.SHOOT

	if target_center_x < cannon_center_x - 3.0 and cannon_pos.x > bounds.position.x:
		return Action.MOVE_LEFT
	if target_center_x > cannon_center_x + 3.0 and cannon_pos.x + cannon_size.x < bounds.end.x:
		return Action.MOVE_RIGHT

	return Action.NONE


func _has_interceptable_bomb(cannon_pos: Vector2, cannon_size: Vector2, bombs: Array) -> bool:
	var cannon_center_x := cannon_pos.x + cannon_size.x * 0.5
	for bomb in bombs:
		if bomb == null:
			continue
		var is_alive := false
		var bpos := Vector2.ZERO
		var bsize := Vector2.ZERO
		if bomb is Projectile:
			var p: Projectile = bomb
			is_alive = p.alive
			bpos = p.pos
			bsize = p.size
		else:
			is_alive = bool(bomb.get("alive"))
			if not is_alive:
				continue
			bpos = bomb.get("pos")
			bsize = bomb.get("size")
		if not is_alive or bpos.y >= cannon_pos.y:
			continue
		var bomb_center_x := bpos.x + bsize.x * 0.5
		if absf(bomb_center_x - cannon_center_x) <= 10.0 and cannon_pos.y - bpos.y <= 220.0:
			return true
	return false


func _dodge_threats(cannon_pos: Vector2, cannon_size: Vector2, aliens: Array, bombs: Array, bounds: Rect2) -> int:
	var cannon_center_x := cannon_pos.x + cannon_size.x * 0.5
	var cannon_center_y := cannon_pos.y + cannon_size.y * 0.5
	var cannon_half_w := cannon_size.x * 0.5

	var best_time := INF
	var best_pred_x := 0.0
	var found := false

	for bomb in bombs:
		if bomb == null:
			continue
		var is_alive := false
		var bpos := Vector2.ZERO
		var bvel := Vector2.ZERO
		var bsize := Vector2.ZERO
		if bomb is Projectile:
			var p: Projectile = bomb
			is_alive = p.alive
			bpos = p.pos
			bvel = p.vel
			bsize = p.size
		else:
			is_alive = bool(bomb.get("alive"))
			if not is_alive:
				continue
			bpos = bomb.get("pos")
			bvel = bomb.get("vel")
			bsize = bomb.get("size")
		if not is_alive or bpos.y > cannon_pos.y + cannon_size.y:
			continue
		var vy := bvel.y if bvel.y > 0.0 else 10.0
		var bomb_center_x := bpos.x + bsize.x * 0.5
		var bomb_center_y := bpos.y + bsize.y * 0.5
		var t := maxf(0.0, (cannon_center_y - bomb_center_y) / vy)
		if t > 14.0:
			continue
		var pred_x := bomb_center_x + bvel.x * t
		var danger_radius := cannon_half_w + bsize.x * 0.5 + 18.0
		if absf(pred_x - cannon_center_x) <= danger_radius and t < best_time:
			best_time = t
			best_pred_x = pred_x
			found = true

	if not found:
		for alien in aliens:
			if alien == null:
				continue
			var is_alive := false
			var apos := Vector2.ZERO
			var asize := Vector2.ZERO
			if alien is EnemyShip:
				var a: EnemyShip = alien
				is_alive = a.alive and a.active_in_arena
				apos = a.pos
				asize = a.size
			else:
				is_alive = bool(alien.get("alive"))
				if not is_alive:
					continue
				apos = alien.get("pos")
				asize = alien.get("size")
			if not is_alive:
				continue
			var dy := cannon_pos.y - (apos.y + asize.y)
			if dy > 45.0 or dy < -asize.y:
				continue
			var alien_center_x := apos.x + asize.x * 0.5
			if absf(alien_center_x - cannon_center_x) < cannon_half_w + asize.x * 0.5 + 16.0:
				best_pred_x = alien_center_x
				found = true
				break

	if not found:
		return Action.NONE

	return _choose_horizontal_evasion(cannon_pos.x, cannon_size.x, cannon_center_x, best_pred_x, 10.0, bounds)


static func _choose_horizontal_evasion(
	pos_x: float,
	width: float,
	center_x: float,
	threat_x: float,
	step: float,
	bounds: Rect2
) -> int:
	var can_left := pos_x - step >= bounds.position.x
	var can_right := pos_x + width + step <= bounds.end.x

	if threat_x >= center_x:
		if can_left:
			return Action.MOVE_LEFT
		if can_right:
			return Action.MOVE_RIGHT
		return Action.NONE
	if can_right:
		return Action.MOVE_RIGHT
	if can_left:
		return Action.MOVE_LEFT
	return Action.NONE


func _select_target(cannon_pos: Vector2, cannon_size: Vector2, aliens: Array) -> Dictionary:
	var res := {}
	_select_target_into(cannon_pos, cannon_size, aliens, res)
	return res


func _select_target_into(cannon_pos: Vector2, cannon_size: Vector2, aliens: Array, out: Dictionary) -> bool:
	var cannon_center_x := cannon_pos.x + cannon_size.x * 0.5
	var best_pos := Vector2.ZERO
	var best_size := Vector2.ZERO
	var best_score := INF
	var found := false

	for alien in aliens:
		if alien == null:
			continue
		var is_alive := false
		var apos := Vector2.ZERO
		var asize := Vector2.ZERO
		if alien is EnemyShip:
			var a: EnemyShip = alien
			is_alive = a.alive and a.active_in_arena
			apos = a.pos
			asize = a.size
		else:
			is_alive = bool(alien.get("alive"))
			if not is_alive:
				continue
			apos = alien.get("pos")
			asize = alien.get("size")
		if not is_alive:
			continue
		var alien_center_x := apos.x + asize.x * 0.5
		var horiz_dist := absf(alien_center_x - cannon_center_x)
		var score := horiz_dist - apos.y * 0.25
		if score < best_score:
			best_score = score
			best_pos = apos
			best_size = asize
			found = true

	if found:
		out["pos"] = best_pos
		out["size"] = best_size
	return found
