extends RefCounted

const MAIN_SCENE := preload("res://scenes/Main.tscn")


static func run_all(t) -> void:
	await _test_full_scene_state_transitions(t)


static func _send_key(game: MainGame, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	game._unhandled_input(ev)


static func _test_full_scene_state_transitions(t) -> void:
	var game := MAIN_SCENE.instantiate() as MainGame
	t.root.add_child(game)
	await t.process_frame

	t.assert_eq(game.state, MainGame.GameState.MENU, "Main scene starts in MENU")
	_send_key(game, KEY_M)
	t.assert_eq(game.mode, MainGame.GameMode.AI_BATTLE, "M key toggles AI_BATTLE on StartScreen")
	_send_key(game, KEY_ENTER)
	t.assert_eq(game.state, MainGame.GameState.SELECT_COUNT, "Enter moves MENU -> SELECT_COUNT")

	var initial_count := game.selected_count
	_send_key(game, KEY_LEFT)
	t.assert_eq(game.selected_count, initial_count - 1, "Left arrow decrements enemy count")
	_send_key(game, KEY_ENTER)
	t.assert_eq(game.state, MainGame.GameState.LOADING, "Enter moves SELECT_COUNT -> LOADING")

	# Advance loading ticks deterministically.
	for _i in 10:
		game._physics_process(0.16)
		if game.state == MainGame.GameState.PLAYING:
			break
	t.assert_eq(game.state, MainGame.GameState.PLAYING, "Loading completes into PLAYING")
	t.assert_eq(game.aliens.size(), initial_count - 1, "Battle spawns exact selected enemy count")

	# Pause freezes active_frames.
	_send_key(game, KEY_P)
	t.assert_eq(game.state, MainGame.GameState.PAUSED, "P enters PAUSED")
	var paused_frames := game.stats.active_frames
	game._physics_process(0.016)
	t.assert_eq(game.stats.active_frames, paused_frames, "Paused state freezes gameplay ticks")

	# Cancel confirm quit returns to PAUSED; confirming transitions to GAME_OVER.
	_send_key(game, KEY_C)
	t.assert_eq(game.state, MainGame.GameState.CONFIRM_QUIT, "C from PAUSED enters CONFIRM_QUIT")
	_send_key(game, KEY_SPACE)
	t.assert_eq(game.state, MainGame.GameState.PAUSED, "Non-quit key restores previous state")

	_send_key(game, KEY_C)
	_send_key(game, KEY_C)
	t.assert_eq(game.state, MainGame.GameState.GAME_OVER, "C -> C enters GAME_OVER")
	t.assert_true(game.game_over_text.contains("ENGAGEMENT ABORTED"), "Aborted engagement summary must be populated")

	game.queue_free()
	await t.process_frame
