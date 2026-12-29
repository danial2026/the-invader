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
	if not enemy_alive or beams.is_empty():
		return {"found": false, "time_to_impact": INF, "predicted_x": 0.0, "evade_dir": 0}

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
		if not bool(beam.get("alive")):
			continue
		if min_beam_age > 0 and int(beam.get("age")) < min_beam_age:
			continue

		var vel: Vector2 = beam.get("vel")
		var vy := vel.y
		if is_zero_approx(vy):
			vy = -15.0
		if vy >= 0.0:
			continue

		var bpos: Vector2 = beam.get("pos")
		var bsize: Vector2 = beam.get("size")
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

	return {
		"found": found,
		"time_to_impact": best_time,
		"predicted_x": best_pred_x,
		"evade_dir": best_dir,
	}
