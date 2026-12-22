#!/bin/sh
# Boot the game headless for a moment and list unique script errors.
GD=${GODOT:-/d/Programs/Godot/Godot_v4.8-stable_win64_console.exe}
timeout ${T:-40} $GD --headless --path . -- "$@" 2>&1 | grep -E "ERROR|Parse|at: |BOT|WARN|gd:" | awk '!s[$0]++' | head -${N:-60}
