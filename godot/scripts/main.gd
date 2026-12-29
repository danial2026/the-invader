class_name MainGame
extends Node2D

enum GameState {
	MENU,
	SELECT_COUNT,
	LOADING,
	PLAYING,
	PAUSED,
	CONFIRM_QUIT,
	GAME_OVER,
}

enum GameMode {
	SINGLE_PLAYER,
	AI_BATTLE,
}

enum BattlePhase {
	OPENING,
	MIDDLE,
	LATE,
}

const CANNON_SCENE := preload("res://scenes/PlayerCannon.tscn")
const ENEMY_SCENE := preload("res://scenes/EnemyShip.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")
const SETTINGS_PATH := "user://settings.cfg"

var state: int = GameState.MENU
var mode: int = GameMode.SINGLE_PLAYER
var phase: int = BattlePhase.OPENING
var pre_confirm_state: int = GameState.PLAYING

var difficulty_id: String = "standard"
var difficulty: DifficultySettings

var sprite_sheet: Texture2D
var bg_texture: Texture2D

var all_alien_data: Array[Dictionary] = []
var selected_count: int = 7
var active_bios: Array[Dictionary] = []

var cannon: PlayerCannon
var aliens: Array[EnemyShip] = []
var alien_ai: Array[EnemyAI] = []
var beams: Array[Projectile] = []
var bombs: Array[Projectile] = []
var effects: Array[ExplosionFx] = []

var auto_pilot: AutoPilot = AutoPilot.new()
var stats: SessionStats = SessionStats.new()

var score: int = 0
var loop_tick: int = 0
var phase_ticks: int = 0
var global_fire_cooldown: int = 0
var outcome: int = SessionStats.Outcome.NONE
var game_over_text: String = ""

var info_cycles: Array[int] = []
var story_indices: Array[int] = []
var story_timers: Array[int] = []
var story_alphas: Array[float] = []
var story_states: Array[int] = []
var ui_page: int = 0

var _loading_step: int = 0
var _loading_timer: float = 0.0
var _loading_done: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _capture_dir: String = ""
var _capture_quit: bool = false
var _capture_stage: int = 0
var _capture_ticks: int = 0

var _bg_rect: TextureRect
var _start_screen: StartScreen
var _selection_screen: SelectionScreen
var _loading_screen: LoadingScreen
var _arena: Node2D
var _playfield: Node2D
var _hud: BattleHUD


func _ready() -> void:
	_rng.randomize()
	_load_saved_difficulty()
	_parse_cli_args()
	difficulty = DifficultySettings.load_preset(difficulty_id)

	sprite_sheet = GameConfig.load_sprite_sheet()
	bg_texture = GameConfig.load_matrix_background()

	var bio_res := BioLoader.load_bios()
	all_alien_data = bio_res["data"]
	selected_count = mini(7, all_alien_data.size())

	_setup_scene_nodes()
	_enter_menu()


func _load_saved_difficulty() -> void:
	if DisplayServer.get_name() == "headless":
		difficulty_id = "standard"
		return
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved := str(cfg.get_value("gameplay", "difficulty", "standard")).to_lower()
		if saved in ["relaxed", "standard", "intense"]:
			difficulty_id = saved


func _save_difficulty() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value("gameplay", "difficulty", difficulty_id)
	cfg.save(SETTINGS_PATH)


func set_difficulty_by_name(name_str: String, save_pref: bool = false) -> void:
	var norm := name_str.strip_edges().to_lower()
	if norm not in ["relaxed", "standard", "intense"]:
		norm = "standard"
	difficulty_id = norm
	difficulty = DifficultySettings.load_preset(difficulty_id)
	if save_pref:
		_save_difficulty()

	if cannon != null:
		cannon.apply_difficulty(difficulty, false)
	for ai_ctrl in alien_ai:
		if ai_ctrl != null:
			ai_ctrl.apply_difficulty(difficulty)
	if _start_screen != null:
		_start_screen.set_difficulty(difficulty)
	if _selection_screen != null:
		_selection_screen.set_setup_info(difficulty.display_name, mode == GameMode.AI_BATTLE)
	if state in [GameState.PLAYING, GameState.PAUSED]:
		_refresh_hud()


func get_difficulty_name() -> String:
	return difficulty_id


func _cycle_difficulty(save_pref: bool = true) -> void:
	match difficulty_id:
		"relaxed":
			set_difficulty_by_name("standard", save_pref)
		"standard":
			set_difficulty_by_name("intense", save_pref)
		_:
			set_difficulty_by_name("relaxed", save_pref)


func _parse_cli_args() -> void:
	var uargs := OS.get_cmdline_user_args()
	var i := 0
	while i < uargs.size():
		var arg := uargs[i]
		if arg == "--ai":
			mode = GameMode.AI_BATTLE
		elif arg == "--difficulty" and i + 1 < uargs.size():
			difficulty_id = uargs[i + 1].to_lower()
			i += 1
		elif arg == "--capture-quit":
			_capture_quit = true
		elif arg == "--capture-dir" and i + 1 < uargs.size():
			_capture_dir = uargs[i + 1]
			i += 1
		i += 1


func _setup_scene_nodes() -> void:
	_bg_rect = get_node_or_null("MatrixBackground")
	if _bg_rect == null:
		_bg_rect = TextureRect.new()
		_bg_rect.name = "MatrixBackground"
		add_child(_bg_rect)
	_bg_rect.texture = bg_texture
	_bg_rect.position = Vector2.ZERO
	_bg_rect.size = Vector2(GameConfig.WINDOW_WIDTH, GameConfig.WINDOW_HEIGHT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

	_start_screen = get_node_or_null("StartScreen")
	_selection_screen = get_node_or_null("SelectionScreen")
	_loading_screen = get_node_or_null("LoadingScreen")
	_arena = get_node_or_null("BattleArena")
	if _arena != null:
		_playfield = _arena.get_node_or_null("Playfield")
		_hud = _arena.get_node_or_null("BattleHUD")

	if _playfield == null and _arena != null:
		_playfield = Node2D.new()
		_playfield.name = "Playfield"
		_arena.add_child(_playfield)
	if _hud == null and _arena != null:
		_hud = BattleHUD.new()
		_hud.name = "BattleHUD"
		_arena.add_child(_hud)


func _enter_menu() -> void:
	state = GameState.MENU
	_update_screen_visibility()
	if _start_screen != null:
		_start_screen.set_ai_mode(mode == GameMode.AI_BATTLE)
		_start_screen.set_difficulty(difficulty)


func _enter_selection() -> void:
	state = GameState.SELECT_COUNT
	if selected_count < 1 or selected_count > all_alien_data.size():
		selected_count = mini(3, maxi(1, all_alien_data.size()))
	_update_screen_visibility()
	if _selection_screen != null:
		_selection_screen.set_count(selected_count, maxi(1, all_alien_data.size()))
		_selection_screen.set_setup_info(difficulty.display_name, mode == GameMode.AI_BATTLE)


func _enter_loading() -> void:
	state = GameState.LOADING
	_loading_step = 0
	_loading_timer = 0.0
	_loading_done = false
	_update_screen_visibility()
	if _loading_screen != null:
		_loading_screen.set_progress(0, false)


func start_battle(count: int, seed_val: int = 0) -> void:
	if difficulty == null:
		difficulty = DifficultySettings.load_preset(difficulty_id)
	selected_count = clampi(count, 1, maxi(1, all_alien_data.size()))
	if seed_val != 0:
		_rng.seed = seed_val

	# Immediately remove all previous session nodes so no stale entities linger in the frame.
	for child in _playfield.get_children():
		_playfield.remove_child(child)
		child.queue_free()
	aliens.clear()
	alien_ai.clear()
	beams.clear()
	bombs.clear()
	effects.clear()
	auto_pilot.reset()

	score = 0
	loop_tick = 0
	phase = BattlePhase.OPENING
	phase_ticks = 0
	global_fire_cooldown = difficulty.global_fire_cooldown_ticks
	ui_page = 0
	outcome = SessionStats.Outcome.NONE
	game_over_text = ""
	stats.reset()
	stats.shields_remaining = difficulty.starting_shields

	cannon = CANNON_SCENE.instantiate() as PlayerCannon
	_playfield.add_child(cannon)
	var cannon_x := float(GameConfig.GAME_WIDTH) * 0.5 - GameConfig.CANNON_SPRITE.size.x * 0.5
	var cannon_y := float(GameConfig.WINDOW_HEIGHT - 50)
	cannon.setup(Vector2(cannon_x, cannon_y), sprite_sheet)
	cannon.apply_difficulty(difficulty, true)

	var perm: Array[int] = []
	for idx in all_alien_data.size():
		perm.append(int(idx))
	for i in range(perm.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := perm[i]
		perm[i] = perm[j]
		perm[j] = tmp

	active_bios.clear()
	info_cycles.clear()
	story_indices.clear()
	story_timers.clear()
	story_alphas.clear()
	story_states.clear()

	var cols := GameConfig.ALIENS_PER_ROW
	var gap := 54
	var grid_width := mini(selected_count, cols) * gap
	var start_x := maxi(30, (GameConfig.GAME_WIDTH - grid_width) / 2)

	var open_cap := selected_count if selected_count <= 3 else mini(selected_count, maxi(1, difficulty.opening_active_count))
	var mid_cap := mini(selected_count, open_cap + maxi(1, difficulty.mid_wave_count))

	for i in selected_count:
		var bio: Dictionary = all_alien_data[perm[i]]
		active_bios.append(bio)
		info_cycles.append(0)
		story_indices.append(0)
		story_timers.append((i * 120) % 900)
		story_alphas.append(1.0)
		story_states.append(0)

		var col := i % cols
		var row := i / cols
		var x := float(start_x + col * gap)
		var target_y := float(36 + row * 42)

		var ship := ENEMY_SCENE.instantiate() as EnemyShip
		_playfield.add_child(ship)
		ship.setup(Vector2(x, target_y), i % 3, bio, i, sprite_sheet)

		var w_idx := 0
		if i >= mid_cap:
			w_idx = 2
		elif i >= open_cap:
			w_idx = 1
		ship.wave_index = w_idx
		if w_idx > 0:
			ship.set_reserved(true, target_y)
		aliens.append(ship)

		var ai_seed := (seed_val + (i + 1) * 7919) if seed_val != 0 else 0
		var ctrl := EnemyAI.new(ship.alien_name, ship.personality, ai_seed)
		ctrl.apply_difficulty(difficulty)
		ctrl.phase_fire_mult = difficulty.opening_fire_multiplier
		alien_ai.append(ctrl)

	state = GameState.PLAYING
	_update_screen_visibility()
	_refresh_hud()


func _update_screen_visibility() -> void:
	if _start_screen != null:
		_start_screen.visible = state == GameState.MENU
	if _selection_screen != null:
		_selection_screen.visible = state == GameState.SELECT_COUNT
	if _loading_screen != null:
		_loading_screen.visible = state == GameState.LOADING
	if _arena != null:
		_arena.visible = state in [
			GameState.PLAYING,
			GameState.PAUSED,
			GameState.CONFIRM_QUIT,
			GameState.GAME_OVER,
		]
	if _hud != null:
		_hud.set_overlay_state(
			state == GameState.PAUSED,
			state == GameState.CONFIRM_QUIT,
			state == GameState.GAME_OVER,
			game_over_text
		)


func _unhandled_input(event: InputEvent) -> void:
	var key_ev := event as InputEventKey
	if key_ev == null or not key_ev.pressed or key_ev.echo:
		return

	var code := key_ev.keycode
	var is_confirm := code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	var is_quit := code in [KEY_C, KEY_ESCAPE]
	var is_toggle_ai := code in [KEY_M, KEY_TAB]

	if _handle_difficulty_key(code):
		return

	match state:
		GameState.MENU:
			if is_confirm:
				_enter_selection()
			elif is_quit:
				get_tree().quit()
			elif is_toggle_ai:
				_toggle_mode()
				_start_screen.set_ai_mode(mode == GameMode.AI_BATTLE)

		GameState.SELECT_COUNT:
			var max_c := maxi(1, all_alien_data.size())
			if is_confirm:
				_enter_loading()
			elif is_quit:
				get_tree().quit()
			elif code in [KEY_LEFT, KEY_A, KEY_DOWN, KEY_S]:
				selected_count = max_c if selected_count <= 1 else selected_count - 1
				_selection_screen.set_count(selected_count, max_c)
			elif code in [KEY_RIGHT, KEY_D, KEY_UP, KEY_W]:
				selected_count = 1 if selected_count >= max_c else selected_count + 1
				_selection_screen.set_count(selected_count, max_c)
			elif is_toggle_ai:
				_toggle_mode()
				_selection_screen.set_setup_info(difficulty.display_name, mode == GameMode.AI_BATTLE)

		GameState.LOADING:
			if is_quit:
				get_tree().quit()

		GameState.CONFIRM_QUIT:
			if is_quit:
				_finish_game(SessionStats.Outcome.ABORTED)
			else:
				state = pre_confirm_state
				_update_screen_visibility()

		GameState.GAME_OVER:
			if is_quit or is_confirm:
				get_tree().quit()
			elif code == KEY_R:
				_enter_selection()

		GameState.PLAYING, GameState.PAUSED:
			if is_quit:
				pre_confirm_state = state
				state = GameState.CONFIRM_QUIT
				_update_screen_visibility()
			elif code == KEY_P:
				state = GameState.PAUSED if state == GameState.PLAYING else GameState.PLAYING
				_update_screen_visibility()
			elif is_toggle_ai:
				_toggle_mode()
				_refresh_hud()


func _handle_difficulty_key(code: int) -> bool:
	if state in [GameState.LOADING, GameState.CONFIRM_QUIT, GameState.GAME_OVER]:
		return false
	match code:
		KEY_1:
			set_difficulty_by_name("relaxed", true)
			return true
		KEY_2:
			set_difficulty_by_name("standard", true)
			return true
		KEY_3:
			set_difficulty_by_name("intense", true)
			return true
		KEY_V:
			_cycle_difficulty(true)
			return true
	return false


func _toggle_mode() -> void:
	mode = GameMode.SINGLE_PLAYER if mode == GameMode.AI_BATTLE else GameMode.AI_BATTLE


func _physics_process(delta: float) -> void:
	if not _capture_dir.is_empty():
		_step_capture_sequence()

	if state == GameState.LOADING:
		_loading_timer += delta
		if not _loading_done and _loading_timer >= 0.16:
			_loading_timer = 0.0
			_loading_step += 1
			if _loading_step >= LoadingScreen.STEPS.size():
				_loading_done = true
				_loading_screen.set_progress(0, true)
			else:
				_loading_screen.set_progress(_loading_step, false)
		elif _loading_done and _loading_timer >= 0.25:
			start_battle(selected_count)
		return

	if state != GameState.PLAYING:
		return

	var spd := difficulty.player_move_speed if difficulty != null else 4.8
	var input_cmd := {
		"dx": 0.0,
		"dy": 0.0,
		"fire_primary": Input.is_action_pressed("fire_primary"),
		"fire_secondary": Input.is_action_pressed("fire_secondary"),
	}
	if Input.is_action_pressed("move_left"):
		input_cmd["dx"] -= spd
	if Input.is_action_pressed("move_right"):
		input_cmd["dx"] += spd
	if Input.is_action_pressed("move_up"):
		input_cmd["dy"] -= spd
	if Input.is_action_pressed("move_down"):
		input_cmd["dy"] += spd

	step_simulation(input_cmd)


func step_simulation(manual_input: Dictionary = {}) -> void:
	if state != GameState.PLAYING:
		return

	stats.active_frames += 1
	phase_ticks += 1
	if global_fire_cooldown > 0:
		global_fire_cooldown -= 1

	if cannon != null:
		cannon.step_tick(loop_tick)

	_update_phase_progression()

	if mode == GameMode.AI_BATTLE:
		_apply_autopilot()
	else:
		_apply_manual_input(manual_input)

	_update_aliens()
	_update_bombs()
	_update_beams()
	_update_effects()
	_update_stories()
	_check_end_conditions()

	loop_tick += 1
	_refresh_hud()


func _update_phase_progression() -> void:
	var active_alive := 0
	var has_wave1 := false
	var has_wave2 := false

	for a in aliens:
		if a == null or not a.alive:
			continue
		if a.active_in_arena:
			active_alive += 1
		elif a.wave_index == 1:
			has_wave1 = true
		elif a.wave_index == 2:
			has_wave2 = true

	if phase == BattlePhase.OPENING and has_wave1 and (active_alive <= 1 or phase_ticks >= 900):
		_advance_phase(BattlePhase.MIDDLE, 1, difficulty.mid_fire_multiplier)
	elif phase == BattlePhase.MIDDLE and has_wave2 and (active_alive <= 1 or phase_ticks >= 900):
		_advance_phase(BattlePhase.LATE, 2, difficulty.late_fire_multiplier)


func _advance_phase(next_phase: int, wave_to_spawn: int, fire_mult: float) -> void:
	phase = next_phase
	phase_ticks = 0
	for i in aliens.size():
		var a := aliens[i]
		if a != null and a.alive and not a.active_in_arena and a.wave_index == wave_to_spawn:
			a.begin_wave_entry()
		if i < alien_ai.size() and alien_ai[i] != null:
			alien_ai[i].phase_fire_mult = fire_mult

	if difficulty.shield_regen_on_phase > 0 and cannon != null and cannon.alive:
		cannon.shields = mini(cannon.max_shields, cannon.shields + difficulty.shield_regen_on_phase)


func _apply_manual_input(cmd: Dictionary) -> void:
	if cannon == null or not cannon.alive:
		return
	var dx := float(cmd.get("dx", 0.0))
	var dy := float(cmd.get("dy", 0.0))
	if not is_zero_approx(dx) or not is_zero_approx(dy):
		cannon.move_by(dx, dy, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
	if bool(cmd.get("fire_primary", false)):
		fire_primary()
	if bool(cmd.get("fire_secondary", false)):
		fire_secondary()


func _apply_autopilot() -> void:
	if cannon == null or not cannon.alive:
		return
	var bounds := Rect2(0, 0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT - 40)
	var active_aliens: Array[EnemyShip] = []
	for a in aliens:
		if a != null and a.alive and a.active_in_arena:
			active_aliens.append(a)
	var act := auto_pilot.decide(
		cannon.pos,
		cannon.size,
		cannon.ammo,
		cannon.alive,
		_build_sprite_views(active_aliens),
		_build_sprite_views(bombs),
		_build_sprite_views(beams),
		bounds
	)
	var spd := difficulty.player_move_speed if difficulty != null else 4.8
	match act:
		AutoPilot.Action.MOVE_LEFT:
			cannon.move_by(-spd, 0.0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
		AutoPilot.Action.MOVE_RIGHT:
			cannon.move_by(spd, 0.0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
		AutoPilot.Action.MOVE_UP:
			cannon.move_by(0.0, -spd, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
		AutoPilot.Action.MOVE_DOWN:
			cannon.move_by(0.0, spd, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
		AutoPilot.Action.SHOOT:
			fire_primary()
		AutoPilot.Action.SHOOT_SECONDARY:
			fire_secondary()


func fire_primary() -> bool:
	if cannon == null or not cannon.alive or cannon.primary_cooldown > 0 or cannon.ammo < 1:
		return false
	if _count_beams(Projectile.Kind.PRIMARY) >= GameConfig.MAX_PRIMARY_BEAMS:
		return false

	var p := PROJECTILE_SCENE.instantiate() as Projectile
	_playfield.add_child(p)
	var bspeed := difficulty.primary_beam_speed if difficulty != null else 13.5
	var p_cd := difficulty.primary_cooldown_ticks if difficulty != null else 8
	p.setup(
		Vector2(cannon.pos.x + 2.0, cannon.pos.y - 6.0),
		Vector2(0.0, -bspeed),
		Vector2(3.0, 10.0),
		Projectile.Kind.PRIMARY,
		1,
		70,
		0
	)
	beams.append(p)
	cannon.ammo -= 1
	cannon.primary_cooldown = p_cd
	stats.shots_fired += 1
	stats.primary_shots += 1
	return true


func fire_secondary() -> bool:
	if cannon == null or not cannon.alive or cannon.secondary_cooldown > 0 or cannon.ammo < 2:
		return false
	if _count_beams(Projectile.Kind.SECONDARY) >= GameConfig.MAX_SECONDARY_BEAMS:
		return false

	var p := PROJECTILE_SCENE.instantiate() as Projectile
	_playfield.add_child(p)
	var bspeed := difficulty.secondary_beam_speed if difficulty != null else 18.0
	var s_cd := difficulty.secondary_cooldown_ticks if difficulty != null else 22
	p.setup(
		Vector2(cannon.pos.x + cannon.size.x - 5.0, cannon.pos.y - 8.0),
		Vector2(0.0, -bspeed),
		Vector2(5.0, 12.0),
		Projectile.Kind.SECONDARY,
		2,
		55,
		1
	)
	beams.append(p)
	cannon.ammo -= 2
	cannon.secondary_cooldown = s_cd
	stats.shots_fired += 1
	stats.secondary_shots += 1
	return true


func _count_beams(kind: int) -> int:
	var n := 0
	for b in beams:
		if b != null and b.alive and b.kind == kind:
			n += 1
	return n


func _active_enemy_projectile_cap() -> int:
	var cap := difficulty.max_simultaneous_enemy_projectiles if difficulty != null else 5
	if phase == BattlePhase.LATE and difficulty != null:
		cap += difficulty.late_bonus_projectile_cap
	return cap


func _update_aliens() -> void:
	var bounds := Rect2(0, 0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT - 80)
	var beam_views := _build_sprite_views(beams)
	var proj_cap := _active_enemy_projectile_cap()

	for i in aliens.size():
		var alien := aliens[i]
		if alien == null or not alien.alive or not alien.active_in_arena:
			continue

		if alien.entering:
			alien.step_wave_entry()
			alien.refresh_visuals(loop_tick)
			continue

		if alien.is_telegraphing:
			if alien.step_telegraph():
				_fire_enemy_bomb(alien)
		else:
			var enemy_state := {"pos": alien.pos, "size": alien.size, "alive": alien.alive}
			var wants_shoot := alien_ai[i].update_enemy(
				enemy_state,
				cannon.pos if cannon != null else Vector2.ZERO,
				cannon.size if cannon != null else Vector2.ZERO,
				cannon != null and cannon.alive,
				beam_views,
				bounds
			)
			alien.pos = enemy_state["pos"]
			if wants_shoot and global_fire_cooldown <= 0 and bombs.size() < proj_cap:
				var tel := difficulty.enemy_telegraph_ticks if difficulty != null else 18
				alien.begin_telegraph(tel)
				global_fire_cooldown = difficulty.global_fire_cooldown_ticks if difficulty != null else 20

		for beam in beams:
			if beam != null and beam.alive and alien.bounds_rect().intersects(beam.bounds_rect()):
				alien.kill()
				_spawn_fx(alien.pos + alien.size * 0.5, Color(0.4, 1.0, 0.4, 1.0), 18.0, 16)
				score += alien.points + (25 if beam.kind == Projectile.Kind.SECONDARY else 0)
				if cannon != null and cannon.alive:
					cannon.ammo = mini(100, cannon.ammo + 8)
				stats.shots_hit += 1
				if beam.pierce > 0:
					beam.pierce -= 1
				else:
					beam.kill()
				break

		if alien.alive and cannon != null and cannon.alive and cannon.hitbox().intersects(alien.bounds_rect()):
			_apply_cannon_hit(1)
			if cannon.alive:
				alien.pos.y = maxf(bounds.position.y, alien.pos.y - 55.0)

	for i in aliens.size():
		var a1 := aliens[i]
		if a1 == null or not a1.alive or not a1.active_in_arena:
			continue
		for j in aliens.size():
			if i == j:
				continue
			var a2 := aliens[j]
			if a2 == null or not a2.alive or not a2.active_in_arena:
				continue
			var dx := a1.pos.x - a2.pos.x
			var dy := a1.pos.y - a2.pos.y
			if absf(dx) < 30.0 and absf(dy) < 30.0:
				a1.pos.x += 1.0 if dx >= 0.0 else -1.0
		a1.pos.x = clampf(a1.pos.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - a1.size.x))
		a1.refresh_visuals(loop_tick)


func _fire_enemy_bomb(alien: EnemyShip) -> void:
	if alien == null or not alien.alive or alien.ammo <= 0:
		return
	var bx := alien.pos.x + alien.size.x * 0.5 - GameConfig.BOMB_SPRITE.size.x * 0.5
	var by := alien.pos.y + alien.size.y
	var vx := 0.0
	var vy := difficulty.enemy_bomb_speed if difficulty != null else 5.6
	var kind := Projectile.Kind.ENEMY_BOMB

	if alien.personality in [BioLoader.Personality.SNIPER, BioLoader.Personality.HUNTER]:
		kind = Projectile.Kind.ENEMY_BOLT
		vy = difficulty.enemy_bolt_speed if difficulty != null else 7.0
		if cannon != null and cannon.alive:
			var dx := (cannon.pos.x + cannon.size.x * 0.5) - (alien.pos.x + alien.size.x * 0.5)
			if dx > 28.0:
				vx = 1.5
			elif dx < -28.0:
				vx = -1.5
			elif dx > 8.0:
				vx = 0.8
			elif dx < -8.0:
				vx = -0.8

	var p := PROJECTILE_SCENE.instantiate() as Projectile
	_playfield.add_child(p)
	p.setup(
		Vector2(bx, by),
		Vector2(vx, vy),
		GameConfig.BOMB_SPRITE.size,
		kind,
		1,
		220,
		0,
		sprite_sheet
	)
	bombs.append(p)
	alien.ammo -= 1


func _apply_cannon_hit(damage: int) -> void:
	if cannon == null or not cannon.alive or cannon.shield_cooldown > 0:
		return
	var dmg := maxi(1, damage)
	stats.damage_received += 1
	cannon.trigger_hit_flash()
	if cannon.shields > 0:
		cannon.shields = maxi(0, cannon.shields - dmg)
		cannon.shield_cooldown = difficulty.shield_invuln_ticks if difficulty != null else 32
		_spawn_fx(cannon.pos + cannon.size * 0.5, Color(0.0, 1.0, 1.0, 1.0), 20.0, 14)
		return
	_spawn_fx(cannon.pos + cannon.size * 0.5, Color(1.0, 0.35, 0.15, 1.0), 26.0, 20)
	cannon.kill()
	_finish_game(SessionStats.Outcome.DEFEAT)


func _update_bombs() -> void:
	var active: Array[Projectile] = []
	for bomb in bombs:
		if bomb == null or not bomb.alive:
			if bomb != null:
				bomb.queue_free()
			continue
		if not bomb.step_tick():
			bomb.queue_free()
			continue
		if cannon != null and cannon.alive and cannon.hitbox().intersects(bomb.bounds_rect()):
			bomb.kill()
			bomb.queue_free()
			_apply_cannon_hit(bomb.damage)
			continue
		if bomb.pos.y <= GameConfig.WINDOW_HEIGHT and bomb.pos.y + bomb.size.y >= 0.0 and bomb.pos.x + bomb.size.x >= 0.0 and bomb.pos.x <= GameConfig.GAME_WIDTH:
			active.append(bomb)
		else:
			bomb.kill()
			bomb.queue_free()
	bombs = active


func _update_beams() -> void:
	var active: Array[Projectile] = []
	for beam in beams:
		if beam == null or not beam.alive:
			if beam != null:
				beam.queue_free()
			continue
		if not beam.step_tick():
			beam.queue_free()
			continue

		if beam.kind == Projectile.Kind.SECONDARY:
			for bomb in bombs:
				if bomb != null and bomb.alive and beam.bounds_rect().intersects(bomb.bounds_rect()):
					bomb.kill()
					_spawn_fx(bomb.pos + bomb.size * 0.5, Color(0.1, 0.95, 1.0, 1.0), 12.0, 12)
					stats.bombs_intercepted += 1
					score += 15
					if beam.pierce > 0:
						beam.pierce -= 1
					else:
						beam.kill()
						break

		if beam.alive and beam.pos.y + beam.size.y > 0.0 and beam.pos.y < GameConfig.WINDOW_HEIGHT and beam.pos.x + beam.size.x >= 0.0 and beam.pos.x <= GameConfig.GAME_WIDTH:
			active.append(beam)
		else:
			beam.kill()
			beam.queue_free()
	beams = active


func _spawn_fx(center: Vector2, col: Color, radius: float, duration: int) -> void:
	if _playfield == null:
		return
	var fx := ExplosionFx.new()
	_playfield.add_child(fx)
	fx.setup(center, col, radius, duration)
	effects.append(fx)


func _update_effects() -> void:
	var active: Array[ExplosionFx] = []
	for fx in effects:
		if fx == null:
			continue
		if fx.step_tick():
			active.append(fx)
		else:
			fx.queue_free()
	effects = active


func _update_stories() -> void:
	const STORY_DURATION := 900
	for i in aliens.size():
		var data := active_bios[i]
		story_timers[i] += 1
		match story_states[i]:
			0:
				if story_timers[i] > STORY_DURATION:
					story_states[i] = 1
				story_alphas[i] = 1.0
			1:
				story_alphas[i] -= 0.05
				if story_alphas[i] <= 0.0:
					story_alphas[i] = 0.0
					story_states[i] = 2
					story_timers[i] = 0
					var total_options: int = data["stories"].size() + data["family"].size() + data["friends"].size()
					if total_options > 0:
						info_cycles[i] = _rng.randi_range(0, total_options - 1)
						story_indices[i] += 1
			2:
				story_alphas[i] += 0.05
				if story_alphas[i] >= 1.0:
					story_alphas[i] = 1.0
					story_states[i] = 0

	if aliens.size() > 7 and loop_tick > 0 and loop_tick % 300 == 0:
		var total_pages := (aliens.size() + 6) / 7
		if total_pages > 1:
			ui_page = (ui_page + 1) % total_pages


func _check_end_conditions() -> void:
	if state == GameState.GAME_OVER:
		return
	if not aliens.is_empty():
		var all_dead := true
		for a in aliens:
			if a != null and a.alive:
				all_dead = false
				break
		if all_dead:
			_finish_game(SessionStats.Outcome.VICTORY)
			return
	if cannon == null or not cannon.alive:
		_finish_game(SessionStats.Outcome.DEFEAT)


func _finish_game(out: int) -> void:
	if state == GameState.GAME_OVER:
		return
	outcome = out
	var eliminated: Array[Dictionary] = []
	var survivors: Array[Dictionary] = []
	for i in aliens.size():
		if aliens[i].alive:
			survivors.append(active_bios[i])
		else:
			eliminated.append(active_bios[i])

	stats.enemies_eliminated = eliminated.size()
	stats.enemies_surviving = survivors.size()
	stats.shields_remaining = cannon.shields if cannon != null else 0

	game_over_text = stats.generate_ending_text(outcome, eliminated, survivors, _rng)
	state = GameState.GAME_OVER
	_update_screen_visibility()


func _phase_label() -> String:
	match phase:
		BattlePhase.OPENING:
			return "PHASE: 1/3 OPENING"
		BattlePhase.MIDDLE:
			return "PHASE: 2/3 MIDDLE"
		_:
			return "PHASE: 3/3 LATE"


func _refresh_hud() -> void:
	if _hud == null:
		return
	var total_pages := maxi(1, (aliens.size() + 6) / 7)
	var page := ui_page % total_pages
	var start_idx := page * 7
	var end_idx := mini(aliens.size(), start_idx + 7)
	var cards: Array[Dictionary] = []

	for i in range(start_idx, end_idx):
		var alien := aliens[i]
		var bio := active_bios[i]
		var story_info := _resolve_story_entry(i, alien.alien_name, bio)
		cards.append({
			"name": alien.alien_name,
			"personality": bio["personality"],
			"bio": bio["bio"],
			"alive": alien.alive,
			"in_arena": alien.active_in_arena,
			"alpha": story_alphas[i],
			"story_title": story_info["title"],
			"story_person": story_info["person"],
			"story_text": story_info["text"],
			"title_color": story_info["color"],
		})

	var diff_label := difficulty.display_name if difficulty != null else difficulty_id
	_hud.update_hud(
		score,
		cannon.shields if cannon != null else 0,
		cannon.max_shields if cannon != null else GameConfig.MAX_SHIELDS,
		mode == GameMode.AI_BATTLE,
		diff_label,
		_phase_label(),
		page,
		total_pages,
		cards
	)


func _resolve_story_entry(idx: int, alien_name: String, data: Dictionary) -> Dictionary:
	var cycle := info_cycles[idx] if idx < info_cycles.size() else 0
	var seq := idx + (story_indices[idx] if idx < story_indices.size() else 0)
	var stories: Array = data.get("stories", [])
	var family: Array = data.get("family", [])
	var friends: Array = data.get("friends", [])

	if cycle < stories.size():
		return {
			"title": "PERSONAL MEMORY",
			"person": alien_name,
			"text": str(stories[cycle]),
			"color": Color(0.39, 1.0, 0.39, 1.0),
		}
	var rem := cycle - stories.size()
	if rem < family.size():
		var rel: Dictionary = family[rem]
		var r_stories: Array = rel.get("stories", [])
		var txt := str(r_stories[seq % r_stories.size()]) if not r_stories.is_empty() else ""
		return {
			"title": "FAMILY: " + str(rel.get("relation", "")),
			"person": str(rel.get("name", "")),
			"text": txt,
			"color": Color(1.0, 0.39, 1.0, 1.0),
		}
	rem -= family.size()
	if rem < friends.size():
		var fr: Dictionary = friends[rem]
		var f_stories: Array = fr.get("stories", [])
		var txt := str(f_stories[seq % f_stories.size()]) if not f_stories.is_empty() else ""
		return {
			"title": "FRIEND: " + str(fr.get("relation", "")),
			"person": str(fr.get("name", "")),
			"text": txt,
			"color": Color(0.39, 0.78, 1.0, 1.0),
		}
	return {"title": "", "person": "", "text": "", "color": Color.WHITE}


func _build_sprite_views(nodes: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node in nodes:
		if node == null:
			continue
		var vel_val := Vector2.ZERO
		var age_val := 0
		if node is Projectile:
			vel_val = node.vel
			age_val = node.age
		out.append({
			"alive": node.alive,
			"pos": node.pos,
			"size": node.size,
			"vel": vel_val,
			"age": age_val,
		})
	return out


func _step_capture_sequence() -> void:
	_capture_ticks += 1
	match _capture_stage:
		0:
			if _capture_ticks == 35:
				_save_viewport_png("start.png")
				mode = GameMode.AI_BATTLE
				start_battle(7, 42)
				_capture_stage = 1
				_capture_ticks = 0
		1:
			if _capture_ticks == 75:
				_save_viewport_png("gameplay.png")
				_finish_game(SessionStats.Outcome.ABORTED)
				_capture_stage = 2
				_capture_ticks = 0
		2:
			if _capture_ticks == 10:
				_save_viewport_png("gameover.png")
				_capture_dir = ""
				if _capture_quit:
					get_tree().quit(0)


func _save_viewport_png(filename: String) -> void:
	var tex := get_viewport().get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var out_path := _capture_dir.path_join(filename)
	img.save_png(out_path)
