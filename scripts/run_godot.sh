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
exec godot --path godot "$@"
