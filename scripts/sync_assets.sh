#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

mkdir -p godot/assets/data godot/assets/imgs

cp data/aliens.json godot/assets/data/aliens.json
cp imgs/bg.png godot/assets/imgs/bg.png
cp imgs/sprites.png godot/assets/imgs/sprites.png

echo "Synced data/ and imgs/ into godot/assets/"
