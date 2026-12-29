# Gameplay Baseline Report (Pre-Rebalance)

## 1. Repository & Build State
- **Branch**: `main`
- **Commit SHA**: `a78b4a8d493b45127702c1aa17837fec8a8d7484`
- **Working Tree**: Clean at baseline inspection
- **Engine**: Godot `4.7.2.stable.official.ed1daf0bf`
- **Existing Test Suite (`./scripts/test_godot.sh`)**: All 4 suites passed (`1797 assertions`) before any modifications.
- **Baseline Screenshots Captured**:
  - `docs/qa/screenshots/baseline/start.png`
  - `docs/qa/screenshots/baseline/gameplay.png`
  - `docs/qa/screenshots/baseline/gameover.png`

---

## 2. Initial Gameplay & Balance Parameters

| Parameter | Source | Baseline Value |
|-----------|--------|----------------|
| Physics tick rate | `godot/project.godot` | `60 Hz` |
| Viewport / Arena | `game_config.gd` | `1100×600` (`600` playfield / `500` HUD) |
| Player movement speed | `main.gd` (`_physics_process`) | `6.0 px/tick` (`360 px/s`) |
| Primary laser (`Q`) | `main.gd`, `game_config.gd` | `vy = -15.0 px/tick` (`900 px/s`), cooldown `6` ticks (`0.10s`), max `6`, cost `1` ammo |
| Secondary bolt (`E`) | `main.gd`, `game_config.gd` | `vy = -21.0 px/tick` (`1260 px/s`), cooldown `18` ticks (`0.30s`), max `3`, cost `2` ammo, pierce `1` |
| Player shields | `player_cannon.gd` | `3` layers, `shield_cooldown = 10` ticks (`0.167s`), hitbox `.grow(2.0)` |
| Enemy spawn | `main.gd` (`start_battle`) | All `selected_count` (`7` default) spawned simultaneously at `t = 0s` |
| Enemy bomb speed | `game_config.gd` / `main.gd` | Normal: `10.0 px/tick` (`600 px/s`); Sniper/Hunter bolt: `13.0 px/tick` (`780 px/s`, `vx = ±1..2`) |
| Enemy attack telegraph | `main.gd` / `enemy_ship.gd` | `0` ticks (instant fire with no visual wind-up) |
| Global volley cap | `main.gd` | None (all active enemies fire independently every frame) |
| Enemy profiles (`speed` / `shoot_rate` / `threat_radius` / `lookahead`) | `enemy_ai.gd` | Aggressive (`5`, `0.03`, `6`, `14`), Defensive (`2`, `0.011`, `26`, `32`), Chaotic (`4`, `0.02`, `14`, `20`), Hunter (`4`, `0.02`, `12`, `22`), Stalker (`1`, `0.02`, `10`, `18`), Berserker (`6`, `0.038`, `5`, `12`), Sniper (`2`, `0.012`, `18`, `28`) |
| Enemy evasion cooldown | `enemy_ai.gd` | `0` ticks (evaluates and sidesteps every 60Hz tick) |

---

## 3. Baseline Playtest Metrics (`seed=1001`, `enemy_count=7`)

Executed using the separate non-omniscient delayed-reaction playtester (`godot/playtest/playtest_driver.gd`) driving the unmodified `Main.tscn` via Godot `Input` actions:

| Playstyle | Sessions | Wins | Losses | Win Rate | Avg Duration | Avg 1st Damage | Avg Death | Avg Eliminated | Avg Damage | Avg Shield Hits | Hit Rate | Avg Frame Cost |
|-----------|----------|------|--------|----------|--------------|----------------|-----------|----------------|------------|-----------------|----------|----------------|
| **Beginner** (`300ms` lag) | 5 | 0 | 5 | **0.0%** | `6.70s` | `2.63s` | `6.70s` | `0.80 / 7` | `4.00` | `3.00` | `1.7% (4/234)` | `3181.3 µs` |
| **Standard** (`183ms` lag) | 10 | 0 | 10 | **0.0%** | `7.31s` | `2.80s` | `7.31s` | `1.10 / 7` | `4.00` | `3.00` | `2.4% (11/454)` | `3182.9 µs` |
| **Expert** (`83ms` lag) | 5 | 0 | 5 | **0.0%** | `11.08s` | `3.83s` | `11.08s` | `1.20 / 7` | `4.00` | `3.00` | `2.2% (6/275)` | `3537.3 µs` |

---

## 4. Primary Baseline Diagnosis

1. **Zero win rate across all skill levels (0 / 20 wins)**: Even an Expert playtester died in `11.08s` on average (`6.22s–18.53s`) eliminating only `1.20 / 7` aliens.
2. **Instantaneous enemy projectile omniscience (`~2%` player hit rate)**: At 60Hz with `0` evasion cooldown and up to `32` frames (`480px`) lookahead, enemies react within 1 frame (`16.7ms`) to beams fired from the bottom of the screen and dodge sideways continuously before projectiles arrive.
3. **Unavoidable opening projectile saturation & speed**: All 7 enemies spawn active at `t = 0s`, firing an unthrottled combined ~8–12 projectiles/sec at `600–780 px/s` with zero attack telegraph and `0.167s` shield i-frames.
4. **60Hz UI allocation spike (`~3.2–3.5 ms/frame` headless)**: `BattleHUD._rebuild_cards()` frees and recreates ~56 UI nodes every single physics frame.
