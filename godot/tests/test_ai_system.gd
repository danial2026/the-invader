extends RefCounted


static func run_all(t) -> void:
	_test_threat_evaluation(t)
	_test_all_seven_profiles_and_bounds(t)
	_test_autopilot_evasion_and_targeting(t)
	_test_evasion_cooldown_and_min_beam_age(t)


static func _test_threat_evaluation(t) -> void:
	var bounds := Rect2(0, 0, 600, 540)
	var enemy_pos := Vector2(300, 100)
	var enemy_size := Vector2(20, 14)

	var direct_beam := {"alive": true, "pos": Vector2(309, 250), "size": Vector2(2, 8), "vel": Vector2(0, -15)}
	var harmless_beam := {"alive": true, "pos": Vector2(500, 200), "size": Vector2(2, 8), "vel": Vector2(0, -15)}

	var res := ThreatEval.evaluate_threat(enemy_pos, enemy_size, true, [harmless_beam, direct_beam], 15.0, 25.0, bounds)
	t.assert_true(bool(res["found"]), "direct beam must trigger trajectory threat")

	var none_res := ThreatEval.evaluate_threat(enemy_pos, enemy_size, true, [harmless_beam], 15.0, 25.0, bounds)
	t.assert_false(bool(none_res["found"]), "far beam must not trigger trajectory threat")

	var angled := {"alive": true, "pos": Vector2(272, 220), "size": Vector2(2, 8), "vel": Vector2(4, -12)}
	var far := {"alive": true, "pos": Vector2(315, 450), "size": Vector2(2, 8), "vel": Vector2(0, -12)}
	var prio := ThreatEval.evaluate_threat(enemy_pos, enemy_size, true, [far, angled], 12.0, 35.0, bounds)
	t.assert_true(bool(prio["found"]), "angled intersecting beam must be detected")
	t.assert_true(float(prio["time_to_impact"]) < 12.0, "soonest threat must be prioritized")

	var edge_beam := {"alive": true, "pos": Vector2(12, 200), "size": Vector2(2, 8), "vel": Vector2(0, -15)}
	var wall := ThreatEval.evaluate_threat(Vector2(0, 100), enemy_size, true, [edge_beam], 15.0, 25.0, bounds)
	t.assert_eq(int(wall["evade_dir"]), 1, "left-wall pinned enemy must evade right (+1)")


static func _test_all_seven_profiles_and_bounds(t) -> void:
	var bounds := Rect2(0, 0, 600, 540)
	var final_y := {}

	for p in [
		BioLoader.Personality.AGGRESSIVE,
		BioLoader.Personality.DEFENSIVE,
		BioLoader.Personality.CHAOTIC,
		BioLoader.Personality.HUNTER,
		BioLoader.Personality.STALKER,
		BioLoader.Personality.BERSERKER,
		BioLoader.Personality.SNIPER,
	]:
		var ctrl := EnemyAI.new("Unit", p, 42)
		var state := {"pos": Vector2(200, 80), "size": Vector2(20, 14), "alive": true}
		var cannon_pos := Vector2(420, 520)

		for tick in 120:
			if tick % 2 == 0:
				cannon_pos.x -= 2.0
			ctrl.update_enemy(state, cannon_pos, Vector2(18, 13), true, [], bounds)
			var pos: Vector2 = state["pos"]
			t.assert_true(pos.x >= bounds.position.x and pos.x <= bounds.end.x - 20.0, "%s X out of bounds" % BioLoader.personality_name(p))
			t.assert_true(pos.y >= bounds.position.y and pos.y <= bounds.end.y - 14.0, "%s Y out of bounds" % BioLoader.personality_name(p))
		final_y[p] = float(state["pos"].y)

	t.assert_true(final_y[BioLoader.Personality.AGGRESSIVE] > final_y[BioLoader.Personality.DEFENSIVE], "Aggressive should dive deeper than Defensive")

	var sniper := EnemyAI.new("Sniper", BioLoader.Personality.SNIPER, 99)
	var s_state := {"pos": Vector2(300, 60), "size": Vector2(20, 14), "alive": true}
	for _i in 60:
		sniper.update_enemy(s_state, Vector2(100, 520), Vector2(18, 13), true, [], bounds)
	t.assert_true(sniper.has_anchor, "Sniper should maintain a persistent tactical anchor")

	var hunter := EnemyAI.new("Hunter", BioLoader.Personality.HUNTER, 7)
	var h_state := {"pos": Vector2(200, 80), "size": Vector2(20, 14), "alive": true}
	var cpos := Vector2(200, 520)
	for _i in 10:
		cpos.x += 10.0
		hunter.update_enemy(h_state, cpos, Vector2(18, 13), true, [], bounds)
	t.assert_true(hunter.cannon_vx > 0.0, "Hunter should track player velocity")


static func _test_autopilot_evasion_and_targeting(t) -> void:
	var bounds := Rect2(0, 0, 600, 540)
	var bot := AutoPilot.new()
	var alien := {"alive": true, "pos": Vector2(300, 80), "size": Vector2(20, 14)}
	var bomb := {"alive": true, "pos": Vector2(306, 440), "size": Vector2(6, 9), "vel": Vector2(0, 10)}

	var act := bot.decide(Vector2(300, 520), Vector2(18, 13), 100, true, [alien], [bomb], [], bounds)
	t.assert_true(act == AutoPilot.Action.MOVE_LEFT or act == AutoPilot.Action.MOVE_RIGHT, "AutoPilot must evade imminent bomb")

	var passed := {"alive": true, "pos": Vector2(306, 560), "size": Vector2(6, 9), "vel": Vector2(0, 10)}
	var act_fire := bot.decide(Vector2(300, 520), Vector2(18, 13), 100, true, [alien], [passed], [], bounds)
	t.assert_true(act_fire == AutoPilot.Action.SHOOT or act_fire == AutoPilot.Action.SHOOT_SECONDARY, "AutoPilot must shoot when aligned and clear")

	var wall_bomb := {"alive": true, "pos": Vector2(12, 460), "size": Vector2(6, 9), "vel": Vector2(0, 10)}
	var wall_act := bot.decide(Vector2(0, 520), Vector2(18, 13), 100, true, [alien], [wall_bomb], [], bounds)
	t.assert_true(wall_act != AutoPilot.Action.MOVE_LEFT, "AutoPilot must not dodge left past wall boundary")


static func _test_evasion_cooldown_and_min_beam_age(t) -> void:
	var bounds := Rect2(0, 0, 600, 520)
	var std := DifficultySettings.load_preset("standard")
	var ai := EnemyAI.new("Test", BioLoader.Personality.DEFENSIVE, 11)
	ai.apply_difficulty(std)

	var enemy := {"pos": Vector2(300, 100), "size": Vector2(20, 14), "alive": true}
	var brand_new_beam := {"alive": true, "pos": Vector2(308, 220), "size": Vector2(3, 10), "vel": Vector2(0, -13.5), "age": 0}
	ai.update_enemy(enemy, Vector2(300, 550), Vector2(18, 13), true, [brand_new_beam], bounds)
	t.assert_false(ai.evading, "enemy must not react on frame 0 before min_beam_age_ticks")

	var aged_beam := {"alive": true, "pos": Vector2(308, 180), "size": Vector2(3, 10), "vel": Vector2(0, -13.5), "age": std.enemy_min_beam_age_ticks}
	ai.update_enemy(enemy, Vector2(300, 550), Vector2(18, 13), true, [aged_beam], bounds)
	t.assert_true(ai.evading, "enemy should evade once beam reaches min_beam_age_ticks within lookahead")

	# Exhaust commit burst, then verify cooldown blocks immediate repeat evasion.
	for _i in 4:
		ai.update_enemy(enemy, Vector2(300, 550), Vector2(18, 13), true, [aged_beam], bounds)
	t.assert_false(ai.evading, "enemy must enter evasion recovery cooldown instead of dodging endlessly")
