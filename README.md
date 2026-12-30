# The Invader

<p align="center">
  <img src="release/branding/the-invader-cover.png" alt="The Invader Cover" width="630" />
</p>

> *"Then said Jesus unto him, Put up again thy sword into his place: for all they that take the sword shall perish with the sword."* — **Matthew 26:52**

A Matrix-inspired tactical reimagining of Space Invaders built with **Godot 4.7.2**, originally inspired by [sausheong/invaders](https://github.com/sausheong/invaders). Every enemy craft has an individual name, biography, family and friend stories, predictive trajectory evasion, and one of seven behavioral combat profiles.

---

## Screenshots

| Start Menu | Tactical Battle |
|---|---|
| ![Main Menu](release/screenshots/01-main-menu.png) | ![Gameplay](release/screenshots/02-gameplay.png) |

| Enemy Profiles & Attack Telegraphs | Dual Weapons & Layered Shields |
|---|---|
| ![Enemy Behaviors](release/screenshots/03-enemy-behaviors.png) | ![Combat and Shields](release/screenshots/04-combat-and-shields.png) |

![Post-Battle Summary](release/screenshots/05-game-over-summary.png)

---

## Repository Structure

```text
the-invader/
├── godot/                   # Native Godot 4.7.2 game (project.godot, scenes, scripts, assets, tests)
│   ├── assets/branding/     # Official square pixel icon (.png, .icns, .ico)
│   ├── assets/data/         # Biographical records (aliens.json, 22 entities)
│   ├── assets/imgs/         # Matrix starfield and pixel sprite sheet
│   ├── resources/           # Centralized DifficultySettings (.tres presets)
│   ├── scenes/              # Production scenes (Main, StartScreen, SelectionScreen, etc.)
│   ├── scripts/             # Core engine, AI, entities, and HUD
│   ├── tests/               # Headless GDScript test suites (6 suites)
│   └── export_presets.cfg   # Desktop export configuration (macOS Universal, Windows, Linux)
├── release/
│   ├── branding/            # itch.io cover (630x500) and app icon (512x512)
│   ├── screenshots/         # 5 production gameplay screenshots
│   ├── itchio/              # Store description, metadata, and CHANGELOG.md
│   └── FINAL_RELEASE_REPORT.md
├── docs/
│   ├── migration/           # Go-to-Godot architecture map and run guide
│   └── qa/                  # Playtest baseline, results, and rebalance report
├── screenshots/godot/       # Synchronized Godot runtime captures
├── scripts/                 # Launch, headless tests, and playtest runners
├── AI_EXPLAINED.md          # Behavioral AI and evasion architecture
└── README.md
```

---

## Major Mechanics & Features

### Seven Enemy Behavioral Profiles
Mapped dynamically from biographical traits in [`godot/assets/data/aliens.json`](godot/assets/data/aliens.json):
- **Aggressive**: Closes horizontal gaps rapidly and descends into close combat.
- **Defensive**: Prioritizes trajectory evasion with multi-step sidesteps at medium range.
- **Chaotic**: Executes unpredictable reversals and vertical weaves.
- **Hunter**: Leads targets using horizontal cannon velocity and fires angled bolts.
- **Stalker**: Tracks alignment cautiously and steadies for deliberate shots.
- **Berserker**: Performs high-speed sweeping runs with vertical oscillation.
- **Sniper**: Holds elevated lanes and fires fast vertical bolts when aligned.

### Predictive Evasion, Telegraphs & Wave Pacing
- **Trajectory Evasion (`ThreatEval`)**: Evaluates incoming laser `(vx, vy)` time-to-impact with per-profile cooldowns and reaction commit bursts.
- **Attack Telegraphs**: Active enemies render an amber charging reticle prior to firing high-danger shots.
- **3-Phase Wave Deployment**: Battles escalate sequentially through **Opening -> Middle -> Late** phases with staggered global volley pacing.

### Combat, Shields & Autonomous Pilot
- **Primary Laser (`Q`)**: Rapid-fire emerald beam (`1` ammo, up to `6` concurrent) with emergency capacitor recharge below `12` ammo and `+8` salvage per kill.
- **Secondary Disruptor (`E`)**: High-velocity cyan bolt (`2` ammo, up to `3` concurrent) that pierces threats and **intercepts incoming enemy bombs mid-flight**.
- **Layered Shields**: Three defensive shield barriers (`Cyan -> Yellow -> Red`) absorb fire before hull breach.
- **Autonomous Pilot (`M` / `Tab` / `--ai`)**: Deterministic autopilot dodges threats, escapes walls, prioritizes targets, and switches between primary fire and bomb interception.
- **Dynamic Biographies & Summaries**: Live HUD cards cycle personal memories, family ties, and friend notes; post-game summaries reflect actual statistics and involved combatants.

### Difficulty Modes
Press `1`, `2`, `3`, or `V` anytime—on menus, Pause, or mid-battle—to switch presets without restarting:
- **Relaxed (`1`)**: Slower projectiles, longer attack telegraphs, lower density, and `+1` shield recovery on wave transitions.
- **Standard (`2`, Default)**: Balanced tactical challenge and steady escalation.
- **Intense (`3`)**: Faster movement, tighter telegraphs, and heavier simultaneous pressure.

---

## Controls

| Input | Action |
|---|---|
| `W / A / S / D` or Arrow Keys | Move cannon (and adjust enemy count in setup) |
| `Q` | Fire Primary Laser (`1` ammo) |
| `E` | Fire Secondary Disruptor Bolt (`2` ammo, intercepts bombs) |
| `1` / `2` / `3` or `V` | Select / switch Difficulty (`Relaxed` / `Standard` / `Intense`) |
| `Space` / `Enter` | Start game / confirm / exit Game Over |
| `P` | Pause / Resume |
| `M` or `Tab` | Toggle Autonomous Pilot mode |
| `F11` | Toggle Fullscreen / Windowed mode |
| `C` or `Esc` | Quit (press `C` again in-game to confirm) |
| `R` | Play again from Game Over screen |

---

## Running & Installation

### Prebuilt Release Packages (itch.io)
Exported distributables under `release/packages/` (reproducible locally from `godot/export_presets.cfg`):
- **Windows (`x86_64`)**: Extract `The-Invader-Windows-x86_64.zip` and run `The-Invader.exe` (keep `The-Invader.pck` in the same folder).
- **macOS (`Universal` Apple Silicon & Intel)**: Extract `The-Invader-macOS-Universal.zip` and open `The Invader.app` (or run `xattr -cr "The Invader.app"` if Gatekeeper prompts for ad-hoc signed downloads).
- **Linux (`x86_64`)**: Extract `The-Invader-Linux-x86_64.zip`, run `chmod +x The-Invader.x86_64 && ./The-Invader.x86_64`.

See [`release/itchio/project-description.md`](release/itchio/project-description.md) and [`release/itchio/project-metadata.md`](release/itchio/project-metadata.md) for store details.

### From Source (Godot 4.7+)
Prerequisites: **Godot Engine 4.7+** (`godot` in `PATH`).

```bash
./scripts/run_godot.sh          # Launch in Single Player mode
./scripts/run_godot.sh -- --ai  # Launch in Autonomous Pilot mode
```

### Building Release Exports
With Godot `4.7.2.stable` export templates installed:

```bash
godot --headless --path godot --export-release "macOS Universal" "../release/builds/macos/The Invader.app"
godot --headless --path godot --export-release "Windows x86_64" "../release/builds/windows/The-Invader.exe"
godot --headless --path godot --export-release "Linux x86_64" "../release/builds/linux/The-Invader.x86_64"
```

---

## Testing
Run the headless Godot unit and integration test suite from the repository root:

```bash
./scripts/test_godot.sh
```

To run the separate delayed-perception playtest harness:

```bash
./scripts/playtest_godot.sh -- --style standard --difficulty standard --runs 10 --seed 6000
```

---

## Original Go Implementation History
The original terminal-based Go prototype (`cmd/invaders`, `internal/`, `data/aliens.json`, `imgs/`) is preserved in Git history prior to commit `a78b4a8` (for example commit `a21ac18`), and its architecture mapping is documented in [`docs/migration/ARCHITECTURE_MAP.md`](docs/migration/ARCHITECTURE_MAP.md).
