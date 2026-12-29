# The Invader

> *"Then said Jesus unto him, Put up again thy sword into his place: for all they that take the sword shall perish with the sword."* — **Matthew 26:52**

## Screenshots

### Native Godot 4.7.2 Edition
![Godot Start Screen](screenshots/godot/start.png)

![Godot Gameplay](screenshots/godot/gameplay.png)

![Godot Post-Game Summary](screenshots/godot/gameover.png)

### Legacy Terminal Go Edition
<video src="screenshots/legacy/gameplay.mov" width="100%" controls autoplay loop muted></video>

![Legacy Example 1](screenshots/legacy/example-1.png)

![Legacy Example 2](screenshots/legacy/example-2.png)

![Legacy Example 3](screenshots/legacy/example-3.png)

![Legacy Example 4](screenshots/legacy/example-4.png)

> [!NOTE]
> This project is an enhanced fork of [sausheong/invaders](https://github.com/sausheong/invaders). It preserves the original Go terminal game while providing a feature-complete native **Godot 4.7.2** implementation under `godot/`.

---

## Repository Structure

```text
the-invader/
├── cmd/                 # Original Go application entry point
├── internal/            # Original Go systems (ai, entity, game, input, logger, renderer)
├── data/                # Original biographical dataset (aliens.json)
├── imgs/                # Original sprite sheet & starfield assets
├── godot/               # Native Godot 4.7.2 game (project.godot, scenes, scripts, assets, tests)
├── screenshots/
│   ├── legacy/          # Original Go terminal screenshots & video
│   └── godot/           # Godot runtime screenshots
├── docs/
│   └── migration/       # Go -> Godot architecture map and usage guide
├── scripts/             # Asset sync, Godot runner, and headless test scripts
├── build.sh             # Go build script -> ./game
├── README.md
└── go.mod
```

---

## Overview
**The Invader** is a tactical reimagining of Space Invaders focused on the human cost of conflict. Every enemy combatant is loaded from [`data/aliens.json`](data/aliens.json) with an individual identity, personal memories, family and friend relationships, and one of seven specialized behavioral profiles.

## Core Features

### Behavioral Engine & Autonomous Pilot
- **Seven Specialized Profiles**: Entities operate under *Aggressive*, *Defensive*, *Chaotic*, *Hunter*, *Stalker*, *Berserker*, and *Sniper* profiles mapped from their biographical traits.
- **Dynamic Trajectory Evasion**: Enemies evaluate incoming projectile trajectories (`VX`, `VY`, time-to-impact, threat radius, and arena bounds) and take profile-specific evasive action.
- **Autonomous Pilot (`--ai` / `M` / `Tab`)**: A deterministic autopilot detects imminent projectile threats, avoids wall traps, prioritizes targets, and switches between primary fire and bomb interception.

### Narrative Depth & End-of-Game Summaries
- **Biographical Intel & Stories**: Every combatant is paired with personal memories, family relationships, and friend stories, cycling dynamically in the tactical HUD.
- **Outcome-Based Narratives**: Victory, defeat, and aborted-engagement screens report verified session statistics (eliminated/surviving counts, active duration, damage received, accuracy, and intercepted projectiles) alongside reflections tied to the specific combatants involved.

### Combat & Aesthetics
- **Dual-Projectile System**:
  - **Primary Laser (`Q`)**: Rapid-fire green kinetic beam (`1` ammo, short cooldown, up to `6` concurrent).
  - **Secondary Disruptor (`E`)**: High-velocity cyan bolt (`2` ammo, longer cooldown, up to `3` concurrent, intercepts incoming enemy bombs mid-flight, and scores bonus points on direct hits).
- **Layered Shield Mechanics**: Three defensive shield layers surround the player cannon, absorbing enemy bombs and collisions with degrading visual rings (`Cyan` -> `Yellow` -> `Red`) before hull breach.
- **Matrix Aesthetic**: Green-tinted starfield visuals across both the native Godot renderer and the Go terminal renderer (iTerm2, Sixel, and responsive 256-color ANSI fallback).

## Controls
| Input | Action |
|-------|--------|
| **W / A / S / D** or **Arrow Keys** | Multidirectional movement (and enemy count selection) |
| **Q** | Fire Primary Laser |
| **E** | Fire Secondary Disruptor Bolt (bomb interception) |
| **Space / Enter** | Start game / confirm selection / exit Game Over |
| **P** | Pause / Resume gameplay |
| **M** or **Tab** | Toggle Autonomous Pilot mode |
| **C** or **Esc** | Quit (press **C** again in-game to confirm) |
| **Ctrl+C** | Immediate clean exit with terminal restoration (Go CLI) |
| **R** | Play again from Game Over screen |

---

## Quick Start

### Option 1: Native Godot 4.7.2 Edition
Prerequisites: **Godot 4.7+** (`godot` in `PATH`).

```bash
./scripts/sync_assets.sh        # Sync data/ and imgs/ into godot/assets/
./scripts/run_godot.sh          # Launch Godot visually (Single Player)
./scripts/run_godot.sh -- --ai  # Launch Godot visually in Autonomous Pilot mode
```

See [docs/migration/GODOT_GUIDE.md](docs/migration/GODOT_GUIDE.md) and [docs/migration/ARCHITECTURE_MAP.md](docs/migration/ARCHITECTURE_MAP.md) for migration details.

### Option 2: Go Terminal Edition
Prerequisites: **Go 1.23+** and an interactive terminal (`iTerm2`, Sixel terminal, or any ANSI 256-color terminal).

```bash
./build.sh
./game                  # Auto-detect terminal renderer
./game --ai             # Autonomous Pilot mode
./game --renderer ansi  # Force responsive 256-color ANSI fallback
```

---

## Testing
Run both test suites from the repository root:

```bash
# Go static checks, unit tests, and race detector
go vet ./...
go test -v ./...
go test -race ./...

# Godot headless unit and scene integration tests
./scripts/test_godot.sh
```
