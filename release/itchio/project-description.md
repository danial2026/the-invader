# The Invader — itch.io Store Description

## Short Description
A tactical Matrix-inspired Space Invaders where every alien has a name, family stories, predictive projectile evasion, and one of seven distinct AI combat profiles.

---

## Full Description

### Overview
**The Invader** is a tactical reimagining of classic arcade Space Invaders focused on the human—and alien—cost of battle. Behind every pixel invader on your radar sits an individual combatant with personal memories, relatives, and friends waiting back home.

### Gameplay & Wave Pacing
Instead of fighting an anonymous wall of targets, engagements unfold in three escalating combat phases (**Opening -> Middle -> Late**). Clear the vanguard while managing positioning, dual-weapon cooldowns, capacitor ammo regeneration, and salvage drops—then face tougher late-wave combinations without unfair instant spawn walls.

### Seven Distinct Enemy Personalities
Every combatant is mapped from their biographical trait into one of seven active AI profiles:
- **Aggressive** — Relentlessly closes horizontal distance and presses downward into combat range.
- **Defensive** — High threat sensitivity and multi-step sidestepping at medium standoff distance.
- **Chaotic** — Unpredictable lateral reversals and erratic dodging hops.
- **Hunter** — Reads your horizontal velocity to lead shots and intercept your movement lane.
- **Stalker** — Deliberately aligns beneath targets and pauses to fire tighter volleys.
- **Berserker** — High-speed sinusoidal sweeps across the playfield under rapid attack cycles.
- **Sniper** — Holds elevated anchor lanes and waits for clean vertical alignment before firing fast bolts.

### Predictive Trajectory Evasion & Attack Telegraphs
Enemies evaluate incoming laser trajectories (`vx, vy`) and sidestep predicted impact points within reaction cooldown limits. High-threat enemy attacks telegraph with an amber charging reticle so you can anticipate incoming danger and maneuver with purpose.

### Dual Weapons & Layered Shields
- **Primary Laser (`Q`)**: Rapid-fire emerald beam (`1` ammo, fast cooldown, up to `6` active) for sustained pressure.
- **Secondary Disruptor (`E`)**: High-velocity cyan bolt (`2` ammo, longer cooldown, up to `3` active) capable of piercing enemies and **intercepting incoming enemy bombs mid-air** for bonus score.
- **Layered Shields**: Three concentric defensive barriers (`Cyan -> Yellow -> Red`) absorb incoming fire and grant brief post-hit invulnerability before a hull breach.

### Autonomous Pilot Mode
Enable **Autonomous Pilot** (`--ai`, or press `M` / `Tab`) at any time to let the built-in tactical pilot dodge incoming trajectories, break wall traps, intercept bombs, and clear waves automatically—or switch back to manual control mid-battle.

### Enemy Biographies & Post-Battle Narratives
Watch live personal memories, family ties, and friend notes cycle beside each enemy in your tactical HUD as battles unfold. Every outcome—Victory, Defeat, or Aborted Engagement—closes with verified combat statistics and reflections grounded in the specific combatants lost or left behind.

### Difficulty Modes
Switch presets at any time—even mid-battle from gameplay or the Pause menu (`1`, `2`, `3`, or `V`)—without restarting:
- **Relaxed (`1`)**: Forgiving enemy speeds, longer telegraphs, lower projectile density, and `+1` shield recovery between phases.
- **Standard (`2`, Default)**: Balanced tactical challenge with readable attack telegraphs and steady escalation.
- **Intense (`3`)**: Faster enemies, tighter reaction windows, and heavier simultaneous pressure.

---

## Controls
| Input | Action |
|---|---|
| `W / A / S / D` or Arrow Keys | Move cannon (and adjust enemy count on setup screen) |
| `Q` | Fire Primary Laser (`1` ammo) |
| `E` | Fire Secondary Disruptor Bolt (`2` ammo; intercepts bombs) |
| `1` / `2` / `3` or `V` | Switch Difficulty (`Relaxed` / `Standard` / `Intense`) anytime |
| `Space` / `Enter` | Start / Confirm / Exit Game Over |
| `P` | Pause / Resume |
| `M` or `Tab` | Toggle Autonomous Pilot mode |
| `F11` | Toggle Fullscreen / Windowed mode |
| `C` or `Esc` | Quit (press `C` twice in-game to confirm) |
| `R` | Play again from Game Over screen |

---

## System Requirements
Built with **Godot 4.7.2 (GL Compatibility renderer)**.
- **macOS (Universal)**: macOS 13.0+ (Apple Silicon `arm64`, tested natively) or macOS 11.0+ (Intel `x86_64`, verified under Rosetta 2), OpenGL 3.3 / Metal-compatible display.
- **Windows (`x86_64`)**: 64-bit Windows 10/11, OpenGL 3.3 compatible GPU (exported `.exe` + `.pck`; PCK and PE format verified on macOS—native Windows hardware test pending).
- **Linux (`x86_64`)**: 64-bit Linux distribution with X11/Wayland, glibc, and OpenGL 3.3 drivers (exported binary + `.pck`; PCK and ELF format verified on macOS—native Linux hardware test pending).
- **Storage**: ~150 MB uncompressed (`27–58 MB` zipped depending on platform).

---

## Installation & Launch

1. Download the `.zip` archive for your platform (`Windows`, `macOS Universal`, or `Linux`).
2. Extract all files into a clean folder.
3. Launch the game:
   - **Windows**: Double-click `The-Invader.exe` (keep `The-Invader.pck` in the same folder).
   - **macOS**: Double-click `The Invader.app`. If Gatekeeper flags the unsigned ad-hoc app, right-click `The Invader.app` -> **Open**, or run `xattr -cr "The Invader.app"` in Terminal.
   - **Linux**: Run `chmod +x The-Invader.x86_64 && ./The-Invader.x86_64` (keep `The-Invader.pck` alongside the binary). Optional `.desktop` launcher instructions are included in `README-Linux.txt`.
4. Press `1`, `2`, `3`, or `V` on the Start Screen (or anytime in-game) to choose your difficulty, then press `Enter` / `Space` to enter setup and begin.

---

## Known Issues
- **No Audio / Sound Effects**: Combat currently relies on visual telegraphs, shield color shifts, hit flashes, and explosion wireframes; SFX/music playback is not implemented in `v1.0.0`.
- **Unsigned Distributables**: Release packages are not signed with commercial Apple Developer or Windows Authenticode certificates, so macOS Gatekeeper / Windows SmartScreen may show a first-run confirmation prompt.
- **Cross-Platform Runtime Note**: `macOS Universal` (`arm64` native and `x86_64` Rosetta 2) was executed directly on macOS hardware. Windows (`x86_64`) and Linux (`x86_64`) archives were cross-exported cleanly and verified via package extraction and clean-room PCK execution, while native booting on Windows/Linux machines has not yet been executed in this environment.
