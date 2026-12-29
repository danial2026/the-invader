# Gameplay Improvement Report

## 1. Initial Gameplay Problems
Empirical baseline testing on commit `a78b4a8` (`20` sessions across Beginner, Standard, and Expert playstyles) confirmed three structural problems:
1. **Unwinnable default pacing (`0/20` wins across all playstyles)**: Baseline physics ran at true 60Hz with Go-era per-tick rates (`BOMB_SPEED = 10 px/tick = 600 px/s`, `Sniper/Hunter` bolts at `780 px/s`), spawning all 7 enemies simultaneously at `t = 0s` with zero attack telegraph and unthrottled fire (`~8–12` enemy shots/sec). Average survival was `6.70s` (Beginner), `7.31s` (Standard), and `11.08s` (Expert).
2. **Instantaneous psychic enemy dodging (`1.7%–2.4%` player hit rate)**: Enemies evaluated beams from up to `480px` away on frame 0 (`age = 0`) with zero evasion cooldown, causing continuous `16.7ms` sidesteps before player projectiles could cross the screen.
3. **60Hz UI allocation bottleneck (`3.18–3.54 ms/frame` headless)**: Every tick destroyed and rebuilt ~56 Control/Label nodes in `BattleHUD`.

---

## 2. Observed Bugs, Root Causes, Fixes & Regression Tests

### Defect 1: Psychic Frame-0 Continuous Enemy Evasion
- **Reproduction**: Fire `Q` at a `Defensive` or `Sniper` enemy in baseline `start_battle(7, seed)`.
- **Expected**: Enemies react after the projectile travels a perceptible distance and commit to a brief dodge with a recovery cooldown.
- **Actual**: Enemies dodged on the very next 16ms tick (`age=0`) across `480px` every consecutive frame, lowering player accuracy to `1.7%–2.4%`.
- **Root Cause**: `EnemyAI._try_evade` had `0` evasion cooldown, `0` minimum projectile age check, and `28–32` frame (`~480px`) lookahead at 60Hz.
- **Fix**: Added `min_beam_age_ticks`, `evasion_lookahead_scale`, a 3-tick sidestep commit burst, and `evasion_cooldown_ticks` in [`enemy_ai.gd`](../../godot/scripts/ai/enemy_ai.gd) and [`threat_eval.gd`](../../godot/scripts/ai/threat_eval.gd).
- **Regression Test**: `_test_evasion_cooldown_and_min_beam_age` in [`test_ai_system.gd`](../../godot/tests/test_ai_system.gd).

### Defect 2: Ammo=1 Starvation Infinite Loop Against Defensive Enemies
- **Reproduction**: Play Relaxed `seed=5185` with Beginner agent until player ammo drops to `0`.
- **Expected**: Player regains enough ammo to fire multi-shot follow-ups or Secondary (`E`) bolts.
- **Actual**: `ammo_regen_timer` gave `1` ammo every `48` ticks (`0.80s`), which was slower than `Defensive`'s `34`-tick evasion cooldown — locking the player at `ammo = 1` forever (`180s` timeout, `6/473` shots).
- **Root Cause**: Slow flat regen without emergency reserve or kill ammo reward + wide `22px` `Defensive` threat radius and `55px` horizontal flee range.
- **Fix**: Added emergency capacitor recharge (`+1` ammo every `12` ticks while `ammo < 12`), `+8` ammo salvage per enemy kill in [`main.gd`](../../godot/scripts/main.gd), narrowed `Defensive` `threat_radius` to `12.0`, and refined standoff range (`38px`, `1.3x` speed).
- **Regression Test**: `_test_ammo_salvage_recharge_and_restart_cleanup` in [`test_difficulty_and_pacing.gd`](../../godot/tests/test_difficulty_and_pacing.gd).

### Defect 3: 60Hz HUD Node Allocation Churn
- **Reproduction**: Step `MainGame` for 60 ticks and inspect `BattleHUD._cards_container` children and frame time (`avg_frame_us`).
- **Expected**: Constant UI node count and low frame overhead.
- **Actual**: `_rebuild_cards()` called `queue_free()` on 7 card rows and instantiated ~56 new nodes 60 times/sec (`3181–3537 µs/frame`).
- **Fix**: Pre-allocated 7 pooled `CARD_SLOTS` in [`battle_hud.gd`](../../godot/scripts/ui/battle_hud.gd) and updated text/colors in-place. Headless physics step dropped to `819–927 µs/frame` (~3.7× faster).
- **Regression Test**: `_test_hud_card_pool_stability` in [`test_difficulty_and_pacing.gd`](../../godot/tests/test_difficulty_and_pacing.gd).

### Defect 4: Uncapped Simultaneous Enemy Firing & Zero Telegraphs
- **Reproduction**: Spawn 7 enemies in `start_battle(7, seed)`.
- **Expected**: Readable, staggered attacks with visual warning before high-speed shots.
- **Actual**: All 7 enemies rolled fire independently every frame with `0` telegraph and `600–780 px/s` speeds, creating unavoidable walls and `10–167ms` shield wipes.
- **Fix**: Implemented visible pre-fire attack telegraphs (`EnemyShip.begin_telegraph` / `_draw` amber reticle & aim line), `global_fire_cooldown_ticks`, `max_simultaneous_enemy_projectiles`, longer `shield_invuln_ticks`, `ExplosionFx` impact bursts, and 3-phase wave deployment (`OPENING -> MIDDLE -> LATE`).
- **Regression Test**: `_test_wave_pacing_and_telegraphs` in [`test_difficulty_and_pacing.gd`](../../godot/tests/test_difficulty_and_pacing.gd).

### Defect 5: Deferred `queue_free()` Entities Surviving One Frame on Restart
- **Reproduction**: Call `start_battle` right after combat without waiting an idle frame.
- **Expected**: Playfield contains only freshly spawned session nodes.
- **Actual**: `queue_free()` left old nodes attached to `_playfield` until frame end.
- **Fix**: Explicitly called `_playfield.remove_child(child)` before `child.queue_free()` and reset `auto_pilot`, `phase`, `stats`, and `effects` in `start_battle`.
- **Regression Test**: `_test_ammo_salvage_recharge_and_restart_cleanup` in [`test_difficulty_and_pacing.gd`](../../godot/tests/test_difficulty_and_pacing.gd).

---

## 3. Centralized Balancing Architecture
Created [`DifficultySettings`](../../godot/scripts/core/difficulty_settings.gd) (`Resource`) with three presets under `godot/resources/game_settings/`:
- [`difficulty_relaxed.tres`](../../godot/resources/game_settings/difficulty_relaxed.tres)
- [`difficulty_standard.tres`](../../godot/resources/game_settings/difficulty_standard.tres) (initial default)
- [`difficulty_intense.tres`](../../godot/resources/game_settings/difficulty_intense.tres)

Players can switch presets anytime on menus, Pause, or in-game (`1`, `2`, `3`, or `V`), including stepping down to **Relaxed** mid-session without restarting. User selection persists via `user://settings.cfg`.

---

## 4. Initial vs Final Metrics Comparison

| Mode / Style | Baseline Win % | Final Win % | Baseline Avg Dur | Final Avg Dur | Baseline Hit % | Final Hit % |
|---|---:|---:|---:|---:|---:|---:|
| **Standard / Beginner** | `0.0%` (`0/5`) | **50.0%** (`5/10`) | `6.70s` | `37.65s` | `1.7%` | `5.7%` |
| **Standard / Standard** | `0.0%` (`0/10`) | **75.0%** (`15/20`) | `7.31s` | `26.64s` | `2.4%` | `6.9%` |
| **Standard / Expert** | `0.0%` (`0/5`) | **100.0%** (`10/10`) | `11.08s` | `14.95s` | `2.2%` | `9.0%` |
| **Relaxed / Beginner** | — | **85.0%** (`17/20`) | — | `50.70s` | — | `4.3%` |
| **Intense / Beginner** | — | **20.0%** (`2/10`) | — | `25.42s` | — | `6.4%` |
| **Intense / Expert** | — | **60.0%** (`6/10`) | — | `15.53s` | — | `9.1%` |

*(Detailed per-style metrics for Relaxed, Standard, and Intense are recorded in [`playtest-results.md`](playtest-results.md).)*

---

## 5. Screenshots of Actual Gameplay
- **Baseline**: `docs/qa/screenshots/baseline/{start,gameplay,gameover}.png`
- **Final Rebalanced**: `docs/qa/screenshots/final/{start,gameplay,gameover}.png` (mirrored in `screenshots/godot/`)

---

## 6. Regression Tests
Executed via `./scripts/test_godot.sh` (`5/5` test suites, `1827` assertions passed):
- `test_bio_loader`
- `test_ai_system` (includes `_test_evasion_cooldown_and_min_beam_age`)
- `test_combat_and_narratives`
- `test_scene_flow`
- `test_difficulty_and_pacing` (presets, mid-run switch, 3-phase wave progression, attack telegraphs & cancellation, capacitor ammo recharge, `+8` kill salvage, restart cleanup, fixed HUD card pool)

---

## 7. Known Remaining Problems & Limitations
- **Automated vs human playtesting**: Playtesting across the 20 baseline and 100 post-fix sessions was executed via our non-omniscient delayed-perception `PlayerAgent` driving real `Input` actions on `Main.tscn` rather than OS-level Accessibility cursor/keystroke injection (macOS sandbox restricts `System Events` UI automation without user Accessibility grants); visual rendering and window layout were verified via real Godot Metal/OpenGL viewport captures.
- **No sound effects**: Audio feedback remains unimplemented (`AudioServer` plays no combat SFX; damage and attack cues rely on visual telegraphs, shield rings, hit flash, and `ExplosionFx` bursts).
- **1v1 Defensive tail variance**: Although ammo starvation is resolved, Beginner-level players with `300ms` reaction lag and `±18px` aim jitter can still experience longer (`60–148s`) chases when a `Defensive` enemy (`Momo`, `Tink`, `Zorglu`) is the sole final survivor.
