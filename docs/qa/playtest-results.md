# Playtest Results (`godot/playtest/playtest_driver.gd`)

All sessions below were executed using the separate non-omniscient delayed-perception playtesting controller (`godot/playtest/playtest_driver.gd` + `godot/playtest/player_agent.gd`) driving the unmodified production `res://scenes/Main.tscn` via Godot `Input` actions (`move_left`, `move_right`, `move_up`, `move_down`, `fire_primary`, `fire_secondary`) with `enemy_count = 7`.

### Playstyle Profiles
- **Beginner**: `18` ticks (`300ms`) visual reaction lag, `±18px` aim jitter, `24%` misread dodge rate, `135px` threat awareness horizon, `5%` secondary (`E`) usage.
- **Standard (Average Player)**: `11` ticks (`183ms`) reaction lag, `±8px` aim jitter, `9%` mistake rate, `220px` awareness horizon, `35%` secondary (`E`) usage.
- **Expert**: `5` ticks (`83ms`) reaction lag, `±3px` aim jitter, `2%` mistake rate, `340px` awareness horizon with velocity estimation, `75%` secondary (`E`) bomb interception & priority targeting.

---

## 1. Baseline Playtests (Unmodified `a78b4a8`, `seed=1001`)

| Playstyle | Sessions | Wins | Losses | Win Rate | Avg Dur | Avg 1st Dmg | Avg Death | Avg Elim | Avg Dmg | Avg Shield Hits | Hit Rate | Avg Frame Cost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Beginner** | 5 | 0 | 5 | **0.0%** | `6.70s` | `2.63s` | `6.70s` | `0.80` | `4.00` | `3.00` | `1.7% (4/234)` | `3181.3 µs` |
| **Standard** | 10 | 0 | 10 | **0.0%** | `7.31s` | `2.80s` | `7.31s` | `1.10` | `4.00` | `3.00` | `2.4% (11/454)` | `3182.9 µs` |
| **Expert** | 5 | 0 | 5 | **0.0%** | `11.08s` | `3.83s` | `11.08s` | `1.20` | `4.00` | `3.00` | `2.2% (6/275)` | `3537.3 µs` |

- **Most common causes of failure (Baseline)**:
  - Beginner: `Pip (Hunter)` (2), `Sarge (Aggressive)` (2), `Spud (Stalker)` (1)
  - Standard: `Vex (Aggressive)` (2), `Dr. Uli (Stalker)` (2), `Zero (Sniper)` (2), `Blorp (Chaotic)` (1), `Glip (Stalker)` (1), `Fuzzy (Berserker)` (1), `Echo (Stalker)` (1)
  - Expert: `Dr. Uli (Stalker)` (2), `Vex (Aggressive)` (1), `Unit 01 (Chaotic)` (1), `Qwo (Sniper)` (1)
- **Disproportionate difficulty**: Instantaneous 60Hz enemy evasion across all profiles dropped player accuracy to `1.7%–2.4%`, while unthrottled 7-enemy opening fire at `600–780 px/s` stripped all shields in `<11.1s`.
- **Performance issue identified**: `BattleHUD._rebuild_cards()` allocated/freed ~56 Control nodes 60 times/sec (`3.18–3.54 ms/frame` headless).

---

## 2. Final Rebalanced Playtests (100 Sessions Across All Presets)

### Relaxed (`difficulty_relaxed.tres`, `seed=5000..`)
| Playstyle | Sessions | Wins | Losses | Win Rate | Avg Dur | Avg 1st Dmg | Avg Death | Avg Elim | Avg Dmg | Avg Shield Hits | Hit Rate | Avg Frame Cost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Beginner** | 20 | 17 | 3 | **85.0%** | `50.70s` | `17.47s` | `115.92s` | `6.85` | `1.95` | `1.55` | `4.3% (137/3189)` | `927.3 µs` |
| **Standard** | 5 | 4 | 1 | **80.0%** | `24.77s` | `9.43s` | `65.25s` | `6.80` | `1.40` | `1.20` | `7.1% (34/476)` | `901.9 µs` |
| **Expert** | 5 | 5 | 0 | **100.0%** | `12.48s` | `7.88s` | `-` | `7.00` | `0.40` | `0.40` | `9.6% (35/366)` | `1006.8 µs` |

- Failure causes: `Zorglu (Defensive)` (2 Beginner), `Tink (Defensive)` (1 Beginner), `Momo (Defensive)` (1 Standard).

### Standard — Default (`difficulty_standard.tres`, `seed=6000..`)
| Playstyle | Sessions | Wins | Losses | Win Rate | Avg Dur | Avg 1st Dmg | Avg Death | Avg Elim | Avg Dmg | Avg Shield Hits | Hit Rate | Avg Frame Cost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Beginner** | 10 | 5 | 5 | **50.0%** | `37.65s` | `11.64s` | `44.47s` | `6.10` | `2.60` | `2.10` | `5.7% (61/1075)` | `819.4 µs` |
| **Standard** | 20 | 15 | 5 | **75.0%** | `26.64s` | `9.10s` | `32.73s` | `6.65` | `2.25` | `2.00` | `6.9% (133/1925)` | `844.4 µs` |
| **Expert** | 10 | 10 | 0 | **100.0%** | `14.95s` | `11.74s` | `-` | `7.00` | `0.80` | `0.80` | `9.0% (70/776)` | `827.4 µs` |

- Failure causes:
  - Beginner: `Tink (Defensive)` (1), `Xylar (Defensive)` (1), `Momo (Defensive)` (1), `Dr. Uli (Stalker)` (1), `Bolt (Hunter)` (1).
  - Standard (20 sessions): `Xylar (Defensive)` (2), `Zorglu (Defensive)` (1), `Tink (Defensive)` (1), `Fuzzy (Berserker)` (1).

### Intense (`difficulty_intense.tres`, `seed=7000..`)
| Playstyle | Sessions | Wins | Losses | Win Rate | Avg Dur | Avg 1st Dmg | Avg Death | Avg Elim | Avg Dmg | Avg Shield Hits | Hit Rate | Avg Frame Cost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Beginner** | 10 | 2 | 8 | **20.0%** | `25.42s` | `6.86s` | `27.23s` | `5.10` | `3.40` | `2.60` | `6.4% (51/801)` | `839.8 µs` |
| **Standard** | 10 | 4 | 6 | **40.0%** | `18.71s` | `4.24s` | `19.14s` | `4.80` | `3.30` | `2.70` | `7.2% (48/668)` | `857.3 µs` |
| **Expert** | 10 | 6 | 4 | **60.0%** | `15.53s` | `4.18s` | `17.90s` | `6.40` | `2.50` | `2.10` | `9.1% (64/707)` | `855.7 µs` |

- Failure causes:
  - Beginner: `Zorglu (Defensive)` (2), `Gus (Berserker)` (2), `Xylar (Defensive)` (1), `Jinx (Chaotic)` (1), `Tink (Defensive)` (1), `Momo (Defensive)` (1).
  - Standard: `Gus (Berserker)` (2), `Fuzzy (Berserker)` (1), `Xylar (Defensive)` (1), `Jinx (Chaotic)` (1), `Tink (Defensive)` (1).
  - Expert: `Gus (Berserker)` (1), `Fuzzy (Berserker)` (1), `Momo (Defensive)` (1), `Rox (Stalker)` (1).

---

## 3. Target Verification Summary

| Difficulty | Target | Measured Result | Status |
|---|---|---|---|
| **Relaxed** | Beginner `~70–85%` completion | `85.0%` (`17/20` Beginner; `80.0%` Standard; `100%` Expert) | **Met** |
| **Standard** | Average/Standard `~60–75%` across `>=20` runs | `75.0%` (`15/20` Standard; `50.0%` Beginner; `100%` Expert) | **Met** |
| **Intense** | Beginner struggles; Expert has realistic chance | `20.0%` Beginner, `40.0%` Standard, `60.0%` Expert | **Met** |
