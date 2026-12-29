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

const CANNON_SCENE := preload("res://scenes/PlayerCannon.tscn")
const ENEMY_SCENE := preload("res://scenes/EnemyShip.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")

var state: int = GameState.MENU
var mode: int = GameMode.SINGLE_PLAYER
var pre_confirm_state: int = GameState.PLAYING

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

var auto_pilot: AutoPilot = AutoPilot.new()
var stats: SessionStats = SessionStats.new()

var score: int = 0
var loop_tick: int = 0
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
	_parse_cli_args()

	sprite_sheet = GameConfig.load_sprite_sheet()
	bg_texture = GameConfig.load_matrix_background()

	var bio_res := BioLoader.load_bios()
	all_alien_data = bio_res["data"]
	selected_count = mini(7, all_alien_data.size())

	_setup_scene_nodes()
	_enter_menu()


func _parse_cli_args() -> void:
	var uargs := OS.get_cmdline_user_args()
	var i := 0
	while i < uargs.size():
		var arg := uargs[i]
		if arg == "--ai":
			mode = GameMode.AI_BATTLE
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


func _enter_selection() -> void:
	state = GameState.SELECT_COUNT
	if selected_count < 1 or selected_count > all_alien_data.size():
		selected_count = mini(3, maxi(1, all_alien_data.size()))
	_update_screen_visibility()
	if _selection_screen != null:
		_selection_screen.set_count(selected_count, maxi(1, all_alien_data.size()))


func _enter_loading() -> void:
	state = GameState.LOADING
	_loading_step = 0
	_loading_timer = 0.0
	_loading_done = false
	_update_screen_visibility()
	if _loading_screen != null:
		_loading_screen.set_progress(0, false)


func start_battle(count: int, seed_val: int = 0) -> void:
	selected_count = clampi(count, 1, maxi(1, all_alien_data.size()))
	if seed_val != 0:
		_rng.seed = seed_val

	# Clear existing arena entities.
	for child in _playfield.get_children():
		child.queue_free()
	aliens.clear()
	alien_ai.clear()
	beams.clear()
	bombs.clear()

	score = 0
	loop_tick = 0
	ui_page = 0
	outcome = SessionStats.Outcome.NONE
	game_over_text = ""
	stats.reset()

	# Spawn cannon.
	cannon = CANNON_SCENE.instantiate() as PlayerCannon
	_playfield.add_child(cannon)
	var cannon_x := float(GameConfig.GAME_WIDTH) * 0.5 - GameConfig.CANNON_SPRITE.size.x * 0.5
	var cannon_y := float(GameConfig.WINDOW_HEIGHT - 50)
	cannon.setup(Vector2(cannon_x, cannon_y), sprite_sheet)

	# Randomly permute biographies and assign entities + AI controllers.
	var indices := range(all_alien_data.size())
	var perm: Array[int] = []
	for idx in indices:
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
	var gap := 45
	var grid_width := mini(selected_count, cols) * gap
	var start_x := maxi(30, (GameConfig.GAME_WIDTH - grid_width) / 2)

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
		var y := float(30 + row * 40)

		var ship := ENEMY_SCENE.instantiate() as EnemyShip
		_playfield.add_child(ship)
		ship.setup(Vector2(x, y), i % 3, bio, i, sprite_sheet)
		aliens.append(ship)

		var ai_seed := (seed_val + (i + 1) * 7919) if seed_val != 0 else 0
		alien_ai.append(EnemyAI.new(ship.alien_name, ship.personality, ai_seed))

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

	var input_cmd := {
		"dx": 0.0,
		"dy": 0.0,
		"fire_primary": Input.is_action_pressed("fire_primary"),
		"fire_secondary": Input.is_action_pressed("fire_secondary"),
	}
	if Input.is_action_pressed("move_left"):
		input_cmd["dx"] -= 6.0
	if Input.is_action_pressed("move_right"):
		input_cmd["dx"] += 6.0
	if Input.is_action_pressed("move_up"):
		input_cmd["dy"] -= 6.0
	if Input.is_action_pressed("move_down"):
		input_cmd["dy"] += 6.0

	step_simulation(input_cmd)


## Executes one deterministic 60Hz combat simulation tick (also invoked directly by headless tests).
func step_simulation(manual_input: Dictionary = {}) -> void:
	if state != GameState.PLAYING:
		return

	stats.active_frames += 1
	if cannon != null:
		cannon.step_tick(loop_tick)

	if mode == GameMode.AI_BATTLE:
		_apply_autopilot()
	else:
		_apply_manual_input(manual_input)

	_update_aliens()
	_update_bombs()
	_update_beams()
	_update_stories()
	_check_end_conditions()

	loop_tick += 1
	_refresh_hud()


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
	var alien_views := _build_sprite_views(aliens)
	var bomb_views := _build_sprite_views(bombs)
	var beam_views := _build_sprite_views(beams)
	var act := auto_pilot.decide(
		cannon.pos,
		cannon.size,
		cannon.ammo,
		cannon.alive,
		alien_views,
		bomb_views,
		beam_views,
		bounds
	)
	match act:
		AutoPilot.Action.MOVE_LEFT:
			cannon.move_by(-10.0, 0.0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
		AutoPilot.Action.MOVE_RIGHT:
			cannon.move_by(10.0, 0.0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
		AutoPilot.Action.MOVE_UP:
			cannon.move_by(0.0, -10.0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
		AutoPilot.Action.MOVE_DOWN:
			cannon.move_by(0.0, 10.0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT)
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
	p.setup(
		Vector2(cannon.pos.x + 2.0, cannon.pos.y - 4.0),
		Vector2(0.0, -15.0),
		Vector2(2.0, 8.0),
		Projectile.Kind.PRIMARY,
		1,
		60,
		0
	)
	beams.append(p)
	cannon.ammo -= 1
	cannon.primary_cooldown = GameConfig.PRIMARY_COOLDOWN_TICKS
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
	p.setup(
		Vector2(cannon.pos.x + cannon.size.x - 4.0, cannon.pos.y - 6.0),
		Vector2(0.0, -21.0),
		Vector2(4.0, 10.0),
		Projectile.Kind.SECONDARY,
		2,
		45,
		1
	)
	beams.append(p)
	cannon.ammo -= 2
	cannon.secondary_cooldown = GameConfig.SECONDARY_COOLDOWN_TICKS
	stats.shots_fired += 1
	stats.secondary_shots += 1
	return true


func _count_beams(kind: int) -> int:
	var n := 0
	for b in beams:
		if b != null and b.alive and b.kind == kind:
			n += 1
	return n


func _update_aliens() -> void:
	var bounds := Rect2(0, 0, GameConfig.GAME_WIDTH, GameConfig.WINDOW_HEIGHT - 60)
	var beam_views := _build_sprite_views(beams)

	for i in aliens.size():
		var alien := aliens[i]
		if alien == null or not alien.alive:
			continue

		var enemy_state := {"pos": alien.pos, "size": alien.size, "alive": alien.alive}
		var should_shoot := alien_ai[i].update_enemy(
			enemy_state,
			cannon.pos if cannon != null else Vector2.ZERO,
			cannon.size if cannon != null else Vector2.ZERO,
			cannon != null and cannon.alive,
			beam_views,
			bounds
		)
		alien.pos = enemy_state["pos"]
		if should_shoot:
			_fire_enemy_bomb(alien)

		for beam in beams:
			if beam != null and beam.alive and alien.bounds_rect().intersects(beam.bounds_rect()):
				alien.kill()
				score += alien.points + (25 if beam.kind == Projectile.Kind.SECONDARY else 0)
				stats.shots_hit += 1
				if beam.pierce > 0:
					beam.pierce -= 1
				else:
					beam.kill()
				break

		if alien.alive and cannon != null and cannon.alive and cannon.hitbox().intersects(alien.bounds_rect()):
			_apply_cannon_hit(1)
			if cannon.alive:
				alien.pos.y = maxf(bounds.position.y, alien.pos.y - 35.0)

	# Proximity deconfliction between active aliens.
	for i in aliens.size():
		var a1 := aliens[i]
		if a1 == null or not a1.alive:
			continue
		for j in aliens.size():
			if i == j:
				continue
			var a2 := aliens[j]
			if a2 == null or not a2.alive:
				continue
			var dx := a1.pos.x - a2.pos.x
			var dy := a1.pos.y - a2.pos.y
			if absf(dx) < 30.0 and absf(dy) < 30.0:
				a1.pos.x += 1.0 if dx >= 0.0 else -1.0
		a1.pos.x = clampf(a1.pos.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - a1.size.x))
		a1.refresh_visuals(loop_tick)


func _fire_enemy_bomb(alien: EnemyShip) -> void:
	if alien == null or alien.ammo <= 0:
		return
	var bx := alien.pos.x + alien.size.x * 0.5 - GameConfig.BOMB_SPRITE.size.x * 0.5
	var by := alien.pos.y + alien.size.y
	var vx := 0.0
	var vy := GameConfig.BOMB_SPEED
	var kind := Projectile.Kind.ENEMY_BOMB

	if alien.personality in [BioLoader.Personality.SNIPER, BioLoader.Personality.HUNTER]:
		kind = Projectile.Kind.ENEMY_BOLT
		vy = GameConfig.BOMB_SPEED + 3.0
		if cannon != null and cannon.alive:
			var dx := (cannon.pos.x + cannon.size.x * 0.5) - (alien.pos.x + alien.size.x * 0.5)
			if dx > 24.0:
				vx = 2.0
			elif dx < -24.0:
				vx = -2.0
			elif dx > 6.0:
				vx = 1.0
			elif dx < -6.0:
				vx = -1.0

	var p := PROJECTILE_SCENE.instantiate() as Projectile
	_playfield.add_child(p)
	p.setup(
		Vector2(bx, by),
		Vector2(vx, vy),
		GameConfig.BOMB_SPRITE.size,
		kind,
		1,
		140,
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
	if cannon.shields > 0:
		cannon.shields = maxi(0, cannon.shields - dmg)
		cannon.shield_cooldown = 10
		return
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
			"alpha": story_alphas[i],
			"story_title": story_info["title"],
			"story_person": story_info["person"],
			"story_text": story_info["text"],
			"title_color": story_info["color"],
		})

	_hud.update_hud(
		score,
		cannon.shields if cannon != null else 0,
		mode == GameMode.AI_BATTLE,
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
		if node is Projectile:
			vel_val = node.vel
		out.append({
			"alive": node.alive,
			"pos": node.pos,
			"size": node.size,
			"vel": vel_val,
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
			if _capture_ticks == 45:
				_save_viewport_png("gameplay.png")
				_finish_game(SessionStats.Outcome.ABORTED)
				_capture_stage = 2
				_capture_ticks = 0
		2:
			if _capture_ticks == 8:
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

