#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

if ! command -v godot >/dev/null 2>&1; then
    echo "Error: godot binary not found in PATH." >&2
    exit 1
fi

"$SCRIPT_DIR/sync_assets.sh" >/dev/null

# Ensure Godot user data/cache path is writable even under restricted sandboxes.
if [ ! -w "${HOME}/Library/Application Support" ] 2>/dev/null && [ ! -w "${HOME}/.local/share" ] 2>/dev/null; then
    export HOME="/tmp/godot_home"
    mkdir -p "$HOME"
fi

godot --headless --path godot --import --quit >/dev/null 2>&1 || true
exec godot --headless --path godot -s tests/test_runner.gd
