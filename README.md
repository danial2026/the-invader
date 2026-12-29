# The Invader

> *"Then said Jesus unto him, Put up again thy sword into his place: for all they that take the sword shall perish with the sword."* — **Matthew 26:52**

## Screenshots

![Godot Start Screen](screenshots/godot/start.png)

![Godot Gameplay](screenshots/godot/gameplay.png)

![Godot Post-Game Summary](screenshots/godot/gameover.png)

> [!NOTE]
> Originally inspired by [sausheong/invaders](https://github.com/sausheong/invaders), **The Invader** is now a native **Godot 4.7.2** game under [`godot/`](godot/project.godot).

---

## Repository Structure

```text
the-invader/
├── godot/               # Native Godot 4.7.2 game (project.godot, scenes, scripts, assets, tests)
├── screenshots/
│   └── godot/           # Runtime screenshots (start, gameplay, gameover)
├── docs/
│   └── migration/       # Migration architecture map and Godot guide
├── scripts/             # Launch and headless test runners
├── README.md
└── AI_EXPLAINED.md
```

---

## Overview
**The Invader** is a tactical reimagining of Space Invaders focused on the human cost of conflict. Every enemy combatant is loaded from [`godot/assets/data/aliens.json`](godot/assets/data/aliens.json) with an individual identity, personal memories, family and friend relationships, and one of seven specialized behavioral profiles.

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
- **Matrix Aesthetic**: Green-tinted starfield visuals (`bg.png`) paired with nearest-neighbor pixel sprites (`sprites.png`) in a `1100×600` split-pane layout.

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
| **R** | Play again from Game Over screen |

---

## Quick Start
Prerequisites: **Godot 4.7+** (`godot` in `PATH`).

```bash
./scripts/run_godot.sh          # Launch in Single Player mode
./scripts/run_godot.sh -- --ai  # Launch in Autonomous Pilot mode
```

See [docs/migration/GODOT_GUIDE.md](docs/migration/GODOT_GUIDE.md) and [docs/migration/ARCHITECTURE_MAP.md](docs/migration/ARCHITECTURE_MAP.md) for architecture and usage details.

---

## Testing
Run the headless Godot unit and scene integration suite from the repository root:

```bash
./scripts/test_godot.sh
```
