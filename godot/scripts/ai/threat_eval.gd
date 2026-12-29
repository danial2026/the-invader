class_name ThreatEval
extends RefCounted


## Predicts whether any upward player projectile will intersect the enemy's
## threat radius within lookahead_frames and returns the soonest impact threat.
static func evaluate_threat(
	enemy_pos: Vector2,
	enemy_size: Vector2,
	enemy_alive: bool,
	beams: Array,
	threat_radius: float,
	lookahead_frames: float,
	bounds: Rect2,
	min_beam_age: int = 0
) -> Dictionary:
	var out := {"found": false, "time_to_impact": INF, "predicted_x": 0.0, "evade_dir": 0}
	evaluate_threat_into(out, enemy_pos, enemy_size, enemy_alive, beams, threat_radius, lookahead_frames, bounds, min_beam_age)
	return out


## Zero-allocation variant writing threat results directly into `out`.
## Accepts both Projectile instances and Dictionary snapshots.
static func evaluate_threat_into(
	out: Dictionary,
	enemy_pos: Vector2,
	enemy_size: Vector2,
	enemy_alive: bool,
	beams: Array,
	threat_radius: float,
	lookahead_frames: float,
	bounds: Rect2,
	min_beam_age: int = 0
) -> void:
	out["found"] = false
	out["time_to_impact"] = INF
	out["predicted_x"] = 0.0
	out["evade_dir"] = 0

	if not enemy_alive or beams.is_empty():
		return

	var enemy_center_x := enemy_pos.x + enemy_size.x * 0.5
	var enemy_center_y := enemy_pos.y + enemy_size.y * 0.5
	var enemy_half_w := enemy_size.x * 0.5
	var enemy_bottom := enemy_pos.y + enemy_size.y

	var best_time := INF
	var best_pred_x := 0.0
	var best_dir := 0
	var found := false

	for beam in beams:
		if beam == null:
			continue

		var is_alive := false
		var age_val := 0
		var vel := Vector2.ZERO
		var bpos := Vector2.ZERO
		var bsize := Vector2.ZERO
		if beam is Projectile:
			var proj: Projectile = beam
			is_alive = proj.alive
			age_val = proj.age
			vel = proj.vel
			bpos = proj.pos
			bsize = proj.size
		else:
			is_alive = bool(beam.get("alive"))
			if not is_alive:
				continue
			age_val = int(beam.get("age", 0))
			vel = beam.get("vel")
			bpos = beam.get("pos")
			bsize = beam.get("size")

		if not is_alive:
			continue
		if min_beam_age > 0 and age_val < min_beam_age:
			continue

		var vy := vel.y
		if is_zero_approx(vy):
			vy = -15.0
		if vy >= 0.0:
			continue

		var beam_center_x := bpos.x + bsize.x * 0.5
		var beam_center_y := bpos.y + bsize.y * 0.5
		if beam_center_y < enemy_pos.y:
			continue

		var t := (enemy_bottom - beam_center_y) / vy
		if t < 0.0:
			t = maxf(0.0, (enemy_center_y - beam_center_y) / vy)
		if t > lookahead_frames:
			continue

		var pred_x := beam_center_x + vel.x * t
		var danger_half_w := enemy_half_w + bsize.x * 0.5 + threat_radius
		if absf(pred_x - enemy_center_x) <= danger_half_w and t < best_time:
			var evade_dir := -1 if pred_x >= enemy_center_x else 1
			if evade_dir < 0 and enemy_pos.x <= bounds.position.x + 4.0 and enemy_pos.x + enemy_size.x + 4.0 < bounds.end.x:
				evade_dir = 1
			elif evade_dir > 0 and enemy_pos.x + enemy_size.x >= bounds.end.x - 4.0 and enemy_pos.x - 4.0 > bounds.position.x:
				evade_dir = -1

			best_time = t
			best_pred_x = pred_x
			best_dir = evade_dir
			found = true

	out["found"] = found
	out["time_to_impact"] = best_time
	out["predicted_x"] = best_pred_x
	out["evade_dir"] = best_dir
