# The Invader — Final Release Report (`v1.0.0`)

**Final Release Status:** **READY FOR ITCH.IO UPLOAD**

---

## 1. Final Project Structure

```text
the-invader/
├── godot/
│   ├── project.godot                     # Release config (v1.0.0, icons, ETC2/ASTC, GL Compatibility)
│   ├── export_presets.cfg                # macOS Universal, Windows x86_64, Linux x86_64 release presets
│   ├── assets/
│   │   ├── branding/
│   │   │   ├── the-invader-icon.png      # Official 512x512 master pixel icon
│   │   │   ├── the-invader-icon.icns     # Apple ICNS multi-size bundle (16@2x..512@2x)
│   │   │   └── the-invader-icon.ico      # Windows ICO multi-size asset (16..256)
│   │   ├── data/aliens.json              # 22 enemy biographies & relationships
│   │   └── imgs/{bg,sprites}.png         # Game visuals
│   ├── resources/game_settings/          # difficulty_{relaxed,standard,intense}.tres
│   ├── scenes/                           # 8 production scenes
│   ├── scripts/                          # core, ai, entities, ui, main.gd
│   ├── playtest/                         # Excluded from exports via export_presets.cfg
│   └── tests/                            # Excluded from exports; 5 automated suites
├── release/
│   ├── branding/
│   │   ├── the-invader-cover.png         # 630x500 itch.io cover image
│   │   └── the-invader-icon.png          # 512x512 store icon
│   ├── screenshots/
│   │   ├── 01-main-menu.png
│   │   ├── 02-gameplay.png
│   │   ├── 03-enemy-behaviors.png
│   │   ├── 04-combat-and-shields.png
│   │   └── 05-game-over-summary.png
│   ├── builds/                           # Local unpacked exports (.gitignore'd binaries)
│   ├── packages/                         # Final uploadable .zip archives (.gitignore'd binaries)
│   ├── itchio/
│   │   ├── project-description.md
│   │   ├── project-metadata.md
│   │   └── CHANGELOG.md
│   └── FINAL_RELEASE_REPORT.md
├── docs/
│   ├── migration/
│   └── qa/
├── screenshots/godot/
├── scripts/
├── AI_EXPLAINED.md
└── README.md
```

---

## 2. Icon Integration Results
- **Generated Master Artwork**: Borderless minimal retro pixel-art emblem (`32×32` native pixel grid upscaled `16×` integer nearest-neighbor) saved as lossless 512×512 RGBA PNG at [`godot/assets/branding/the-invader-icon.png`](../godot/assets/branding/the-invader-icon.png) (`2.0 KB`), using exact game palette colors (`#000501` backdrop, `#ED2024` red alien, `#00FF00` laser, `#FFFFFF` cannon, `#00FFFF` shield bar) verified crisp down to `16×16` and `32×32`.
- **Platform Variants**:
  - macOS bundle icon: `godot/assets/branding/the-invader-icon.icns` (`15 KB`, sizes `16@2x` through `512@2x`).
  - Windows native icon: `godot/assets/branding/the-invader-icon.ico` (`8.6 KB`, `16, 24, 32, 48, 64, 128, 256`).
- **Integration Verification**:
  - [`godot/project.godot`](../godot/project.godot) configures `config/version="1.0.0"`, `config/icon`, `config/macos_native_icon`, and `config/windows_native_icon`.
  - macOS `.app` (`The Invader.app/Contents/Info.plist` + `Contents/Resources/icon.icns`) contains byte-identical `the-invader-icon.icns`.
  - Windows `The-Invader.exe` PE resources embed the custom `.ico` payload and `"The Invader"` UTF-16LE product metadata (verified by binary inspection of `The-Invader.exe`).
  - Linux package includes `the-invader-icon.png` and `the-invader.desktop` (`Icon=the-invader`).

---

## 3. Cover Image Location
- **Path**: [`release/branding/the-invader-cover.png`](branding/the-invader-cover.png)
- **Dimensions & Format**: `630 × 500` pixels (`315:250` itch.io ratio, integer `2×` nearest-neighbor upscale from a crisp `315×250` retro pixel canvas), PNG (`7.6 KB`), built from quantized Matrix-tinted `bg.png`, unmodified `sprites.png` aliens/bombs/cannon, corner lock ticks, pixel shield arc, and custom bitmap **THE INVADER** typography.

---

## 4. Screenshot Locations
All five `1100 × 600` screenshots captured directly from unmodified `Main.tscn` GPU frames with zero editor/debug/test UI:
1. [`release/screenshots/01-main-menu.png`](screenshots/01-main-menu.png)
2. [`release/screenshots/02-gameplay.png`](screenshots/02-gameplay.png)
3. [`release/screenshots/03-enemy-behaviors.png`](screenshots/03-enemy-behaviors.png)
4. [`release/screenshots/04-combat-and-shields.png`](screenshots/04-combat-and-shields.png)
5. [`release/screenshots/05-game-over-summary.png`](screenshots/05-game-over-summary.png)

---

## 5. Platform Export Results (`Godot 4.7.2.stable`)
Exported from [`godot/export_presets.cfg`](../godot/export_presets.cfg) with `exclude_filter="tests/*,playtest/*,*.import.bak"` and `include_filter="*.json,*.icns,*.ico"`:

| Preset | Target Arch | Export Output | Status | Notes |
|---|---|---|---|---|
| **macOS Universal** | `arm64` + `x86_64` | `release/builds/macos/The Invader.app` | **Succeeded** | Official Godot `4.7.2.stable` `macos.zip` template ships a Universal Mach-O binary covering both Apple Silicon (`arm64`) and Intel (`x86_64`); separate `godot_macos_release.{arm64,x86_64}` single-arch templates do not exist in the official template archive, so Universal replaces split macOS archives cleanly. |
| **Windows x86_64** | `x86_64` | `release/builds/windows/The-Invader.exe` + `.pck` | **Succeeded** | `PE32+ executable (GUI) x86-64`, custom `.ico` and metadata verified embedded. |
| **Linux x86_64** | `x86_64` | `release/builds/linux/The-Invader.x86_64` + `.pck` | **Succeeded** | `ELF 64-bit LSB executable, x86-64`, `0755` executable bit preserved in zip. |

---

## 6. Archive Sizes & Checksums
| Archive (`release/packages/`) | Size | SHA-256 |
|---|---|---|
| `The-Invader-macOS-Universal.zip` | `58 MB` | `02ba379e0edb8cb75efa51300019b38776265015538e4a12f163f83fb97b7394` |
| `The-Invader-Windows-x86_64.zip` | `36 MB` | `e6d5c68820429a8ec86eadca394066e4f6690f24dc4f2bcf925c7a3d5a4c655c` |
| `The-Invader-Linux-x86_64.zip` | `27 MB` | `8235176ad5a8267252f4f24e8bfccd0b81c5f74609597e55ae862ecf2fb4d13e` |

---

## 7. Archive Verification Results (Clean-Room `/tmp/invader_cleanroom`)
All three archives were extracted into isolated directories completely outside the workspace (`HOME=/tmp/invader_home`):
- **macOS Universal (`The Invader.app`)**:
  - `codesign -vvv`: valid ad-hoc signature, `Satisfies its Designated Requirement`, `Sealed Resources` intact.
  - `lipo -info`: `x86_64 arm64`.
  - Direct executable launch outside workspace: ran cleanly for `2.5s` under both **Apple Silicon native (`arch -arm64`)** and **Intel Rosetta 2 (`arch -x86_64`)** (`-- --ai`) and shut down cleanly on `SIGTERM`.
- **Standalone PCK Verification (all 3 packages via `--main-pack`)**:
  - Executed `CLEANROOM_PASS version=1.0.0 bios=22 dev_excluded=true` against extracted `The Invader.pck`, `The-Invader.pck` (Windows), and `The-Invader.pck` (Linux).
  - Verified inside each `.pck`: `Main.tscn` startup, `version="1.0.0"`, branding icon load, `22` `aliens.json` records load, `sprites.png` (`40×80`) and `bg.png` (`1100×600`) load cleanly via `res://`, zero leaked `tests/` or `playtest/` files, `1/2` difficulty switching, menu -> setup -> loading -> battle flow, `W/A/S/D` + `Q/E` dual weapons, `P` pause/resume freeze, full `AutoPilot` battle completion with Game Over narrative summary, and `R` replay reset.
- **Native Windows / Linux Binary Execution**: Not directly executed (macOS ARM64 host only); binary formats (`PE32+`, `ELF64`), archive completeness, Linux `+x` mode, and extracted `.pck` contents are verified.

---

## 8. Gameplay Regression Results
Executed `HOME=/tmp/godot_home ./scripts/test_godot.sh` after all final code/test edits:
- `[PASS] test_bio_loader`
- `[PASS] test_ai_system`
- `[PASS] test_combat_and_narratives`
- `[PASS] test_scene_flow`
- `[PASS] test_difficulty_and_pacing` (including release version `1.0.0`, icon asset resolution, and `22`-record `res://` loading)
- `[PASS] test_memory_and_lifecycle` (zero-orphan restarts, 200x AI toggle stability, extended memory/log bounds, Projectile vs Dictionary parity)
- **Total**: **`6/6` test suites passed (`1884` assertions, `0` failures)**.

---

## 9. Final Difficulty Test Results (`100` Post-Rebalance Playtest Sessions)
Verified in [`docs/qa/playtest-results.md`](../docs/qa/playtest-results.md) using the separate delayed-perception `PlayerAgent` driving `Main.tscn`:
- **Relaxed (`difficulty_relaxed.tres`)**: Beginner **85.0%** (`17/20`), Standard **80.0%** (`4/5`), Expert **100.0%** (`5/5`).
- **Standard — Default (`difficulty_standard.tres`)**: Beginner **50.0%** (`5/10`), Standard **75.0%** (`15/20`), Expert **100.0%** (`10/10`).
- **Intense (`difficulty_intense.tres`)**: Beginner **20.0%** (`2/10`), Standard **40.0%** (`4/10`), Expert **60.0%** (`6/10`).

---

## 10. Remaining Limitations
- **No Audio SFX**: `v1.0.0` relies exclusively on visual feedback (telegraph reticles, shield rings, hit flash, wireframe explosions); combat sound effects/music remain unimplemented.
- **Ad-Hoc / Unsigned Binaries**: Downloads do not carry paid Apple Developer notarization or Windows Authenticode signatures, so first-run Gatekeeper / SmartScreen instructions are included in `README-*.txt`.
- **Host-Scoped OS Execution**: Windows `.exe` and Linux `.x86_64` executables were exported cleanly and verified via clean-room `.pck` execution on macOS, but have not yet been booted natively on physical Windows or Linux hardware.

---

## 11. itch.io Upload Instructions
1. Open the itch.io **Create new project** page and fill fields using [`release/itchio/project-metadata.md`](itchio/project-metadata.md).
2. Copy the formatted store body from [`release/itchio/project-description.md`](itchio/project-description.md).
3. Upload Cover Image: `release/branding/the-invader-cover.png`.
4. Upload all 5 Screenshots from `release/screenshots/` in numerical order (`01` through `05`).
5. Upload the 3 download archives from `release/packages/` and check matching OS flags:
   - `The-Invader-Windows-x86_64.zip` -> **Windows**
   - `The-Invader-macOS-Universal.zip` -> **macOS**
   - `The-Invader-Linux-x86_64.zip` -> **Linux**
6. Choose pricing & developer/publisher identity (`[Awaiting Owner Decision]`), preview the draft page, and set visibility to **Public** when ready.

---

## 12. Exact Locations of All Release Artifacts
- **Icons**: `godot/assets/branding/the-invader-icon.{png,icns,ico}` and `release/branding/the-invader-icon.png`
- **Cover Image**: `release/branding/the-invader-cover.png`
- **Screenshots**: `release/screenshots/{01-main-menu,02-gameplay,03-enemy-behaviors,04-combat-and-shields,05-game-over-summary}.png`
- **Export Configuration**: `godot/export_presets.cfg`
- **Distributable Packages**:
  - `release/packages/The-Invader-macOS-Universal.zip`
  - `release/packages/The-Invader-Windows-x86_64.zip`
  - `release/packages/The-Invader-Linux-x86_64.zip`
- **itch.io Store Docs**: `release/itchio/{project-description.md,project-metadata.md,CHANGELOG.md}`
