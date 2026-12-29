#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if ! command -v go >/dev/null 2>&1; then
    echo "Error: Go toolchain not found in PATH. Install Go 1.23+ and try again." >&2
    exit 1
fi

if [ ! -f "go.mod" ]; then
    echo "Error: go.mod not found in repository root ($SCRIPT_DIR)." >&2
    exit 1
fi

echo "Building The Invader..."
if go build -o game ./cmd/invaders; then
    echo "Build successful! Run with ./game (or ./game --ai for autonomous mode)"
else
    echo "Build failed." >&2
    exit 1
fi
