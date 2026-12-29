# Behavioral Architecture & Tactical Logic

> *"Every purpose is established by counsel: and with good advice make war."* — **Proverbs 20:18**

This document details the deterministic logic systems implemented within **The Invader**, covering the **Automated Pilot (`ai.Bot`)** and the **Entity Tactical Logic (`ai.EnemyAI`)**.

---

## The Automated Pilot (`ai.Bot`)

The Automated Pilot operates via a deterministic priority pipeline in `internal/ai/ai.go`:

1. **Trajectory Threat Mitigation**: Scans active enemy projectiles (`VX`, `VY`, and position) within the forward impact horizon, prioritizing the bomb with the smallest positive time-to-impact. Evades laterally away from the predicted impact line while respecting playfield walls (`chooseHorizontalEvasion`), and avoids diving enemies close to the player lane.
2. **Defensive Baseline & Target Selection**: Maintains a safe baseline near the bottom combat boundary and selects living enemies using a combined horizontal-proximity and vertical-threat score.
3. **Dual-Weapon Firing Discipline**: Uses independent shot-gap timers (`minShotGap` for primary lasers, `secondaryShotGap` for disruptor bolts), firing secondary bolts to intercept bombs directly overhead or primary lasers when aligned with an active target.

---

## Entity Behavioral Profiles (`ai.EnemyAI`)

Tactical variety is achieved by mapping biographical trait strings (`mapPersonality` in `internal/game/helper.go`) into seven specialized behavioral profiles, ensuring all profiles appear across the 22 entities in `data/aliens.json`.

### Logic Mapping
- **Aggressive** (`aggressive`, `combatant`, `hostile`, `fighter`, `rookie`, `sergeant`)
- **Defensive** (`defensive`, `anxious`, `cautious`, `shy`, `reluctant`, `pacifist`, `tech support`)
- **Chaotic** (`chaotic`, `unpredictable`, `crazy`, `wild`, `sleep`, `cursed`, `glitch`)
- **Hunter** (`hunter`, `tracker`, `rival`, `speedster`, `small`)
- **Stalker** (`stalker`, `observer`, `quiet`, `mime`, `geologist`, `academic`, `gardener`, `farmer`)
- **Berserker** (`berserker`, `vanguard`, `trucker`, `strong`, `bear`)
- **Sniper** (`sniper`, `precisionist`, `precise`, `calm`, `accountant`, `gazer`, `hipster`, `nihilist`)

### Tactical Frameworks

| Profile | Base Speed | Threat Radius / Lookahead | Tactical Behavior |
|---------|------------|---------------------------|-------------------|
| **Aggressive** | 5 | 6 / 14 | Direct horizontal pursuit with periodic vertical compression toward the player. |
| **Defensive** | 2 | 26 / 32 | Highest trajectory-evasion priority (`3x` burst); maintains horizontal and vertical standoff. |
| **Chaotic** | 4 | 14 / 20 | Randomized directional shifts, vertical oscillations, and erratic evasion hops. |
| **Hunter** | 4 | 12 / 22 | Tracks player X velocity (`CannonVX`) to compute predictive lead-intercept vectors and fires angled bolts. |
| **Stalker** | 1 | 10 / 18 | Slow deliberate approach; pauses horizontally when aligned (`|dx| < 10`) for accurate shots. |
| **Berserker** | 6 | 5 / 12 | High-speed horizontal sweeps with continuous sinusoidal vertical wave and wall-clamped drops. |
| **Sniper** | 2 | 18 / 28 | Locks onto elevated tactical anchor positions (`15%`, `50%`, `85%` width) and fires high-velocity aimed bolts when aligned. |

---

## Core System Mechanics

### Dynamic Trajectory Evasion (`EvaluateThreat`)
For each active player projectile moving toward an enemy (`VY < 0`), `EvaluateThreat` computes time-to-impact `t`, predicts future horizontal position `predX = beamX + beamVX * t`, and checks whether `|predX - enemyCenterX|` enters the profile's `ThreatRadius`. Multiple threats are prioritized by smallest positive `t`, and evasion directions automatically invert when blocked by an arena wall.

### Proximity Deconfliction & Bounds Clamping
Active enemies maintain a minimum 30-pixel separation box in `updateAliens`, with all positions strictly clamped inside the configured playfield bounds (`0 .. GameWidth - width`). Every profile operates at 60Hz with O(N) per-frame arithmetic and zero external model dependencies.
