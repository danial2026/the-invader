# The Invader

> *"Then said Jesus unto him, Put up again thy sword into his place: for all they that take the sword shall perish with the sword."* — **Matthew 26:52**

## Screenshots

<video src="screenshots/gameplay.mov" width="100%" controls autoplay loop muted></video>

![Example 1](screenshots/example-1.png)

![Example 2](screenshots/example-2.png)

![Example 3](screenshots/example-3.png)

![Example 4](screenshots/example-4.png)

> [!NOTE]
> This project is an enhanced fork of [sausheong/invaders](https://github.com/sausheong/invaders). It introduces specialized behavioral profiles, trajectory-based evasion, an autonomous pilot, expanded biographical narratives, layered shields, and terminal-adaptive rendering.

---

## Overview
**The Invader** is a terminal-based tactical reimagining of Space Invaders focused on the human cost of conflict. Instead of anonymous waves, each opponent is an individually named entity loaded from biographical data, complete with personal memories, family ties, and a distinct combat behavior profile.

## Core Features

### Behavioral Engine & Autonomous Pilot
- **Seven Specialized Profiles**: Entities operate under *Aggressive*, *Defensive*, *Chaotic*, *Hunter*, *Stalker*, *Berserker*, and *Sniper* profiles mapped from their biographical traits.
- **Dynamic Trajectory Evasion**: Enemies evaluate incoming projectile trajectories (`VX`, `VY`, time-to-impact, threat radius, and arena bounds) and take profile-specific evasive action.
- **Autonomous Pilot (`--ai` / `M` / `Tab`)**: A deterministic autopilot detects imminent projectile threats, avoids wall traps, prioritizes targets, and switches between primary fire and bomb interception.

### Narrative Depth & End-of-Game Summaries
- **Biographical Intel & Stories**: Every combatant is paired with personal memories, family relationships, and friend stories from `data/aliens.json`, cycling dynamically in the tactical HUD.
- **Outcome-Based Narratives**: Victory, defeat, and aborted-engagement screens report verified session statistics (eliminated/surviving counts, active duration, damage received, accuracy, and intercepted projectiles) alongside reflections tied to the specific combatants involved.

### Combat & Rendering
- **Dual-Projectile System**:
  - **Primary Laser (`Q`)**: Rapid-fire green kinetic beam (`1` ammo, short cooldown, up to `6` concurrent).
  - **Secondary Disruptor (`E`)**: High-velocity cyan bolt (`2` ammo, longer cooldown, up to `3` concurrent, intercepts incoming enemy bombs mid-flight, and scores bonus points on direct hits).
- **Layered Shield Mechanics**: Three defensive shield layers surround the player cannon, absorbing enemy bombs and collisions with degrading visual rings (`Cyan` -> `Yellow` -> `Red`) before hull breach.
- **Matrix Aesthetic & Terminal Fallbacks**: Matrix-tinted visual rendering with automatic terminal capability detection across iTerm2 inline graphics, Sixel terminals, and a responsive 256-color ANSI half-block/HUD fallback.

## Controls
| Input | Action |
|-------|--------|
| **W / A / S / D** or **Arrow Keys** | Multidirectional movement (and count selection in menu) |
| **Q** | Fire Primary Laser |
| **E** | Fire Secondary Disruptor Bolt (bomb interception) |
| **Space / Enter** | Start game / confirm selection / exit Game Over |
| **P** | Pause / Resume gameplay |
| **M** or **Tab** | Toggle Autonomous Pilot mode |
| **C** or **Esc** | Quit (requires pressing **C** again in-game to confirm) |
| **Ctrl+C** | Immediate clean exit with terminal restoration |
| **R** | Play again from Game Over screen |

## Requirements
- **Go 1.23+**
- **OS**: macOS (Apple Silicon / Intel) or Linux (`x86_64` / `arm64`)
- **Terminal Emulator**:
  - **Universal ANSI Fallback**: macOS `Terminal.app`, GNOME Terminal, `xterm`, `Alacritty`, `Kitty`, `tmux`, or SSH sessions
  - **Optional Enhanced Graphics**: `iTerm2` (inline image protocol) or Sixel-capable terminals (`WezTerm`, `mlterm`, `foot`, `yaft`)

## Installation & Building
```bash
git clone https://github.com/danial2026/the-invader.git
cd the-invader
./build.sh
```
Or build directly with Go:
```bash
go build -o game ./cmd/invaders
```

## Running
```bash
# Standard interactive mode (auto-detects terminal capabilities)
./game

# Start directly in Autonomous Pilot mode
./game --ai

# Override terminal renderer backend (auto, ansi, sixel, iterm2)
./game --renderer ansi
INVADER_RENDERER=ansi ./game
```

## Optional Terminal Graphics
By default, `DetectTerminal()` selects:
- `iTerm2` inline image rendering when running directly in `iTerm.app` (outside `tmux`/`screen`).
- `Sixel` rendering on Sixel-capable terminals (`WezTerm`, `mlterm`, `foot`, `yaft`, `xterm-sixel`).
- `ANSI` 256-color half-block + crisp terminal HUD rendering everywhere else (including `xterm-256color`, macOS `Terminal.app`, GNOME Terminal, and `tmux`).

All gameplay features and controls work identically in ANSI fallback mode, including dynamic resizing (`SIGWINCH`) down to compact terminal windows (`80x24`).

## Testing
Run static checks, unit tests, and integration tests:
```bash
go vet ./...
go test -v ./...
go test -race ./...
```

## Troubleshooting
- **`open /dev/tty: device not configured`**: The game requires an interactive terminal (TTY) to initialize keyboard input and screen buffers; do not launch `./game` with stdin/stdout redirected without a PTY.
- **Garbled characters over SSH or tmux**: Force the ANSI fallback with `./game --renderer ansi` or `INVADER_RENDERER=ansi ./game`.
- **Missing `imgs/` or `data/` assets**: If `imgs/sprites.png`, `imgs/bg.png`, or `data/aliens.json` cannot be read, the game logs a warning to `logs/game_*.log` and starts with generated fallback graphics/data.
- **Known Limitations**: Runtime verification in this repository was conducted on macOS (`darwin/arm64`); Linux (`linux/amd64`, `linux/arm64`) and Intel macOS (`darwin/amd64`) compatibility is verified via compilation checks and portable `termbox-go` abstractions.
