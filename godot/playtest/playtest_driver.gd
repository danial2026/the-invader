extends SceneTree

const MAIN_SCENE := preload("res://scenes/Main.tscn")
const PlayerAgent := preload("res://playtest/player_agent.gd")

const MAX_SESSION_TICKS := 10800 # 180s at 60Hz cap
const ACTION_NAMES := ["move_left", "move_right", "move_up", "move_down", "fire_primary", "fire_secondary"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var cfg := _parse_args()
	var styles: Array[int] = cfg["styles"]
	var counts: Dictionary = cfg["counts"]
	var difficulty_name: String = cfg["difficulty"]
	var base_seed: int = cfg["seed"]
	var json_out: String = cfg["json_out"]

	var all_results: Array[Dictionary] = []
	var session_id := 0

	for style in styles:
		var num_sessions := int(counts.get(style, 5))
		for i in num_sessions:
			session_id += 1
			var seed_val := base_seed + style * 1000 + i * 37
			var res := await _run_single_session(style, difficulty_name, seed_val, session_id)
			all_results.append(res)
			print("[%s | diff=%s | seed=%d] %s in %.2fs | elim=%d/%d | dmg=%d | hits=%d/%d | first_dmg=%.2fs | frame_us_avg=%.1f | cause=%s" % [
				PlayerAgent.style_name(style).to_upper(),
				res["difficulty"],
				seed_val,
				"WIN" if res["won"] else "LOSS",
				res["duration_sec"],
				res["enemies_eliminated"],
				res["enemy_count"],
				res["damage_received"],
				res["shots_hit"],
				res["shots_fired"],
				res["first_damage_sec"],
				res["avg_frame_us"],
				res["cause"],
			])

	_print_summary(all_results)
	if not json_out.is_empty():
		var f := FileAccess.open(json_out, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(all_results, "  "))
			f.close()

	_release_all_actions()
	quit(0)


func _parse_args() -> Dictionary:
	var out := {
		"styles": [PlayerAgent.Style.BEGINNER, PlayerAgent.Style.STANDARD, PlayerAgent.Style.EXPERT] as Array[int],
		"counts": {
			PlayerAgent.Style.BEGINNER: 5,
			PlayerAgent.Style.STANDARD: 10,
			PlayerAgent.Style.EXPERT: 5,
		},
		"difficulty": "default",
		"seed": 1001,
		"json_out": "",
	}

	var uargs := OS.get_cmdline_user_args()
	var i := 0
	while i < uargs.size():
		var arg := uargs[i]
		match arg:
			"--beginner":
				if i + 1 < uargs.size():
					out["counts"][PlayerAgent.Style.BEGINNER] = int(uargs[i + 1])
					i += 1
			"--standard":
				if i + 1 < uargs.size():
					out["counts"][PlayerAgent.Style.STANDARD] = int(uargs[i + 1])
					i += 1
			"--expert":
				if i + 1 < uargs.size():
					out["counts"][PlayerAgent.Style.EXPERT] = int(uargs[i + 1])
					i += 1
			"--difficulty":
				if i + 1 < uargs.size():
					out["difficulty"] = uargs[i + 1]
					i += 1
			"--seed":
				if i + 1 < uargs.size():
					out["seed"] = int(uargs[i + 1])
					i += 1
			"--json-out":
				if i + 1 < uargs.size():
					out["json_out"] = uargs[i + 1]
					i += 1
		i += 1
	return out


func _run_single_session(style: int, difficulty_name: String, seed_val: int, _session_id: int) -> Dictionary:
	_release_all_actions()
	var game := MAIN_SCENE.instantiate() as MainGame
	root.add_child(game)
	await process_frame

	# If difficulty switching API exists on MainGame, select it cleanly via public setter.
	if difficulty_name != "default" and game.has_method("set_difficulty_by_name"):
		game.call("set_difficulty_by_name", difficulty_name)

	var enemy_count := 7
	game.start_battle(enemy_count, seed_val)

	var agent := PlayerAgent.new()
	agent.configure(style, seed_val + 999)

	var first_dmg_tick := -1
	var prev_damage := 0
	var shield_interactions := 0
	var prev_shields := game.cannon.shields if game.cannon != null else 0
	var total_frame_us: int = 0
	var max_frame_us: int = 0
	var ticks: int = 0
	var last_threat_alien := "unknown"

	var bounds := Rect2(0, 0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)

	while ticks < MAX_SESSION_TICKS and game.state == MainGame.GameState.PLAYING:
		ticks += 1

		var cannon_pos := game.cannon.pos if game.cannon != null else Vector2.ZERO
		var cannon_size := game.cannon.size if game.cannon != null else Vector2.ZERO
		var cannon_alive := game.cannon != null and game.cannon.alive

		agent.observe_screen(cannon_pos, cannon_size, cannon_alive, game.aliens, game.bombs, game.beams)
		var cmd := agent.decide_inputs(bounds)
		_apply_input_actions(cmd)

		# Track closest alien vertically near player for attributing lethal threats.
		for a in game.aliens:
			if a != null and a.alive:
				if a.pos.y > 260 or absf((a.pos.x + a.size.x * 0.5) - (cannon_pos.x + cannon_size.x * 0.5)) < 28.0:
					last_threat_alien = "%s (%s)" % [a.alien_name, BioLoader.personality_name(a.personality)]

		var t0 := Time.get_ticks_usec()
		game._physics_process(1.0 / 60.0)
		var dt_us := Time.get_ticks_usec() - t0
		total_frame_us += dt_us
		if dt_us > max_frame_us:
			max_frame_us = dt_us

		if game.stats.damage_received > prev_damage:
			if first_dmg_tick < 0:
				first_dmg_tick = ticks
			prev_damage = game.stats.damage_received
		var cur_shields := game.cannon.shields if game.cannon != null else 0
		if cur_shields < prev_shields:
			shield_interactions += prev_shields - cur_shields
			prev_shields = cur_shields

	_release_all_actions()

	var won := game.outcome == SessionStats.Outcome.VICTORY
	var elim_count := 0
	var surv_count := 0
	for a in game.aliens:
		if a != null:
			if a.alive:
				surv_count += 1
			else:
				elim_count += 1
	var duration_sec := float(ticks) / 60.0
	var first_dmg_sec := float(first_dmg_tick) / 60.0 if first_dmg_tick >= 0 else -1.0
	var death_sec := -1.0 if won else duration_sec
	var hit_rate := (float(game.stats.shots_hit) * 100.0 / float(game.stats.shots_fired)) if game.stats.shots_fired > 0 else 0.0

	var cause := "victory"
	if not won:
		if ticks >= MAX_SESSION_TICKS:
			cause = "timeout_180s"
		elif game.cannon == null or not game.cannon.alive:
			cause = "hull_destroyed_near_" + last_threat_alien
		else:
			cause = "other_loss"

	var resolved_diff := difficulty_name
	if resolved_diff == "default" and game.has_method("get_difficulty_name"):
		resolved_diff = str(game.call("get_difficulty_name"))

	var result := {
		"style": PlayerAgent.style_name(style),
		"difficulty": resolved_diff,
		"seed": seed_val,
		"won": won,
		"ticks": ticks,
		"duration_sec": duration_sec,
		"first_damage_sec": first_dmg_sec,
		"death_sec": death_sec,
		"enemy_count": game.aliens.size(),
		"enemies_eliminated": elim_count,
		"enemies_surviving": surv_count,
		"damage_received": game.stats.damage_received,
		"shield_interactions": shield_interactions,
		"shots_fired": game.stats.shots_fired,
		"shots_hit": game.stats.shots_hit,
		"bombs_intercepted": game.stats.bombs_intercepted,
		"hit_rate_pct": hit_rate,
		"avg_frame_us": float(total_frame_us) / float(maxi(1, ticks)),
		"max_frame_us": max_frame_us,
		"cause": cause,
	}

	game.queue_free()
	await process_frame
	return result


func _apply_input_actions(cmd: Dictionary) -> void:
	_set_action("move_left", bool(cmd.get("left", false)))
	_set_action("move_right", bool(cmd.get("right", false)))
	_set_action("move_up", bool(cmd.get("up", false)))
	_set_action("move_down", bool(cmd.get("down", false)))
	_set_action("fire_primary", bool(cmd.get("fire_primary", false)))
	_set_action("fire_secondary", bool(cmd.get("fire_secondary", false)))


func _set_action(action_name: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action_name)
	else:
		Input.action_release(action_name)


func _release_all_actions() -> void:
	for a in ACTION_NAMES:
		Input.action_release(a)


func _print_summary(results: Array[Dictionary]) -> void:
	var by_style := {}
	for r in results:
		var s: String = r["style"]
		if not by_style.has(s):
			by_style[s] = []
		by_style[s].append(r)

	print("\n=== PLAYTEST SUMMARY ===")
	for s in by_style.keys():
		var arr: Array = by_style[s]
		var wins := 0
		var dur_sum := 0.0
		var dmg_sum := 0.0
		var elim_sum := 0.0
		var first_dmg_sum := 0.0
		var first_dmg_n := 0
		var death_sum := 0.0
		var death_n := 0
		var hits_sum := 0
		var fired_sum := 0
		var shield_sum := 0
		var frame_us_sum := 0.0
		for r in arr:
			if r["won"]:
				wins += 1
			else:
				death_sum += float(r["death_sec"])
				death_n += 1
			dur_sum += float(r["duration_sec"])
			dmg_sum += float(r["damage_received"])
			elim_sum += float(r["enemies_eliminated"])
			if float(r["first_damage_sec"]) >= 0.0:
				first_dmg_sum += float(r["first_damage_sec"])
				first_dmg_n += 1
			hits_sum += int(r["shots_hit"])
			fired_sum += int(r["shots_fired"])
			shield_sum += int(r["shield_interactions"])
			frame_us_sum += float(r["avg_frame_us"])

		var n := arr.size()
		var win_pct := float(wins) * 100.0 / float(n)
		var avg_first := (first_dmg_sum / float(first_dmg_n)) if first_dmg_n > 0 else -1.0
		var avg_death := (death_sum / float(death_n)) if death_n > 0 else -1.0
		var acc := (float(hits_sum) * 100.0 / float(fired_sum)) if fired_sum > 0 else 0.0
		print("Style=%s | Sessions=%d | Wins=%d | Losses=%d | WinRate=%.1f%% | AvgDur=%.2fs | AvgFirstDmg=%.2fs | AvgDeath=%.2fs | AvgElim=%.2f | AvgDmg=%.2f | AvgShieldHits=%.2f | HitRate=%.1f%% (%d/%d) | AvgFrame=%.1fus" % [
			s, n, wins, n - wins, win_pct, dur_sum / n, avg_first, avg_death, elim_sum / n, dmg_sum / n, float(shield_sum) / n, acc, hits_sum, fired_sum, frame_us_sum / n
		])
