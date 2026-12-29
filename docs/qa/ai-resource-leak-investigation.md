# AI Resource Leak Investigation (`docs/qa/ai-resource-leak-investigation.md`)

**Starting Repository State:**
- Branch: `main`
- Commit SHA: `b6925b9e2fa5940c16ffbb65f3b9287b359ac079`
- Working Tree: Clean prior to investigation

---

## A. Observed Symptoms
Across the project's lifetime (`1dc0d72` Go -> `8e10c1e` initial Godot port -> `b6925b9` current Godot build), excessive RAM inflation, CPU spikes during AI execution, and unbounded session log growth stemmed from distinct root causes across successive versions:
1. **Unbounded Log Files on Disk (Original Go `1dc0d72`, `a21ac18`, `origin/dev-mcp`)**: Every session created a new unrotated append-only file under `logs/game_<timestamp>.log`, and `1dc0d72` logged frame heartbeats indefinitely every 60 frames. (The legacy Go tree was retired from `HEAD` in `a78b4a8`.)
2. **Severe 60Hz Godot UI/Node Static Memory Inflation (Initial Godot Port `8e10c1e`)**: Running AI or active combat for even 4–5 minutes inflated Godot static memory from `31.12 MB` (`MENU`) to **`133.02 MB`** (`AI_4_min`) and left **`127.45 MB`** permanently retained after `MainGame.queue_free()`. (This was partially mitigated in `c818d89` by pooling `BattleHUD` card slots.)
3. **Remaining Residual Defects on Current `HEAD` (`b6925b9`)**:
   - Synchronous battle restarts leave **35 detached orphan nodes** (`OBJECT_ORPHAN_NODE_COUNT = 35`) inside `_playfield` removal until end-of-frame idle flush, with no `_exit_tree()` cleanup hook.
   - AI mode (`GameMode.AI_BATTLE`) triggers **~2.7× higher headless frame CPU cost** (`~95s` vs `~35s` for 108,000 ticks) than manual mode due to ~2,000–6,000 redundant `Array`/`Dictionary` allocations per second across `_build_sprite_views()`, `AutoPilot`, `EnemyAI`, and `ThreatEval`, plus 2,520 unconditional `add_theme_color_override()` mutations/sec in `BattleHUD`.
   - `_save_difficulty()` rewrites `user://settings.cfg` unconditionally on preset triggers without checking whether the setting changed, and `project.godot` relies on implicit log-retention defaults rather than explicit file limits.

---

## B. Reproduction Steps
1. **Headless Long-Run Reproduction (Scenarios A–E)**: Run Godot 4.7.2 headlessly against `res://scenes/Main.tscn` with `user://` isolated to a fresh directory (`HOME=/tmp/profile_home`), stepping 5m (`18,000` ticks), 15m (`54,000` ticks), 30m (`108,000` ticks), and 60m (`216,000` ticks, `22` enemies) in both `SINGLE_PLAYER` and `AI_BATTLE`, followed by 500 `KEY_M` toggles, 200 synchronous `start_battle()` restarts, and `game.queue_free()`.
2. **Historical `8e10c1e` Reproduction**: Extract `git archive 8e10c1e godot` into an isolated directory and execute the 5-batch (`1..5 min`, `6,000` ticks) AI profiler.
3. **Live Apple Silicon Metal GPU Reproduction**: Run real windowed `godot --path godot` under Apple M1 OpenGL 4.1 / Metal (`10s` Manual + `10s` AI + `120` `KEY_M` toggles + `30` restarts) while sampling `ps -o pid,rss,vsz,%cpu`, `Performance` monitors, `VRAM`, and `user://` disk bytes.

---

## C. Evidence

### 1. Historical `8e10c1e` Before-Fix Node Churn Inflation (`6,000` ticks AI)
| Checkpoint | Objects | Nodes | Orphans | Static Memory |
|---|---:|---:|---:|---:|
| `STARTUP` | `1522` | `1` | `0` | `23.96 MB` |
| `MENU` | `1673` | `60` | `0` | `31.12 MB` |
| `AI_1_min` (`1,200` ticks) | `1874` | `157` | `0` | `121.45 MB` |
| `AI_4_min` (`4,800` ticks) | `1896` | `179` | `0` | `133.02 MB` |
| `AI_5_min` (`6,000` ticks) | `1882` | `165` | `0` | `132.98 MB` |
| `AFTER_FREE` (post `queue_free`) | `1560` | `1` | `0` | **`127.45 MB`** |

### 2. Current `HEAD` (`b6925b9`) Baseline — Headless 30m / 60m & Stress Runs
| Scenario / Checkpoint | Objects | Nodes | Orphans | Static Mem | User Disk (`user://`) |
|---|---:|---:|---:|---:|---:|
| `STARTUP_EMPTY` | `1524` | `1` | `0` | `24.26 MB` | `285 B` (`godot.log`) |
| `MENU_LOADED` | `1815` | `128` | `0` | `32.63 MB` | — |
| `Scenario A: Manual 5m` (`18k` ticks) | `1891` | `163` | `0` | `34.53 MB` | `644 B` |
| `Scenario A: Manual 15m` (`54k` ticks) | `1889` | `161` | `0` | `34.52 MB` | `765 B` |
| `Scenario A: Manual 30m` (`108k` ticks) | `1889` | `161` | `0` | `34.52 MB` | `886 B` |
| `Scenario B: AI 5m` (`18k` ticks, `7` enemies) | `1893` | `165` | `0` | `34.71 MB` | `1071 B` |
| `Scenario B: AI 15m` (`54k` ticks, `7` enemies) | `1892` | `164` | `0` | `34.79 MB` | `1193 B` |
| `Scenario B: AI 30m` (`108k` ticks, `7` enemies) | `1891` | `163` | `0` | `34.80 MB` | `1315 B` |
| `Scenario C: AI 60m` (`216k` ticks, `22` enemies, `175` battles) | `2012` | `224` | `0` | `35.63 MB` | `—` (`max 36.39 MB`) |
| `Scenario D: Pre-toggle start_battle()` (`D_BEFORE`) | `1937` | `159` | **`35`** | `35.03 MB` | — |
| `Scenario D: After 500x KEY_M toggles` | `1892` | `164` | `0` | `34.85 MB` | — |
| `Scenario E: After 200 restarts` | `1887` | `159` | `0` | `34.88 MB` | — |
| `AFTER_GAME_QUEUE_FREE` (7-enemy / 22-enemy) | `1565` | `1` | `0` | `29.81–29.88 MB` | `1912 B` |

### 3. Live Apple M1 Graphical GPU Run (`b6925b9`, OpenGL 4.1 / Metal)
| Checkpoint | OS RSS | VRAM | Objects | Nodes | Static Mem | Draw Calls |
|---|---:|---:|---:|---:|---:|---:|
| `t=5s` (Shader/Scene warmup) | `188.3 MB` (`192848 KB`) | `16.22 MB` | `1871` | `162` | `36.38 MB` | `56` |
| `t=15s` (`GRAPH_A` Manual 10s) | `124.4 MB` (`127344 KB`) | `16.22 MB` | `1870` | `161` | `36.38 MB` | `53` |
| `t=20s` (`GRAPH_B_AI` AI 5s) | `123.0 MB` (`125968 KB`) | `16.22 MB` | `1875` | `166` | `36.44 MB` | `63` |
| `t=30s` (Post-toggles & 30 restarts) | `124.2 MB` (`127168 KB`) | `16.22 MB` | `1868` | `159` | `36.40 MB` | `53` |
| `END_AFTER_FREE` | — | `12.84 MB` | `1548` | `1` | `33.95 MB` | `0` |
| Disk (`user://`, incl. `shader_cache` + `godot.log`) | `4 KB` (`godot.log`: `1533 B`) | — | — | — | — | — |

*Distinction note:* The initial `188 MB -> 124 MB` RSS curve reflects macOS Metal/GL shader initialization and VM working-set trimming, not a retained leak; AI mode on `HEAD` shows high temporary GDScript allocation rate (`~2.7×` slower headless CPU throughput than manual) rather than unbounded RAM growth, **plus** a deterministic `35`-node synchronous orphan spike on `start_battle()`.

---

## D. Exact Source-Code Cause

1. **Historical Disk Leak (`1dc0d72`, `a21ac18` — Go)**:
   - `internal/logger/logger.go`: `Init()` opened `logs/game_<timestamp>.log` with `os.O_APPEND` and no rotation or size limit.
   - `1dc0d72:internal/game/update.go:69`: `if g.loop%60 == 0 { logger.Info("Heartbeat: Frame %d, State %d, Entities: %d", ...) }` continuously wrote to disk on every game second.
2. **Historical RAM Leak (`8e10c1e` — Initial Godot Port)**:
   - `godot/scripts/ui/battle_hud.gd:198` (`_rebuild_cards`): called `child.queue_free()` on all 7 rows and allocated ~56 new `HBoxContainer`/`VBoxContainer`/`Label` instances every physics tick (`3,360` UI nodes/sec), leaving `+96 MB` in Godot's allocator/message pools after `queue_free()`.
3. **Current `HEAD` (`b6925b9`) Residual Lifecycle, Allocation & Storage Issues**:
   - **Synchronous Orphan Spike (`godot/scripts/main.gd:233-235`, `start_battle`)**:
     Calling `_playfield.remove_child(child)` *before* `child.queue_free()` immediately orphans all existing playfield children (`orphans = 35` observed at `D_BEFORE`) until the end-of-frame idle flush, and omits an `_exit_tree()` teardown clearing `aliens`, `alien_ai`, `beams`, `bombs`, `effects`.
   - **Per-Frame AI Allocation Churn (`godot/scripts/main.gd:556-578`, `698-719`, `942-957`; `auto_pilot.gd:165-184`; `enemy_ai.gd:100-188`; `threat_eval.gd:6-77`)**:
     Every 60Hz tick with AI active, `_apply_autopilot()` creates a temporary `active_aliens` array and invokes `_build_sprite_views()` 3 times (`main.gd:564-567`), plus a 4th `_build_sprite_views(beams)` call in `_update_aliens()` (`main.gd:698`), instantiating thousands of ephemeral `Dictionary` and `Array[Dictionary]` wrappers per second (`enemy_state`, `threat`, `_try_evade` result dict, `_select_target` candidate dicts).
   - **Unconditional 60Hz Theme-Override Churn (`godot/scripts/ui/battle_hud.gd:276-340`)**:
     `_update_card_pool()` executes `42` `add_theme_color_override("font_color", ...)` calls per physics tick even when card colors and alphas have not changed, contributing to `13.6–14.4 ms` `TIME_PROCESS`.
   - **Redundant Settings Writes (`godot/scripts/main.gd:113-128`) & Implicit Log Limits (`godot/project.godot`)**:
     `set_difficulty_by_name(..., true)` calls `_save_difficulty()` -> `cfg.save(SETTINGS_PATH)` even when `difficulty_id` did not change, and `project.godot` does not explicitly enforce `[debug]` log-file caps.

---

## E. Why Previous Implementations Did Not Prevent It
- Early Go recovery focused on preserving existing logger behavior; only later was the Go tree retired (`a78b4a8`).
- The initial Godot port (`8e10c1e`) replicated Go's immediate-mode terminal UI (`renderUI`) by tearing down and recreating SceneTree `Control` nodes at 60Hz (`BattleHUD._rebuild_cards()`), which was only caught when `playtest_driver.gd` profiled `3.2–3.5 ms/frame` in `c818d89`.
- While `c818d89` fixed the HUD node rebuild leak (`_init_card_pool()`), the rushed `_playfield.remove_child(child); child.queue_free()` workaround left synchronous orphan nodes, `_build_sprite_views()` kept allocating thousands of per-frame AI `Dictionary` wrappers, and `_update_card_pool()` still applied 42 theme overrides/tick unconditionally.

---

## F. Proposed Correction
1. **Zero-Orphan Playfield Lifecycle (`godot/scripts/main.gd`)**:
   - Extract `_clear_playfield()` that clears `aliens`, `alien_ai`, `beams`, `bombs`, `effects`, removes each child from `_playfield`, and calls `child.free()` synchronously (safe outside child signal callbacks) for immediate `0`-orphan teardown during `start_battle()` and `_exit_tree()`.
   - Release dead/cancelled `ExplosionFx` and projectile nodes promptly, and expose read-only controller/entity diagnostic counts without storing frame history.
2. **Allocation-Free AI Pipeline (`main.gd`, `auto_pilot.gd`, `enemy_ai.gd`, `threat_eval.gd`)**:
   - Replace per-frame `_build_sprite_views()` `Array`/`Dictionary` allocation storms in `MainGame`, `AutoPilot`, `EnemyAI`, and `ThreatEval`: read `.alive`, `.pos`, `.size`, `.vel`, `.age` via direct object properties (while keeping `Dictionary` input compatibility for existing unit tests!), reuse a persistent `enemy_state` / `threat` / evasion buffer inside `EnemyAI` and `MainGame`, and remove temporary candidate `Dictionary` allocations from `AutoPilot._select_target()`.
3. **Dirty-Checked HUD Overrides (`godot/scripts/ui/battle_hud.gd`)**:
   - Cache each pooled slot's last applied `Color` and only call `add_theme_color_override("font_color", col)` when color/alpha actually changes.
4. **Controlled Storage Persistence (`godot/scripts/main.gd`, `godot/project.godot`)**:
   - Skip `cfg.save(SETTINGS_PATH)` when `difficulty_id` has not changed (and defer/guard cleanly), and explicitly set `[debug] file_logging/enable_file_logging=true` with bounded rotation (`file_logging/max_log_files=5`) in `project.godot`.
5. **Regression Tests (`godot/tests/test_ai_system.gd` & `test_memory_and_lifecycle.gd`)**:
   - Add automated lifecycle, orphan-node, toggle-idempotency, multi-restart, disk-retention, and AI behavioral parity tests.


---

## Final Engineering Report

### Fix Implementation
Changed files:
1. [`godot/scripts/main.gd`](../../godot/scripts/main.gd):
   - Added `_clear_playfield()` and `_exit_tree()` to synchronously remove and `free()` playfield children, eliminating the `35`-node transient orphan spike on restarts (`orphans = 0`) and releasing collections cleanly on exit.
   - Removed `_build_sprite_views()` per-frame `Array`/`Dictionary` allocation storms from `_apply_autopilot()` and `_update_aliens()`, passing typed scene arrays (`aliens`, `bombs`, `beams`) directly and reusing `_enemy_state_buf`.
   - Reused pre-allocated `_hud_cards_buf` and wrote story fields via `_resolve_story_into()` instead of allocating 8+ Dictionaries per tick in `_refresh_hud()`.
   - Tracked `_persisted_difficulty_id` in `_save_difficulty()` so `user://settings.cfg` is written only when the user actually changes preset.
2. [`godot/scripts/ai/threat_eval.gd`](../../godot/scripts/ai/threat_eval.gd):
   - Added `evaluate_threat_into()` reusing caller-provided Dictionaries and reading `Projectile` properties directly (preserving `evaluate_threat()` and `Dictionary` input compatibility for standalone unit tests).
3. [`godot/scripts/ai/enemy_ai.gd`](../../godot/scripts/ai/enemy_ai.gd):
   - Added pre-allocated `_threat_buf` and `_evade_res` inside `EnemyAI._try_evade()`, removing per-enemy per-frame Dictionary allocations.
4. [`godot/scripts/ai/auto_pilot.gd`](../../godot/scripts/ai/auto_pilot.gd):
   - Read `EnemyShip` and `Projectile` fields directly in `_has_interceptable_bomb()`, `_dodge_threats()`, and `_select_target_into()` (reusing `_target_buf` cleanly while retaining `Dictionary` compatibility).
5. [`godot/scripts/ui/battle_hud.gd`](../../godot/scripts/ui/battle_hud.gd):
   - Cached per-slot label colors in `_card_slots` so `add_theme_color_override("font_color", ...)` is executed only when a label's color or alpha actually changes.
6. [`godot/scripts/entities/player_cannon.gd`](../../godot/scripts/entities/player_cannon.gd):
   - Cached `_last_ammo_shown`, `_last_alive_shown`, `_last_flash_active`, and `_last_shields_shown` to skip redundant string formatting and redraw calls when inactive/unchanged.
7. [`godot/project.godot`](../../godot/project.godot):
   - Explicitly declared `[debug]` `file_logging/enable_file_logging.pc=true` and bounded log rotation `file_logging/max_log_files=5`.
8. [`godot/tests/test_memory_and_lifecycle.gd`](../../godot/tests/test_memory_and_lifecycle.gd) & [`godot/tests/test_runner.gd`](../../godot/tests/test_runner.gd):
   - Added automated lifecycle, orphan-node, toggle-idempotency, storage-retention, and AI parity regression suite.

---

### Original Root Cause
In plain language:
- Historically, persistent storage grew without bound in the retired Go prototype because `internal/logger` opened append-only unrotated `logs/game_*.log` files every run while `internal/game/update.go` logged periodic heartbeats; and in the initial Godot port (`8e10c1e`), `BattleHUD._rebuild_cards()` destroyed and recreated ~56 UI nodes 60 times/second (`133.02 MB` static RAM at 4m, `127.45 MB` retained after `queue_free()`).
- On `HEAD` (`b6925b9`), synchronous battle restarts (`start_battle()`) called `_playfield.remove_child(child)` prior to `child.queue_free()`, creating `35` detached orphan nodes per restart until end-of-frame flush, while `MainGame`, `AutoPilot`, `EnemyAI`, `ThreatEval`, and `BattleHUD` recreated thousands of temporary `Dictionary`/`Array` wrappers and re-applied `42` unconditional `add_theme_color_override()` calls every 60Hz tick—inflating AI-mode headless frame cost by ~`2.7–9×` and writing `user://settings.cfg` even when unchanged.

---

### Before-and-After Evidence

#### 1. Headless Extended Comparison (Before `b6925b9` vs After Fix, plus `8e10c1e` Context)
| Metric | Historical (`8e10c1e`) | Baseline (`b6925b9`) | After Fix |
|---|---:|---:|---:|
| Static RAM at startup (`MENU_LOADED`) | `31.12 MB` | `32.63 MB` | `32.67 MB` |
| Static RAM after 5 min (`AI`, `7` enemies) | `132.98 MB` | `34.71 MB` | `34.77 MB` |
| Static RAM after 15 min (`AI`, `7` enemies) | — | `34.79 MB` | `34.84 MB` |
| Static RAM after 30 min (`AI`, `7` enemies) | — | `34.80 MB` | `34.84 MB` |
| Static RAM after 60 min (`AI`, `22` enemies) | — | `35.63 MB` | `35.71 MB` |
| Disk usage (`user://`) at startup | `288 B` | `285 B` | `291 B` |
| Disk usage (`user://`) after 30m A+B + toggles + restarts | — | `1,912 B` (`1` log) | `1,917 B` (`1` log) |
| Node count (`Scenario B 30m` / `Scenario C 60m`) | `165` (5m) | `163` / `224` | `165` / `233` |
| Object count (`Scenario B 30m` / `Scenario C 60m`) | `1882` (5m) | `1891` / `2012` | `1893` / `2021` |
| Synchronous orphans on `start_battle()` (`D_BEFORE`) | — | **`35`** | **`0`** |
| Wall-clock CPU for 30m A + 30m B + 500 toggles + 200 restarts | — | `132.0s` (`2m 12s`) | **`23.0s` (5.7× faster)** |
| Wall-clock CPU for 60m `22`-enemy AI (`216k` ticks) | — | `125.27s` | **`35.06s` (3.6× faster)** |
| Headless playtest frame time (`AvgFrame` on Standard AI) | — | `827–844 µs` | **`90.3–102.4 µs` (~8.5× faster)** |
| Restart / Cleanup static RAM (`AFTER_FREE`) | `127.45 MB` | `29.81 MB` | **`29.79–29.86 MB`** |

#### 2. Live Apple M1 GPU Graphical Comparison (`OpenGL 4.1 / Metal`)
| Metric | Before (`b6925b9`) | After Fix |
|---|---:|---:|
| OS RSS at 30s (`ps`, after A+B+toggles+restarts) | `127,168 KB` (`124.2 MB`) | **`99,232 KB` (`96.9 MB`)** |
| VRAM (`RENDER_VIDEO_MEM_USED`) | `16.22 MB` (`12.84 MB` after free) | `16.22 MB` (`12.84 MB` after free) |
| Physics step time (`GRAPH_B_AI`) | `1.11–1.19 ms` | **`0.82 ms`** |
| GPU `user://` disk usage (`shader_cache` + `godot.log`) | `4 KB` (`godot.log`: `1533 B`) | `4 KB` (`godot.log`: `1533 B`) |

---

### Regression Tests
Executed `HOME=/tmp/godot_home ./scripts/test_godot.sh` (`6/6` suites, **`1884` assertions** passed, `0` failures):
- `[PASS] test_bio_loader`
- `[PASS] test_ai_system` (7 behavioral profiles, bounds, predictive evasion, AutoPilot dodging/interception, evasion cooldowns)
- `[PASS] test_combat_and_narratives` (W/A/S/D bounds, Q/E dual weapons, bomb interception, shields, victory/defeat narratives)
- `[PASS] test_scene_flow` (menu, setup, loading, pause freeze, confirm quit, game over)
- `[PASS] test_difficulty_and_pacing` (presets, mid-run switch, waves, telegraphs, capacitor/salvage ammo, release metadata/icon)
- `[PASS] test_memory_and_lifecycle` (synchronous zero-orphan restarts across 10 consecutive sessions, 200x AI toggles idempotency & controller bounds, 1,200-tick manual & 2,400-tick 22-enemy AI memory stability, Projectile vs Dictionary threat eval parity, AutoPilot battle completion & narratives, and log retention cap verification)

---

### Gameplay Integrity
Verified behavioral parity after fixes:
- `test_ai_system` and `test_memory_and_lifecycle` verified identical `ThreatEval` results between `Projectile` and `Dictionary` inputs, active evasion triggers, all 7 enemy movement profiles, and full `AutoPilot` battle completion with narratives.
- Re-ran `./scripts/playtest_godot.sh -- --beginner 0 --standard 10 --expert 5 --difficulty standard --seed 6000`:
  - **Standard** (`10` sessions): `80.0%` wins (`8/10`), `27.35s` avg duration, `6.8%` hit rate (`67/982`), `90.3 µs/frame` avg.
  - **Expert** (`5` sessions): `100.0%` wins (`5/5`), `15.53s` avg duration, `9.1%` hit rate (`35/384`), `102.4 µs/frame` avg.

---

### Remaining Concerns
- Windows (`x86_64`) and Linux (`x86_64`) native OS RSS/VRAM profiling were not run on this macOS Apple Silicon host; cross-platform PCK memory/lifecycle logic was verified identically under Godot 4.7.2 on macOS.
- Automated extended stress benchmarks verified up to 60 minutes (`216,000` ticks) of simulated 60Hz game time (~`35s` headless wall-clock) plus 30s of real Metal GPU rendering; multi-hour wall-clock GPU soak testing remains unexecuted.

---

### Final Status
**FIXED AND VERIFIED.**
