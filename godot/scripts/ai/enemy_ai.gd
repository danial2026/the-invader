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

# Difficulty & pacing scaling (1.0 / 0 defaults keep standalone unit tests exact).
var speed_scale: float = 1.0
var evasion_lookahead_scale: float = 1.0
var evasion_cooldown_ticks: int = 0
var evasion_step_scale: float = 1.0
var min_beam_age_ticks: int = 0
var fire_rate_scale: float = 1.0
var phase_fire_mult: float = 1.0

var _evasion_cooldown: int = 0
var _evasion_burst: int = 0
var _evasion_dir: int = 0
var _threat_buf: Dictionary = {"found": false, "time_to_impact": INF, "predicted_x": 0.0, "evade_dir": 0}
var _evade_res: Dictionary = {"evaded": false, "pos": Vector2.ZERO}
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
			threat_radius = 12.0
			lookahead = 24.0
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
			threat_radius = 16.0
			lookahead = 24.0

	move_timer = _rng.randi_range(10, 39)


func apply_difficulty(diff: DifficultySettings) -> void:
	if diff == null:
		return
	speed_scale = diff.enemy_speed_scale
	evasion_lookahead_scale = diff.enemy_evasion_lookahead_scale
	evasion_cooldown_ticks = diff.enemy_evasion_cooldown_ticks
	evasion_step_scale = diff.enemy_evasion_step_scale
	min_beam_age_ticks = diff.enemy_min_beam_age_ticks
	fire_rate_scale = diff.enemy_fire_rate_scale


## Advances one 60Hz tactical update on enemy_state ({pos, size, alive}) and returns true if requesting shot.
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
	if _evasion_cooldown > 0:
		_evasion_cooldown -= 1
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

	var shoot_chance := shoot_rate * fire_rate_scale * phase_fire_mult
	if cannon_alive:
		var dx := absf((cannon_pos.x + cannon_size.x * 0.5) - (pos.x + size.x * 0.5))
		match personality:
			BioLoader.Personality.SNIPER:
				shoot_chance *= 2.4 if dx <= 35.0 else 0.45
			BioLoader.Personality.STALKER:
				if dx <= 15.0:
					shoot_chance *= 2.0
			BioLoader.Personality.HUNTER:
				if dx <= 30.0:
					shoot_chance *= 1.4

	return _rng.randf() < shoot_chance


func _try_evade(pos: Vector2, size: Vector2, beams: Array, bounds: Rect2, mult: int) -> Dictionary:
	if _evasion_burst > 0:
		_evasion_burst -= 1
		var bstep := maxf(1.5, float(speed * mult) * evasion_step_scale)
		pos.x += float(_evasion_dir) * bstep
		evading = true
		if _evasion_burst == 0:
			_evasion_cooldown = evasion_cooldown_ticks
		_evade_res["evaded"] = true
		_evade_res["pos"] = pos
		return _evade_res

	if _evasion_cooldown > 0:
		_evade_res["evaded"] = false
		_evade_res["pos"] = pos
		return _evade_res

	var eff_lookahead := maxf(4.0, lookahead * evasion_lookahead_scale)
	ThreatEval.evaluate_threat_into(_threat_buf, pos, size, true, beams, threat_radius, eff_lookahead, bounds, min_beam_age_ticks)
	if not _threat_buf["found"]:
		_evade_res["evaded"] = false
		_evade_res["pos"] = pos
		return _evade_res

	_evasion_dir = int(_threat_buf["evade_dir"])
	_evasion_burst = 2 if evasion_cooldown_ticks > 0 else 0
	var step := maxf(1.5, float(speed * mult) * evasion_step_scale)
	pos.x += float(_evasion_dir) * step
	evading = true
	evasion_count += 1
	if _evasion_burst == 0 and evasion_cooldown_ticks > 0:
		_evasion_cooldown = evasion_cooldown_ticks
	_evade_res["evaded"] = true
	_evade_res["pos"] = pos
	return _evade_res


func _move_aggressive(pos: Vector2, size: Vector2, cannon_pos: Vector2, cannon_alive: bool, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 1)
	if ev["evaded"]:
		return ev["pos"]
	if cannon_alive:
		var dx := cannon_pos.x - pos.x
		var step := 1.0 if absf(dx) < 20.0 else float(speed) * speed_scale
		if dx > 10.0:
			pos.x += step
		elif dx < -10.0:
			pos.x -= step
	var max_dive_y := bounds.position.y + bounds.size.y * 0.64
	if move_timer <= 0 and pos.y < max_dive_y:
		pos.y += 14.0 * speed_scale
		move_timer = 45
	return pos


func _move_defensive(pos: Vector2, size: Vector2, cannon_pos: Vector2, cannon_alive: bool, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 3)
	if ev["evaded"]:
		return ev["pos"]
	if cannon_alive:
		var dist := absf(pos.x - cannon_pos.x)
		if dist < 38.0:
			var step := float(speed) * 1.3 * speed_scale
			pos.x += -step if pos.x <= cannon_pos.x else step
		else:
			var center := bounds.position.x + (bounds.size.x - size.x) * 0.5
			if pos.x < center - 4.0:
				pos.x += 1.0 * speed_scale
			elif pos.x > center + 4.0:
				pos.x -= 1.0 * speed_scale
	if pos.y > bounds.position.y + 150.0:
		pos.y -= 1.0 * speed_scale
	return pos


func _move_chaotic(pos: Vector2, size: Vector2, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 2)
	if ev["evaded"]:
		var epos: Vector2 = ev["pos"]
		if _rng.randf() < 0.25:
			epos.y += (-5.0 if _rng.randi_range(0, 1) == 0 else 5.0) * speed_scale
		return epos

	if move_timer <= 0:
		direction = -1 if _rng.randi_range(0, 1) == 0 else 1
		vertical_speed = [-2, 0, 2][_rng.randi_range(0, 2)]
		move_timer = _rng.randi_range(8, 28)
		if _rng.randf() < 0.25:
			pos.y += (-12.0 if _rng.randi_range(0, 1) == 0 else 12.0) * speed_scale
	pos.x += float(speed * direction) * speed_scale
	pos.y += float(vertical_speed) * speed_scale
	return pos


func _move_hunter(pos: Vector2, size: Vector2, cannon_pos: Vector2, cannon_alive: bool, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 2)
	if ev["evaded"]:
		return ev["pos"]
	if cannon_alive:
		var lead_x := clampf(cannon_pos.x + cannon_vx * 6.0, bounds.position.x, bounds.end.x - size.x)
		var dx := lead_x - pos.x
		if absf(dx) > 6.0:
			var step := float(speed) * speed_scale
			pos.x += step if dx > 0.0 else -step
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
			var step := maxf(0.5, float(speed) * speed_scale)
			pos.x += step if dx > 0.0 else -step
			if pos.y < cannon_pos.y - 170.0 and _rng.randf() < 0.12:
				pos.y += 1.0 * speed_scale
	return pos


func _move_berserker(pos: Vector2, size: Vector2, beams: Array, bounds: Rect2) -> Vector2:
	var ev := _try_evade(pos, size, beams, bounds, 1)
	if ev["evaded"]:
		return ev["pos"]

	phase += 0.15 * speed_scale
	pos.x += float(speed * direction) * speed_scale
	pos.y += roundf(sin(phase) * 3.0) * speed_scale

	var max_x := bounds.end.x - size.x
	if pos.x <= bounds.position.x:
		pos.x = bounds.position.x
		direction = 1
		pos.y += 16.0 * speed_scale
	elif pos.x >= max_x:
		pos.x = max_x
		direction = -1
		pos.y += 16.0 * speed_scale

	var max_combat_y := bounds.end.y - size.y - 90.0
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
		var step := minf(float(speed + 1) * speed_scale, absf(dx))
		pos.x += dir * step
	elif cannon_alive and move_timer > 0:
		var cdx := cannon_pos.x - pos.x
		if absf(cdx) > 12.0 and absf(cdx) < 40.0 and move_timer % 4 == 0:
			pos.x += (1.0 if cdx > 0.0 else -1.0) * speed_scale

	if pos.y > bounds.position.y + 110.0:
		pos.y -= 1.0 * speed_scale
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
