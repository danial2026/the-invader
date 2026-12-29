extends RefCounted

## Non-omniscient, reaction-delayed human-style playtest controller.
## Consumes ONLY delayed screen-space visual snapshots (positions & sizes of active sprites).

enum Style {
	BEGINNER,
	STANDARD,
	EXPERT,
}

var style: int = Style.STANDARD
var reaction_delay_ticks: int = 11
var aim_jitter: float = 8.0
var mistake_prob: float = 0.08
var threat_horizon_px: float = 210.0
var secondary_prob: float = 0.35
var fire_hesitation_prob: float = 0.12

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _history: Array[Dictionary] = []
var _prev_bombs: Dictionary = {}
var _aim_offset: float = 0.0
var _aim_retarget_timer: int = 0
var _panic_dir: int = 0
var _panic_timer: int = 0
var _tick: int = 0


func configure(playstyle: int, seed_val: int) -> void:
	style = playstyle
	_rng.seed = seed_val
	_history.clear()
	_prev_bombs.clear()
	_tick = 0
	_panic_timer = 0
	_aim_retarget_timer = 0

	match style:
		Style.BEGINNER:
			reaction_delay_ticks = 18  # ~300ms reaction time
			aim_jitter = 18.0
			mistake_prob = 0.24
			threat_horizon_px = 135.0
			secondary_prob = 0.05
			fire_hesitation_prob = 0.35
		Style.STANDARD:
			reaction_delay_ticks = 11  # ~183ms reaction time
			aim_jitter = 8.0
			mistake_prob = 0.09
			threat_horizon_px = 220.0
			secondary_prob = 0.35
			fire_hesitation_prob = 0.14
		Style.EXPERT:
			reaction_delay_ticks = 5   # ~83ms reaction time
			aim_jitter = 3.0
			mistake_prob = 0.02
			threat_horizon_px = 340.0
			secondary_prob = 0.75
			fire_hesitation_prob = 0.03


static func style_name(s: int) -> String:
	match s:
		Style.BEGINNER:
			return "beginner"
		Style.STANDARD:
			return "standard"
		Style.EXPERT:
			return "expert"
		_:
			return "unknown"


## Observes ONLY visible screen coordinates and pushes to the delayed visual buffer.
func observe_screen(cannon_pos: Vector2, cannon_size: Vector2, cannon_alive: bool, aliens: Array, bombs: Array, beams: Array) -> void:
	var vis_aliens: Array[Dictionary] = []
	for a in aliens:
		if a != null and a.alive and a.visible:
			vis_aliens.append({"pos": a.pos, "size": a.size})

	var vis_bombs: Array[Dictionary] = []
	for b in bombs:
		if b != null and b.alive:
			vis_bombs.append({"id": b.get_instance_id(), "pos": b.pos, "size": b.size})

	_history.append({
		"cannon_pos": cannon_pos,
		"cannon_size": cannon_size,
		"cannon_alive": cannon_alive,
		"aliens": vis_aliens,
		"bombs": vis_bombs,
		"beam_count": beams.size(),
	})
	if _history.size() > reaction_delay_ticks + 4:
		_history.pop_front()


func decide_inputs(bounds: Rect2) -> Dictionary:
	_tick += 1
	var cmd := {
		"left": false,
		"right": false,
		"up": false,
		"down": false,
		"fire_primary": false,
		"fire_secondary": false,
	}

	if _history.is_empty():
		return cmd

	# Read the delayed visual frame (human perception lag).
	var idx := maxi(0, _history.size() - 1 - reaction_delay_ticks)
	var view: Dictionary = _history[idx]
	if not bool(view["cannon_alive"]):
		return cmd

	var cpos: Vector2 = view["cannon_pos"]
	var csize: Vector2 = view["cannon_size"]
	var c_center := cpos + csize * 0.5
	var vis_aliens: Array = view["aliens"]
	var vis_bombs: Array = view["bombs"]

	if _aim_retarget_timer <= 0:
		_aim_offset = _rng.randf_range(-aim_jitter, aim_jitter)
		_aim_retarget_timer = _rng.randi_range(12, 28)
	else:
		_aim_retarget_timer -= 1

	# Estimate visible bomb vertical/horizontal motion purely by comparing two delayed frames.
	var bomb_vels := {}
	for b in vis_bombs:
		var bid: int = b["id"]
		if _prev_bombs.has(bid):
			var prev_pos: Vector2 = _prev_bombs[bid]
			bomb_vels[bid] = b["pos"] - prev_pos
		else:
			bomb_vels[bid] = Vector2(0.0, 8.0)
	_prev_bombs.clear()
	for b in vis_bombs:
		_prev_bombs[b["id"]] = b["pos"]

	# 1. Check incoming visible threats within player's awareness horizon.
	if _panic_timer > 0:
		_panic_timer -= 1
		if _panic_dir < 0:
			cmd["left"] = true
		elif _panic_dir > 0:
			cmd["right"] = true
	else:
		var worst_threat_dist := INF
		var threat_x := 0.0
		var overhead_bomb := false
		var danger_found := false

		for b in vis_bombs:
			var bpos: Vector2 = b["pos"]
			var bsize: Vector2 = b["size"]
			var b_center := bpos + bsize * 0.5
			var dy := c_center.y - b_center.y
			if dy < -10.0 or dy > threat_horizon_px:
				continue

			var est_vel: Vector2 = bomb_vels.get(b["id"], Vector2(0.0, 8.0))
			var pred_x := b_center.x
			if style == Style.EXPERT and est_vel.y > 0.5:
				var frames_est := clampf(dy / est_vel.y, 0.0, 20.0)
				pred_x += est_vel.x * frames_est

			var dx := absf(pred_x - c_center.x)
			if dx <= 16.0 and dy > 35.0:
				overhead_bomb = true
			if dx <= 30.0 and dy < worst_threat_dist:
				worst_threat_dist = dy
				threat_x = pred_x
				danger_found = true

		# Also avoid diving visible enemies near the bottom lane.
		if not danger_found:
			for a in vis_aliens:
				var apos: Vector2 = a["pos"]
				var asize: Vector2 = a["size"]
				var dy := cpos.y - (apos.y + asize.y)
				if dy <= 55.0 and dy >= -20.0:
					var acx := apos.x + asize.x * 0.5
					if absf(acx - c_center.x) <= 32.0:
						threat_x = acx
						danger_found = true
						break

		if danger_found:
			var evade_dir := -1 if threat_x >= c_center.x else 1
			if _rng.randf() < mistake_prob:
				# Human panic / misread dodge direction.
				evade_dir = -evade_dir
			if evade_dir < 0 and cpos.x <= bounds.position.x + 14.0:
				evade_dir = 1
			elif evade_dir > 0 and cpos.x + csize.x >= bounds.end.x - 14.0:
				evade_dir = -1

			if evade_dir < 0:
				cmd["left"] = true
			else:
				cmd["right"] = true

			if style == Style.BEGINNER and _rng.randf() < 0.35:
				_panic_dir = evade_dir
				_panic_timer = _rng.randi_range(4, 9)

			if overhead_bomb and _rng.randf() < secondary_prob:
				cmd["fire_secondary"] = true
			return cmd

	# 2. Maintain comfortable vertical anchor near bottom baseline.
	var desired_y := bounds.end.y - 50.0
	if cpos.y < desired_y - 12.0:
		cmd["down"] = true
	elif style == Style.EXPERT and cpos.y > desired_y + 4.0:
		cmd["up"] = true

	# 3. Pick visible target (Beginners wander/chase horizontally; Experts prioritize low/close threats).
	if vis_aliens.is_empty():
		return cmd

	var best_alien: Dictionary = vis_aliens[0]
	var best_score := INF
	for a in vis_aliens:
		var apos: Vector2 = a["pos"]
		var asize: Vector2 = a["size"]
		var acx := apos.x + asize.x * 0.5
		var horiz := absf(acx - c_center.x)
		var score := horiz
		if style == Style.EXPERT:
			score -= apos.y * 0.45
		elif style == Style.STANDARD:
			score -= apos.y * 0.20
		if score < best_score:
			best_score = score
			best_alien = a

	var target_x := float(best_alien["pos"].x) + float(best_alien["size"].x) * 0.5 + _aim_offset
	var align_tol := 12.0 if style == Style.BEGINNER else (8.0 if style == Style.STANDARD else 5.0)

	if target_x < c_center.x - align_tol:
		cmd["left"] = true
	elif target_x > c_center.x + align_tol:
		cmd["right"] = true

	# Occasional unforced movement drift for Beginner.
	if style == Style.BEGINNER and _rng.randf() < 0.08:
		cmd["left"] = not cmd["left"]

	# 4. Fire weapons using real input flags when reasonably aligned.
	var fire_window := 22.0 if style == Style.BEGINNER else (16.0 if style == Style.STANDARD else 12.0)
	if absf(target_x - c_center.x) <= fire_window and _rng.randf() > fire_hesitation_prob:
		if _rng.randf() < secondary_prob * 0.22:
			cmd["fire_secondary"] = true
		else:
			cmd["fire_primary"] = true

	return cmd
