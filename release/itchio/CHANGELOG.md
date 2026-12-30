# Changelog

All notable changes for **The Invader** releases are documented in this file.

## [1.0.0] - 2026-12-29 — Initial Public Desktop Release

### Engine & Architecture
- Migrated **The Invader** from the original Go/terminal prototype (`sausheong/invaders` lineage, archived in Git history prior to commit `a78b4a8`) into a standalone native **Godot 4.7.2** desktop application (`GL Compatibility`, `1100×600` scalable viewport).
- Added official square pixel branding icon (`godot/assets/branding/the-invader-icon.{png,icns,ico}`) integrated into `project.godot`, macOS `.app` bundle metadata, Windows PE executable resources, and Linux desktop integration assets.
- Configured production Godot export presets (`godot/export_presets.cfg`) excluding all test harnesses (`tests/*`, `playtest/*`) and development caches from shipped packages.
- Updated `BioLoader` and `GameConfig` asset loaders to read directly from virtual `res://` packed resources inside standalone `.pck` distributions.

### Gameplay, AI & Balancing
- Introduced centralized `DifficultySettings` presets (**Relaxed**, **Standard** default, **Intense**) switchable anytime via `1`, `2`, `3`, or `V` without restarting, persisted in `user://settings.cfg`.
- Redesigned battle flow around 3-phase wave deployment (**Opening -> Middle -> Late**), staggered global fire pacing, capped simultaneous enemy projectiles, and brief wave-entry descends.
- Fixed psychic frame-0 enemy projectile evasion by adding minimum beam flight age evaluation (`min_beam_age`), reaction commit bursts, and profile-specific evasion cooldowns.
- Fixed `ammo = 1` endgame stalemates against `Defensive` survivors by adding emergency capacitor recharge below `12` ammo and `+8` ammo salvage on every kill.
- Refined all seven behavioral profiles (**Aggressive**, **Defensive**, **Chaotic**, **Hunter**, **Stalker**, **Berserker**, **Sniper**), dual-weapon mechanics (`Q` Primary Laser / `E` bomb-intercepting Disruptor), layered shields, and Autonomous Pilot (`--ai` / `M` / `Tab`).

### Visual, Performance & Lifecycle Polish
- Added amber pre-fire charging reticles (`EnemyShip` attack telegraphs), wireframe explosion bursts (`ExplosionFx`), high-contrast projectile outlines, and degrading colored shield indicators.
- Eliminated per-frame HUD node rebuild churn and unconditional theme-override updates by pre-allocating a fixed 7-card pool with color-diff caching in `BattleHUD`.
- Eliminated per-frame AI and HUD `Dictionary`/`Array` temporary allocation churn across `MainGame`, `AutoPilot`, `EnemyAI`, and `ThreatEval`, plus synchronous zero-orphan playfield teardown (`_clear_playfield()` / `_exit_tree()`).
- Enforced bounded log retention (`max_log_files = 5`) and dirty-checked `user://settings.cfg` writes, and added `F11` fullscreen toggling.

### Compatibility & Packaging
- Built and verified standalone desktop archives for:
  - **macOS Universal (`arm64` + `x86_64`)**: `The-Invader-macOS-Universal.zip` (`The Invader.app`)
  - **Windows (`x86_64`)**: `The-Invader-Windows-x86_64.zip` (`The-Invader.exe` + `The-Invader.pck`)
  - **Linux (`x86_64`)**: `The-Invader-Linux-x86_64.zip` (`The-Invader.x86_64` + `The-Invader.pck` + `.desktop` launcher assets)
