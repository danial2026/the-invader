class_name DifficultySettings
extends Resource

@export var difficulty_id: String = "standard"
@export var display_name: String = "Standard"
@export var description: String = "Balanced tactical combat with readable telegraphs and gradual escalation."

@export_group("Player & Weapons")
@export var player_move_speed: float = 4.8
@export var primary_beam_speed: float = 13.5
@export var primary_cooldown_ticks: int = 8
@export var secondary_beam_speed: float = 18.0
@export var secondary_cooldown_ticks: int = 22
@export var starting_shields: int = 3
@export var shield_invuln_ticks: int = 32
@export var cannon_hitbox_forgiveness: float = 2.0
@export var shield_regen_on_phase: int = 0

@export_group("Enemy Movement & Evasion")
@export var enemy_speed_scale: float = 0.62
@export var enemy_evasion_lookahead_scale: float = 0.55
@export var enemy_evasion_cooldown_ticks: int = 26
@export var enemy_evasion_step_scale: float = 0.72
@export var enemy_min_beam_age_ticks: int = 4

@export_group("Enemy Attacks & Telegraphs")
@export var enemy_fire_rate_scale: float = 0.42
@export var enemy_bomb_speed: float = 5.6
@export var enemy_bolt_speed: float = 7.0
@export var enemy_telegraph_ticks: int = 18
@export var max_simultaneous_enemy_projectiles: int = 5
@export var global_fire_cooldown_ticks: int = 20

@export_group("Wave & Pacing")
@export var opening_active_count: int = 3
@export var mid_wave_count: int = 2
@export var opening_fire_multiplier: float = 0.55
@export var mid_fire_multiplier: float = 0.90
@export var late_fire_multiplier: float = 1.15
@export var late_bonus_projectile_cap: int = 1


static func load_preset(id: String) -> DifficultySettings:
	var norm := id.strip_edges().to_lower()
	if norm not in ["relaxed", "standard", "intense"]:
		norm = "standard"
	var res_path := "res://resources/game_settings/difficulty_%s.tres" % norm
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as DifficultySettings
		if loaded != null:
			return loaded
	return create_builtin(norm)


static func create_builtin(id: String) -> DifficultySettings:
	var d := DifficultySettings.new()
	match id:
		"relaxed":
			d.difficulty_id = "relaxed"
			d.display_name = "Relaxed"
			d.description = "Forgiving pace, longer telegraphs, lower projectile density, and 4 shield layers."
			d.player_move_speed = 5.0
			d.primary_beam_speed = 14.0
			d.primary_cooldown_ticks = 7
			d.secondary_beam_speed = 18.5
			d.secondary_cooldown_ticks = 20
			d.starting_shields = 3
			d.shield_invuln_ticks = 42
			d.cannon_hitbox_forgiveness = 2.5
			d.shield_regen_on_phase = 1
			d.enemy_speed_scale = 0.48
			d.enemy_evasion_lookahead_scale = 0.42
			d.enemy_evasion_cooldown_ticks = 42
			d.enemy_evasion_step_scale = 0.55
			d.enemy_min_beam_age_ticks = 5
			d.enemy_fire_rate_scale = 0.32
			d.enemy_bomb_speed = 4.4
			d.enemy_bolt_speed = 5.6
			d.enemy_telegraph_ticks = 24
			d.max_simultaneous_enemy_projectiles = 3
			d.global_fire_cooldown_ticks = 30
			d.opening_active_count = 2
			d.mid_wave_count = 3
			d.opening_fire_multiplier = 0.50
			d.mid_fire_multiplier = 0.85
			d.late_fire_multiplier = 1.05
			d.late_bonus_projectile_cap = 1
		"intense":
			d.difficulty_id = "intense"
			d.display_name = "Intense"
			d.description = "High-pressure combat with agile evasions, faster volleys, and tight counterplay."
			d.player_move_speed = 5.2
			d.primary_beam_speed = 13.5
			d.primary_cooldown_ticks = 8
			d.secondary_beam_speed = 18.0
			d.secondary_cooldown_ticks = 22
			d.starting_shields = 3
			d.shield_invuln_ticks = 20
			d.cannon_hitbox_forgiveness = 1.0
			d.shield_regen_on_phase = 0
			d.enemy_speed_scale = 0.88
			d.enemy_evasion_lookahead_scale = 0.72
			d.enemy_evasion_cooldown_ticks = 15
			d.enemy_evasion_step_scale = 0.90
			d.enemy_min_beam_age_ticks = 3
			d.enemy_fire_rate_scale = 0.84
			d.enemy_bomb_speed = 7.6
			d.enemy_bolt_speed = 9.2
			d.enemy_telegraph_ticks = 11
			d.max_simultaneous_enemy_projectiles = 8
			d.global_fire_cooldown_ticks = 9
			d.opening_active_count = 4
			d.mid_wave_count = 2
			d.opening_fire_multiplier = 0.88
			d.mid_fire_multiplier = 1.05
			d.late_fire_multiplier = 1.25
			d.late_bonus_projectile_cap = 2
		_:
			d.difficulty_id = "standard"
			d.display_name = "Standard"
			d.description = "Default tactical challenge with clear attack telegraphs and steady escalation."
	return d
