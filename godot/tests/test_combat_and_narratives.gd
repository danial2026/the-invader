extends RefCounted

const MAIN_SCENE := preload("res://scenes/Main.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")


static func run_all(t) -> void:
	await _test_movement_and_dual_projectiles(t)
	await _test_shields_and_defeat_narrative(t)
	await _test_evasion_and_victory_narrative(t)


static func _spawn_game(t) -> MainGame:
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame
	game.start_battle(1, 17)
	return game


static func _test_movement_and_dual_projectiles(t) -> void:
	var game := await _spawn_game(t)
	game.aliens[0].pos = Vector2(20, 20)

	var start_pos := game.cannon.pos
	game.step_simulation({"dx": -10.0, "dy": -10.0})
	t.assert_eq(game.cannon.pos, start_pos + Vector2(-10, -10), "manual WASD movement must shift cannon")

	game.cannon.pos = Vector2.ZERO
	game.step_simulation({"dx": -10.0, "dy": -10.0})
	t.assert_eq(game.cannon.pos, Vector2.ZERO, "cannon must clamp at top-left boundary")

	game.cannon.pos = Vector2(GameConfig.GAME_WIDTH - game.cannon.size.x, GameConfig.WINDOW_HEIGHT - 50)
	game.step_simulation({"dx": 20.0, "dy": 20.0})
	t.assert_eq(
		game.cannon.pos,
		Vector2(GameConfig.GAME_WIDTH - game.cannon.size.x, GameConfig.WINDOW_HEIGHT - 50),
		"cannon must clamp at bottom-right boundary"
	)

	# Dual projectiles: Q primary vs E secondary.
	t.assert_true(game.fire_primary(), "primary Q shot should fire")
	t.assert_false(game.fire_primary(), "primary cooldown must prevent same-tick double shot")
	t.assert_true(game.fire_secondary(), "secondary E shot must fire independently while primary cools down")
	t.assert_eq(game.cannon.ammo, 97, "ammo should deduct 1 for primary + 2 for secondary")

	# Verify secondary bomb interception.
	for b in game.beams:
		b.queue_free()
	game.beams.clear()
	game.cannon.secondary_cooldown = 0
	var bomb := PROJECTILE_SCENE.instantiate() as Projectile
	game._playfield.add_child(bomb)
	bomb.setup(
		Vector2(game.cannon.pos.x + game.cannon.size.x - 4.0, game.cannon.pos.y - 20.0),
		Vector2(0, 2),
		Vector2(6, 9),
		Projectile.Kind.ENEMY_BOMB,
		1,
		60,
		0
	)
	game.bombs.append(bomb)
	game.step_simulation({"fire_secondary": true})
	t.assert_eq(game.stats.bombs_intercepted, 1, "secondary bolt must intercept enemy bomb mid-flight")

	game.queue_free()
	await t.process_frame


static func _test_shields_and_defeat_narrative(t) -> void:
	var game := await _spawn_game(t)
	game.aliens[0].pos = Vector2(20, 20)
	t.assert_eq(game.cannon.shields, 3, "cannon starts with 3 shield layers")

	for hit in range(1, 4):
		game.cannon.shield_cooldown = 0
		var bomb := PROJECTILE_SCENE.instantiate() as Projectile
		game._playfield.add_child(bomb)
		bomb.setup(game.cannon.pos + Vector2(4, -2), Vector2(0, 4), Vector2(6, 9), Projectile.Kind.ENEMY_BOMB, 1, 50, 0)
		game.bombs = [bomb]
		game._update_bombs()
		t.assert_eq(game.cannon.shields, 3 - hit, "shield layer %d should absorb impact" % hit)
		t.assert_true(game.cannon.alive, "cannon must remain alive while shields absorb damage")

	game.cannon.shield_cooldown = 0
	var lethal := PROJECTILE_SCENE.instantiate() as Projectile
	game._playfield.add_child(lethal)
	lethal.setup(game.cannon.pos + Vector2(4, -2), Vector2(0, 4), Vector2(6, 9), Projectile.Kind.ENEMY_BOMB, 1, 50, 0)
	game.bombs = [lethal]
	game._update_bombs()

	t.assert_false(game.cannon.alive, "4th hit at 0 shields must destroy cannon")
	t.assert_eq(game.state, MainGame.GameState.GAME_OVER, "defeat must enter GAME_OVER")
	t.assert_true(game.game_over_text.contains("DEFEAT."), "defeat text must appear")
	t.assert_true(game.game_over_text.contains("DAMAGE TAKEN: 4"), "defeat text must show actual damage count")

	game.queue_free()
	await t.process_frame


static func _test_evasion_and_victory_narrative(t) -> void:
	var game := await _spawn_game(t)
	var alien := game.aliens[0]
	alien.pos = Vector2(300, 100)
	game.alien_ai[0] = EnemyAI.new(alien.alien_name, BioLoader.Personality.DEFENSIVE, 5)

	var dodge_beam := PROJECTILE_SCENE.instantiate() as Projectile
	game._playfield.add_child(dodge_beam)
	dodge_beam.setup(Vector2(309, 200), Vector2(0, -15), Vector2(2, 8), Projectile.Kind.PRIMARY, 1, 60, 0)
	game.beams = [dodge_beam]

	var start_x := alien.pos.x
	game.step_simulation()
	t.assert_true(alien.pos.x != start_x, "Defensive alien must evade incoming beam during simulation step")

	# Now hit with direct beam -> victory narrative.
	game.alien_ai[0] = EnemyAI.new(alien.alien_name, BioLoader.Personality.AGGRESSIVE, 5)
	alien.pos = Vector2(300, 100)
	var hit_beam := PROJECTILE_SCENE.instantiate() as Projectile
	game._playfield.add_child(hit_beam)
	hit_beam.setup(Vector2(308, 104), Vector2(0, -15), Vector2(10, 10), Projectile.Kind.PRIMARY, 1, 60, 0)
	game.beams = [hit_beam]
	game.stats.shots_fired = 1
	game._update_aliens()
	game._check_end_conditions()

	t.assert_false(alien.alive, "direct hit must eliminate alien")
	t.assert_eq(game.state, MainGame.GameState.GAME_OVER, "eliminating all aliens must trigger GAME_OVER")
	t.assert_true(game.game_over_text.contains("VICTORY"), "victory narrative must be generated")
	t.assert_true(game.game_over_text.contains("ELIMINATED: 1"), "victory narrative must show ELIMINATED: 1")

	game.queue_free()
	await t.process_frame
