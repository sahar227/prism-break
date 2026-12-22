#!/bin/sh
timeout 30 ${GODOT:-/d/Programs/Godot/Godot_v4.8-stable_win64_console.exe} --headless --path . res://tools/compile.tscn 2>&1 | grep -A1 -E "Parse Error|Compile Error|SCRIPT ERROR" | grep -v '^--' | paste - - | grep -v "depended" | awk '!s[$0]++'
