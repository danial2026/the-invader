# Go to Godot 4.7.2 Architecture Map

This document maps each original Go subsystem in `cmd/` and `internal/` to its native Godot 4.7.2 counterpart under `godot/`, preserving full behavioral and narrative parity while keeping the Go terminal edition functional.

---

## Subsystem Mapping

| Subsystem | Original Go Source | Native Godot Equivalent | Parity Notes |
|-----------|--------------------|-------------------------|--------------|
| Entry Point & Flags | `cmd/invaders/main.go` | `godot/scenes/Main.tscn`, `godot/scripts/main.gd` | Supports `--ai` CLI user flag and full 60Hz deterministic simulation (`step_simulation`). |
| Configuration & Sprite Atlas | `internal/game/types.go` | `godot/scripts/core/game_config.gd` | Preserves `1100×600` layout (`600` playfield / `500` HUD), exact `sprites.png` crop rects, Matrix green background tint, and procedural fallbacks. |
| Biographies & Traits | `internal/game/helper.go`, `data/aliens.json` | `godot/scripts/core/bio_loader.gd`, `godot/assets/data/aliens.json` | Loads, validates, and sanitizes all 22 characters, stories, family/friend ties, and maps all 7 profiles. |
| Trajectory Threat Eval | `internal/ai/ai.go` (`EvaluateThreat`) | `godot/scripts/ai/threat_eval.gd` | Computes projectile `(VX, VY)` time-to-impact, prioritizes soonest hit, and flips evasion near walls. |
| 7 Enemy Profiles | `internal/ai/ai.go` (`EnemyAI`) | `godot/scripts/ai/enemy_ai.gd` | Implements `Aggressive`, `Defensive`, `Chaotic`, `Hunter`, `Stalker`, `Berserker`, and `Sniper` with seeded RNG and strict bounds clamping. |
| Autonomous Pilot | `internal/ai/ai.go` (`Bot`) | `godot/scripts/ai/auto_pilot.gd` | Evades imminent bombs and divers, tracks walls, selects priority targets, and manages Q/E firing discipline. |
| Entities | `internal/entity/sprite.go` | `godot/scripts/entities/{player_cannon,enemy_ship,projectile}.gd` + `godot/scenes/*.tscn` | Differentiates Primary (`Q`) and Secondary (`E`) launchers, enemy bombs/bolts, layered shields, and defeated sprite tinting. |
| Menus & Tactical HUD | `internal/game/ui.go`, `internal/game/render.go` | `godot/scripts/ui/*.gd` + `godot/scenes/*.tscn` | Replicates Start Screen, Count Selection, Loading Sequence, paginated Target Info + cycling Stories HUD, Pause, Confirm Quit, and Game Over modal. |
| Post-Game Narratives | `internal/game/render.go` (`generateEndingText`) | `godot/scripts/core/session_stats.gd` | Tracks verified shots, hits, interceptions, duration, damage, and surviving/eliminated biographical summaries. |
| Automated Tests | `internal/**/*_test.go` | `godot/tests/*.gd` + `scripts/test_godot.sh` | Runs unit and scene-tree integration tests headlessly via `godot --headless`. |
