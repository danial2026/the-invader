class_name EnemyAI
extends RefCounted

var enemy_name: String = ""
var personality: int = BioLoader.Personality.CHAOTIC
var speed: int = 3
var shoot_rate: float = 0.005
var direction: int = 1
var move_timer: int = 15
var vertical_speed: int = 0
var threat_radius: float = 12.0
var lookahead: float = 20.0

var anchor_x: float = 0.0
var has_anchor: bool = false
var phase: float = 0.0
var last_cannon_x: float = 0.0
var cannon_vx: float = 0.0
var has_tracked_cannon: bool = false
var evading: bool = false
var evasion_count: int = 0

var _rng: RandomNumberGenerator


func _init(name_str: String = "", prof: int = BioLoader.Personality.CHAOTIC, seed_val: int = 0) -> void:
	enemy_name = name_str
	personality = prof
	_rng = RandomNumberGenerator.new()
	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()

	match personality:
		BioLoader.Personality.AGGRESSIVE:
			speed = 5
			shoot_rate = 0.03
			threat_radius = 6.0
			lookahead = 14.0
		BioLoader.Personality.DEFENSIVE:
			speed = 2
			shoot_rate = 0.011
			threat_radius = 26.0
			lookahead = 32.0
		BioLoader.Personality.CHAOTIC:
			speed = 4
			shoot_rate = 0.02
			threat_radius = 14.0
			lookahead = 20.0
		BioLoader.Personality.HUNTER:
			speed = 4
			shoot_rate = 0.02
			threat_radius = 12.0
			lookahead = 22.0
		BioLoader.Personality.STALKER:
			speed = 1
			shoot_rate = 0.02
			threat_radius = 10.0
			lookahead = 18.0
		BioLoader.Personality.BERSERKER:
			speed = 6
			shoot_rate = 0.038
			threat_radius = 5.0
			lookahead = 12.0
		BioLoader.Personality.SNIPER:
			speed = 2
			shoot_rate = 0.012
			threat_radius = 18.0
			lookahead = 28.0

	move_timer = _rng.randi_range(10, 39)


## Advances one 60Hz tactical update on enemy_state ({pos, size, alive}) and returns true if firing.
func update_enemy(
	enemy_state: Dictionary,
	cannon_pos: Vector2,
	cannon_size: Vector2,
	cannon_alive: bool,
	beams: Array,
	bounds: Rect2
) -> bool:
	if not bool(enemy_state.get("alive", false)):
		return false

	move_timer -= 1
	evading = false

	if cannon_alive:
		if has_tracked_cannon:
			cannon_vx = clampf(cannon_pos.x - last_cannon_x, -15.0, 15.0)
		last_cannon_x = cannon_pos.x
		has_tracked_cannon = true

	var pos: Vector2 = enemy_state["pos"]
	var size: Vector2 = enemy_state["size"]

	match personality:
		BioLoader.Personality.AGGRESSIVE:
			pos = _move_aggressive(pos, size, cannon_pos, cannon_alive, beams, bounds)
		BioLoader.Personality.DEFENSIVE:
			pos = _move_defensive(pos, size, cannon_pos, cannon_alive, beams, bounds)
		BioLoader.Personality.CHAOTIC:
			pos = _move_chaotic(pos, size, beams, bounds)
		BioLoader.Personality.HUNTER:
			pos = _move_hunter(pos, size, cannon_pos, cannon_alive, beams, bounds)
		BioLoader.Personality.STALKER:
			pos = _move_stalker(pos, size, cannon_pos, cannon_alive, beams, bounds)
		BioLoader.Personality.BERSERKER:
			pos = _move_berserker(pos, size, beams, bounds)
		BioLoader.Personality.SNIPER:
			pos = _move_sniper(pos, size, cannon_pos, cannon_alive, beams, bounds)

	pos = _clamp_bounds(pos, size, bounds)
	enemy_state["pos"] = pos

	var shoot_chance := shoot_rate
	if cannon_alive:
		var dx := absf((cannon_pos.x + cannon_size.x * 0.5) - (pos.x + size.x * 0.5))
		match personality:
			BioLoader.Personality.SNIPER:
				shoot_chance *= 3.0 if dx <= 35.0 else 0.4
			BioLoader.Personality.STALKER:
				if dx <= 15.0:
					shoot_chance *= 2.5
			BioLoader.Personality.HUNTER:
				if dx <= 30.0:
					shoot_chance *= 1.6

	return _rng.randf() < shoot_chance


func _try_evade(pos: Vector2, size: Vector2, beams: Array, bounds: Rect2, mult: int) -> Dictionary:
	var threat := ThreatEval.evaluate_threat(pos, size, true, beams, threat_radius, lookahead, bounds)
	if not threat["found"]:
		return {"evaded": false, "pos": pos}
	var step := maxi(2, speed * mult)
	pos.x += float(threat["evade_dir"] * step)
	evading = true
	evasion_count += 1
	return {"evaded": true, "pos": pos}


func _move_aggressive(pos: Vector2, size: Vector2, cannon_pos: Vector2, cannon_alive: bool, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 1)
	if ev["evaded"]:
		return ev["pos"]
	if cannon_alive:
		var dx := cannon_pos.x - pos.x
		var step := 1 if absf(dx) < 20.0 else speed
		if dx > 10.0:
			pos.x += step
		elif dx < -10.0:
			pos.x -= step
	var max_dive_y := bounds.position.y + bounds.size.y * 0.66
	if move_timer <= 0 and pos.y < max_dive_y:
		pos.y += 15.0
		move_timer = 40
	return pos


func _move_defensive(pos: Vector2, size: Vector2, cannon_pos: Vector2, cannon_alive: bool, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 3)
	if ev["evaded"]:
		return ev["pos"]
	if cannon_alive:
		var dist := absf(pos.x - cannon_pos.x)
		if dist < 55.0:
			pos.x += float(-speed * 2 if pos.x <= cannon_pos.x else speed * 2)
		else:
			var center := bounds.position.x + (bounds.size.x - size.x) * 0.5
			if pos.x < center - 4.0:
				pos.x += 1.0
			elif pos.x > center + 4.0:
				pos.x -= 1.0
	if pos.y > bounds.position.y + 160.0:
		pos.y -= 1.0
	return pos


func _move_chaotic(pos: Vector2, size: Vector2, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 2)
	if ev["evaded"]:
		var epos: Vector2 = ev["pos"]
		if _rng.randf() < 0.35:
			epos.y += -6.0 if _rng.randi_range(0, 1) == 0 else 6.0
		return epos

	if move_timer <= 0:
		direction = -1 if _rng.randi_range(0, 1) == 0 else 1
		vertical_speed = [-2, 0, 2][_rng.randi_range(0, 2)]
		move_timer = _rng.randi_range(5, 24)
		if _rng.randf() < 0.3:
			pos.y += -15.0 if _rng.randi_range(0, 1) == 0 else 15.0
	pos.x += float(speed * direction)
	pos.y += float(vertical_speed)
	return pos


func _move_hunter(pos: Vector2, size: Vector2, cannon_pos: Vector2, cannon_alive: bool, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 2)
	if ev["evaded"]:
		return ev["pos"]
	if cannon_alive:
		var lead_x := clampf(cannon_pos.x + cannon_vx * 6.0, bounds.position.x, bounds.end.x - size.x)
		var dx := lead_x - pos.x
		if absf(dx) > 6.0:
			pos.x += float(speed if dx > 0.0 else -speed)
	return pos


func _move_stalker(pos: Vector2, size: Vector2, cannon_pos: Vector2, cannon_alive: bool, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 2)
	if ev["evaded"]:
		return ev["pos"]
	if cannon_alive:
		var dx := cannon_pos.x - pos.x
		if absf(dx) < 10.0:
			move_timer = 20
		elif move_timer <= 0:
			pos.x += float(speed if dx > 0.0 else -speed)
			if pos.y < cannon_pos.y - 160.0 and _rng.randf() < 0.15:
				pos.y += 1.0
	return pos


func _move_berserker(pos: Vector2, size: Vector2, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 1)
	if ev["evaded"]:
		return ev["pos"]

	phase += 0.18
	pos.x += float(speed * direction)
	pos.y += roundf(sin(phase) * 3.0)

	var max_x := bounds.end.x - size.x
	if pos.x <= bounds.position.x:
		pos.x = bounds.position.x
		direction = 1
		pos.y += 18.0
	elif pos.x >= max_x:
		pos.x = max_x
		direction = -1
		pos.y += 18.0

	var max_combat_y := bounds.end.y - size.y - 80.0
	if max_combat_y > bounds.position.y and pos.y > max_combat_y:
		pos.y = bounds.position.y + 30.0
	return pos


func _move_sniper(pos: Vector2, size: Vector2, cannon_pos: Vector2, cannon_alive: bool, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 2)
	if ev["evaded"]:
		has_anchor = false
		return ev["pos"]

	var span := maxf(20.0, bounds.size.x - size.x)
	if not has_anchor or move_timer <= -120:
		var anchors := [
			bounds.position.x + span * 0.15,
			bounds.position.x + span * 0.50,
			bounds.position.x + span * 0.85,
		]
		anchor_x = anchors[_rng.randi_range(0, anchors.size() - 1)]
		has_anchor = true
		move_timer = 80

	var dx := anchor_x - pos.x
	if absf(dx) > 4.0:
		var dir := 1.0 if dx > 0.0 else -1.0
		var step := minf(float(speed + 1), absf(dx))
		pos.x += dir * step
	elif cannon_alive and move_timer > 0:
		var cdx := cannon_pos.x - pos.x
		if absf(cdx) > 12.0 and absf(cdx) < 40.0 and move_timer % 4 == 0:
			pos.x += 1.0 if cdx > 0.0 else -1.0

	if pos.y > bounds.position.y + 110.0:
		pos.y -= 1.0
	return pos


func _clamp_bounds(pos: Vector2, size: Vector2, bounds: Rect2) -> Vector2:
	var max_x := maxf(bounds.position.x, bounds.end.x - size.x)
	var max_y := maxf(bounds.position.y, bounds.end.y - size.y)

	if pos.x < bounds.position.x:
		pos.x = bounds.position.x
		direction = 1
	elif pos.x > max_x:
		pos.x = max_x
		direction = -1

	if pos.y < bounds.position.y:
		pos.y = bounds.position.y
		vertical_speed = 2
	elif pos.y > max_y:
		pos.y = max_y
		vertical_speed = -2
	return pos
