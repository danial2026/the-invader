extends RefCounted

const MAIN_SCENE := preload("res://scenes/Main.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")


static func run_all(t) -> void:
	await _test_difficulty_presets_and_midrun_switch(t)
	await _test_wave_pacing_and_telegraphs(t)
	await _test_ammo_salvage_recharge_and_restart_cleanup(t)
	await _test_hud_card_pool_stability(t)
	await _test_release_metadata_and_assets(t)


static func _send_key(game: MainGame, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	game._unhandled_input(ev)


static func _test_difficulty_presets_and_midrun_switch(t) -> void:
	var relaxed := DifficultySettings.load_preset("relaxed")
	var standard := DifficultySettings.load_preset("standard")
	var intense := DifficultySettings.load_preset("intense")

	t.assert_eq(relaxed.difficulty_id, "relaxed", "relaxed preset id must load")
	t.assert_eq(standard.difficulty_id, "standard", "standard preset id must load")
	t.assert_eq(intense.difficulty_id, "intense", "intense preset id must load")
	t.assert_true(relaxed.enemy_bomb_speed < standard.enemy_bomb_speed and standard.enemy_bomb_speed < intense.enemy_bomb_speed, "bomb speeds must scale across difficulties")
	t.assert_true(relaxed.enemy_telegraph_ticks > standard.enemy_telegraph_ticks and standard.enemy_telegraph_ticks > intense.enemy_telegraph_ticks, "telegraph window must tighten across difficulties")

	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame
	t.assert_eq(game.get_difficulty_name(), "standard", "Standard must be the initial default")

	game.start_battle(7, 101)
	_send_key(game, KEY_1)
	t.assert_eq(game.get_difficulty_name(), "relaxed", "Key 1 must switch to Relaxed mid-session without restarting")
	t.assert_eq(game.alien_ai[0].fire_rate_scale, relaxed.enemy_fire_rate_scale, "active EnemyAI must reflect mid-session difficulty switch")

	_send_key(game, KEY_3)
	t.assert_eq(game.get_difficulty_name(), "intense", "Key 3 must switch to Intense")

	game.queue_free()
	await t.process_frame


static func _test_wave_pacing_and_telegraphs(t) -> void:
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame
	game.set_difficulty_by_name("standard")
	game.start_battle(7, 202)

	t.assert_eq(game.phase, MainGame.BattlePhase.OPENING, "7-enemy battle must start in OPENING phase")
	var initial_active := 0
	for a in game.aliens:
		if a.active_in_arena:
			initial_active += 1
	t.assert_eq(initial_active, game.difficulty.opening_active_count, "OPENING phase must spawn only opening_active_count enemies")

	# Verify telegraphing fires after enemy_telegraph_ticks and cancellation stops firing.
	var shooter := game.aliens[0]
	shooter.entering = false
	shooter.pos.y = 40.0
	shooter.begin_telegraph(3)
	t.assert_true(shooter.is_telegraphing, "enemy must enter telegraph state")
	for _i in 2:
		t.assert_false(shooter.step_telegraph(), "enemy must not fire before telegraph completes")
	t.assert_true(shooter.step_telegraph(), "enemy fires when telegraph reaches 0")

	shooter.begin_telegraph(5)
	shooter.kill()
	t.assert_false(shooter.is_telegraphing, "killing enemy during telegraph must cancel pending attack")

	# Eliminate Opening wave -> triggers MIDDLE phase.
	for a in game.aliens:
		if a.wave_index == 0 and a.alive:
			a.kill()
	game.step_simulation()
	t.assert_eq(game.phase, MainGame.BattlePhase.MIDDLE, "clearing Opening wave must advance to MIDDLE phase")

	# Eliminate Middle wave -> triggers LATE phase.
	for a in game.aliens:
		if a.wave_index == 1 and a.alive:
			a.kill()
	game.step_simulation()
	t.assert_eq(game.phase, MainGame.BattlePhase.LATE, "clearing Middle wave must advance to LATE phase")

	game.queue_free()
	await t.process_frame


static func _test_ammo_salvage_recharge_and_restart_cleanup(t) -> void:
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame
	game.start_battle(2, 303)

	# Test emergency capacitor recharge when ammo < 12.
	game.cannon.ammo = 0
	for _i in 24:
		game.cannon.step_tick(0)
	t.assert_eq(game.cannon.ammo, 2, "capacitor recharge must replenish ammo above 1-bullet deadlock")

	# Test +8 ammo salvage on kill.
	game.cannon.ammo = 20
	var alien := game.aliens[0]
	alien.entering = false
	alien.pos = Vector2(300, 100)
	game.alien_ai[0] = EnemyAI.new(alien.alien_name, BioLoader.Personality.AGGRESSIVE, 5)
	var b := PROJECTILE_SCENE.instantiate() as Projectile
	game._playfield.add_child(b)
	b.setup(Vector2(306, 104), Vector2(0, -13), Vector2(8, 10), Projectile.Kind.PRIMARY, 1, 70, 0)
	game.beams = [b]
	game._update_aliens()
	t.assert_eq(game.cannon.ammo, 28, "eliminating enemy must salvage +8 ammo")

	# Mutate score/shields/projectiles then restart -> verify complete clean reset.
	game.cannon.shields = 1
	game.score = 500
	game.start_battle(3, 404)
	t.assert_eq(game.score, 0, "restart must reset score")
	t.assert_eq(game.cannon.shields, game.cannon.max_shields, "restart must restore shields")
	t.assert_eq(game.beams.size(), 0, "restart must clear beams")
	t.assert_eq(game.bombs.size(), 0, "restart must clear bombs")
	t.assert_eq(game.aliens.size(), 3, "restart must spawn exact new enemy count without duplicates")

	game.queue_free()
	await t.process_frame


static func _test_hud_card_pool_stability(t) -> void:
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame
	game.start_battle(7, 505)

	var pool_count := game._hud._cards_container.get_child_count()
	t.assert_eq(pool_count, BattleHUD.CARD_SLOTS, "HUD must pre-allocate fixed card pool")
	for _i in 60:
		game.step_simulation()
	t.assert_eq(game._hud._cards_container.get_child_count(), pool_count, "60Hz stepping must not allocate or churn HUD card nodes")

	game.queue_free()
	await t.process_frame


static func _test_release_metadata_and_assets(t) -> void:
	t.assert_eq(str(ProjectSettings.get_setting("application/config/version", "")), "1.0.0", "release version must be 1.0.0")
	t.assert_eq(str(ProjectSettings.get_setting("application/config/icon", "")), "res://assets/branding/the-invader-icon.png", "official icon must be configured in project.godot")
	t.assert_true(ResourceLoader.exists("res://assets/branding/the-invader-icon.png"), "branding icon texture must resolve cleanly")
	t.assert_true(FileAccess.file_exists("res://assets/data/aliens.json"), "aliens.json must be accessible from res://")
	var bio_res := BioLoader.load_bios("res://assets/data/aliens.json")
	t.assert_true(bool(bio_res["ok"]), "default bio load must succeed")
	t.assert_eq((bio_res["data"] as Array).size(), 22, "all 22 alien records must load")
