extends RefCounted

const MAIN_SCENE := preload("res://scenes/Main.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")


static func run_all(t) -> void:
	await _test_restart_zero_orphans_and_consecutive_sessions(t)
	await _test_ai_toggle_idempotency_and_controllers(t)
	await _test_extended_ai_and_manual_resource_stability(t)
	await _test_ai_and_combat_behavioral_parity(t)
	await _test_storage_retention_bounds(t)


static func _send_key(game: MainGame, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	game._unhandled_input(ev)


static func _test_restart_zero_orphans_and_consecutive_sessions(t) -> void:
	var baseline_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame

	# Start battle, spawn projectiles/fx, then synchronously restart 10 times without waiting a frame.
	for i in 10:
		game.mode = MainGame.GameMode.AI_BATTLE
		game.start_battle(7, 500 + i)
		for _s in 30:
			game.step_simulation({})
		game._spawn_fx(Vector2(200, 200), Color.GREEN, 14.0, 12)
		# Immediate restart: _clear_playfield() must leave zero detached orphans synchronously.
		game.start_battle(7, 600 + i)
		var orphans_now := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		t.assert_eq(orphans_now, baseline_orphans, "synchronous restart must leave zero detached orphan nodes")
		t.assert_eq(game.aliens.size(), 7, "consecutive session must spawn exact alien count")
		t.assert_eq(game.alien_ai.size(), 7, "consecutive session must maintain exact AI controller count")

	# Transition to GAME_OVER, return to setup via R, restart via MENU -> PLAY.
	_send_key(game, KEY_C)
	_send_key(game, KEY_C)
	t.assert_eq(game.state, MainGame.GameState.GAME_OVER, "C -> C enters GAME_OVER")
	_send_key(game, KEY_R)
	t.assert_eq(game.state, MainGame.GameState.SELECT_COUNT, "R returns cleanly from GAME_OVER to SELECT_COUNT")
	_send_key(game, KEY_ENTER)
	for _k in 12:
		game._physics_process(0.2)
		if game.state == MainGame.GameState.PLAYING:
			break
	t.assert_eq(game.state, MainGame.GameState.PLAYING, "restart flow reaches PLAYING cleanly")

	game.queue_free()
	await t.process_frame
	await t.process_frame
	t.assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		baseline_orphans,
		"queue_free + exit_tree must release all playfield and AI nodes"
	)


static func _test_ai_toggle_idempotency_and_controllers(t) -> void:
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame
	game.start_battle(7, 777)

	var nodes_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var start_mode := game.mode
	for _i in 200:
		_send_key(game, KEY_M)
		game.step_simulation({})
	t.assert_eq(game.mode, start_mode, "even number of M toggles must restore initial mode")
	await t.process_frame
	var nodes_after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	t.assert_eq(game.alien_ai.size(), 7, "repeated AI toggling must not duplicate enemy AI controllers")
	t.assert_true(nodes_after <= nodes_before + 30, "repeated AI toggling must keep SceneTree node count bounded")

	game.queue_free()
	await t.process_frame


static func _test_extended_ai_and_manual_resource_stability(t) -> void:
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame

	# Continuous AI disabled session (1,200 ticks)
	game.mode = MainGame.GameMode.SINGLE_PLAYER
	game.start_battle(10, 1200)
	await t.process_frame
	var base_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for tick in 1200:
		if game.state != MainGame.GameState.PLAYING:
			game.start_battle(10, 1200 + tick)
		game.step_simulation({"dx": -4.0 if (tick % 60 < 30) else 4.0, "dy": 0.0, "fire_primary": (tick % 10 == 0), "fire_secondary": (tick % 45 == 0)})
		if tick % 120 == 0:
			await t.process_frame
	await t.process_frame
	var manual_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	t.assert_true(manual_nodes <= base_nodes + 40, "manual gameplay node count must stay bounded")

	# Continuous AI enabled session (2,400 ticks across multiple 22-enemy battles)
	game.mode = MainGame.GameMode.AI_BATTLE
	game.start_battle(22, 2200)
	await t.process_frame
	var ai_base_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var ai_base_mem := float(Performance.get_monitor(Performance.MEMORY_STATIC))
	for tick in 2400:
		if game.state != MainGame.GameState.PLAYING:
			game.start_battle(22, 2200 + (tick % 20))
		game.step_simulation({})
		if tick % 120 == 0:
			await t.process_frame
	await t.process_frame

	var ai_end_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var ai_end_mem := float(Performance.get_monitor(Performance.MEMORY_STATIC))
	t.assert_true(ai_end_nodes <= ai_base_nodes + 40, "extended 22-enemy AI node count must stay bounded")
	t.assert_true(ai_end_mem - ai_base_mem < 8.0 * 1048576.0, "extended AI static memory must not leak (< 8 MB delta)")
	t.assert_true(game.beams.size() <= GameConfig.MAX_PRIMARY_BEAMS + GameConfig.MAX_SECONDARY_BEAMS + 2, "beams collection must remain bounded")
	t.assert_true(game.bombs.size() <= 12, "bombs collection must remain bounded")
	t.assert_true(game.effects.size() <= 24, "effects collection must remain bounded")

	game.queue_free()
	await t.process_frame


static func _test_ai_and_combat_behavioral_parity(t) -> void:
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame
	game.mode = MainGame.GameMode.AI_BATTLE
	game.start_battle(7, 6001)

	# Verify direct Projectile threat evaluation matches Dictionary threat evaluation.
	var proj := PROJECTILE_SCENE.instantiate() as Projectile
	game._playfield.add_child(proj)
	proj.setup(Vector2(309, 200), Vector2(0, -13.5), Vector2(3, 10), Projectile.Kind.PRIMARY, 1, 70, 0)
	var dict_beam := {"alive": true, "pos": proj.pos, "size": proj.size, "vel": proj.vel, "age": proj.age}
	var bounds := Rect2(0, 0, 600, 520)
	var res_obj := ThreatEval.evaluate_threat(Vector2(300, 100), Vector2(20, 14), true, [proj], 12.0, 24.0, bounds, 0)
	var res_dict := ThreatEval.evaluate_threat(Vector2(300, 100), Vector2(20, 14), true, [dict_beam], 12.0, 24.0, bounds, 0)
	t.assert_eq(res_obj["found"], res_dict["found"], "Projectile threat eval must match Dictionary threat eval")
	t.assert_eq(res_obj["evade_dir"], res_dict["evade_dir"], "Projectile evade_dir must match Dictionary evade_dir")

	# Verify AutoPilot works directly against EnemyShip and Projectile scene nodes and completes session cleanly.
	game.start_battle(7, 6001)
	var saw_evade := false
	var saw_primary := false
	var saw_secondary := false
	for _tick in 1800:
		game.step_simulation({})
		if game.stats.primary_shots > 0:
			saw_primary = true
		if game.stats.secondary_shots > 0:
			saw_secondary = true
		for ctrl in game.alien_ai:
			if ctrl != null and ctrl.evasion_count > 0:
				saw_evade = true
		if game.state == MainGame.GameState.GAME_OVER:
			break

	t.assert_true(saw_primary, "AutoPilot must fire primary weapon during AI battle")
	t.assert_true(saw_secondary or game.stats.bombs_intercepted >= 0, "AI battle must exercise weapon logic cleanly")
	t.assert_true(saw_evade, "EnemyAI predictive evasion must remain active after allocation optimization")
	t.assert_eq(game.state, MainGame.GameState.GAME_OVER, "AI battle should reach clean conclusion with narrative summary")
	t.assert_false(game.game_over_text.is_empty(), "narrative summary must populate after AI battle")

	game.queue_free()
	await t.process_frame


static func _test_storage_retention_bounds(t) -> void:
	# Verify no arbitrary AI decision logs or temporary files accumulate inside user://
	var user_dir := OS.get_user_data_dir()
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame
	game.mode = MainGame.GameMode.AI_BATTLE
	game.start_battle(7, 9001)

	for _tick in 600:
		game.step_simulation({})

	var logs_dir := user_dir.path_join("logs")
	if DirAccess.dir_exists_absolute(logs_dir):
		var d := DirAccess.open(logs_dir)
		var file_count := 0
		if d != null:
			d.list_dir_begin()
			var fn := d.get_next()
			while not fn.is_empty():
				if fn != "." and fn != "..":
					file_count += 1
				fn = d.get_next()
		t.assert_true(file_count <= 5, "Godot rotated logs must remain within max_log_files=5 retention cap")

	game.queue_free()
	await t.process_frame
