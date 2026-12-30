# Godot 4.7.2 Guide

## Requirements
- **Godot Engine 4.7+** (`godot` in `PATH`, tested on `4.7.2.stable`)

## Running the Game
Launch visually in normal mode or Autonomous Pilot (`--ai`) mode:

```bash
./scripts/run_godot.sh
./scripts/run_godot.sh -- --ai
```

Or run directly with the Godot CLI / Godot Editor:

```bash
godot --path godot
godot --path godot -- --ai
```

## Running Headless Tests
Execute all GDScript unit and integration tests (`test_bio_loader`, `test_ai_system`, `test_combat_and_narratives`, `test_scene_flow`, `test_difficulty_and_pacing`, `test_memory_and_lifecycle`):

```bash
./scripts/test_godot.sh
```

To run the non-omniscient automated playtest harness:

```bash
./scripts/playtest_godot.sh
```

## Controls
- **W / A / S / D** or **Arrow Keys**: Move cannon (and change enemy count in selection)
- **Q**: Fire Primary Laser (`1` ammo, fast cooldown)
- **E**: Fire Secondary Disruptor Bolt (`2` ammo, intercepts incoming bombs mid-air)
- **1 / 2 / 3** or **V**: Switch Difficulty (`Relaxed` / `Standard` / `Intense`) at any time, including during Pause without restarting
- **Space / Enter**: Start / confirm / exit Game Over
- **P**: Pause / Resume
- **M / Tab**: Toggle Autonomous Pilot
- **F11**: Toggle Fullscreen / Windowed mode
- **C / Esc**: Quit (press `C` again in-game to confirm)
- **R**: Replay from Game Over screen
