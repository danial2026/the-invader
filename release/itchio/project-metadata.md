# The Invader — itch.io Project Metadata

Use these values when configuring the itch.io creator dashboard (**Edit Project**). Items marked `[Awaiting Owner Decision]` should be set manually before publishing.

| Field | Value |
|---|---|
| **Title** | `The Invader` |
| **Suggested Project URL Slug** | `the-invader` |
| **Short Description (Tagline)** | `Tactical Matrix-inspired Space Invaders with 7 AI profiles, dual weapons, predictive evasion, and enemy biographies.` |
| **Classification** | `Games` |
| **Kind of Project** | `Downloadable` |
| **Release Status** | `Released` (`v1.0.0`) |
| **Pricing** | `[Awaiting Owner Decision]` *(Free / Pay-What-You-Want / Paid)* |
| **Developer / Publisher Display Name** | `[Awaiting Owner Decision]` |
| **Suggested Retail Release Date** | `[Awaiting Owner Decision]` |
| **Genre** | `Shooter` |
| **Tags (10 max)** | `space-invaders`, `tactical`, `pixel-art`, `retro`, `arcade`, `shoot-em-up`, `2d`, `ai`, `singleplayer`, `terminal-aesthetic` |
| **Input Methods** | `Keyboard` |
| **Accessibility / Gameplay Notes** | Adjustable real-time difficulty (`Relaxed` / `Standard` / `Intense`), optional Autonomous Pilot mode (`--ai` / `M`), paused mid-run switching |
| **Languages** | `English` |
| **Multiplayer** | `No` (Single-player + Autonomous Pilot demo mode) |
| **Version** | `1.0.0` |

---

## Media Asset Paths

- **Cover Image (`630 × 500`, aspect ratio `315:250`)**: `release/branding/the-invader-cover.png`
- **Square App Icon (`512 × 512`)**: `release/branding/the-invader-icon.png`
- **Screenshots (`1100 × 600` native viewport, 5 total)**:
  1. `release/screenshots/01-main-menu.png` — Title screen, controls overview, difficulty & mode toggles
  2. `release/screenshots/02-gameplay.png` — Split-pane tactical arena, wave progression, and live biographical HUD
  3. `release/screenshots/03-enemy-behaviors.png` — Multiple enemy profiles and amber attack telegraph reticle
  4. `release/screenshots/04-combat-and-shields.png` — Dual weapons (`Q`/`E`), enemy bombs, explosion burst, and shield ring feedback
  5. `release/screenshots/05-game-over-summary.png` — Completed Victory summary with verified stats and narrative epitaph

---

## Platform Downloads & Recommended itch.io Checkboxes

| Archive File | itch.io OS Flags to Check | Size | Notes |
|---|---|---|---|
| `release/packages/The-Invader-Windows-x86_64.zip` | `Windows` | `36 MB` | Contains `The-Invader.exe` + `The-Invader.pck` + `README-Windows.txt` |
| `release/packages/The-Invader-macOS-Universal.zip` | `macOS` | `58 MB` | Contains Universal `The Invader.app` (`arm64` + `x86_64`) + `README-macOS.txt` |
| `release/packages/The-Invader-Linux-x86_64.zip` | `Linux` | `27 MB` | Contains `The-Invader.x86_64` + `The-Invader.pck` + `the-invader.desktop` + `the-invader-icon.png` + `README-Linux.txt` |

---

## itch.io Quality Guideline Checklist
- [x] Real `630 × 500` (`315:250`) cover image provided (not default placeholder)
- [x] Five clean gameplay screenshots captured directly from unmodified production scenes
- [x] Descriptions and tags strictly reflect implemented features (`English` only, accurate controls and genres, no fabricated claims)
- [x] Accurate OS labels aligned strictly with exported desktop packages (no Web/Android claims)
- [x] Release notes provided in [`release/itchio/CHANGELOG.md`](CHANGELOG.md)
