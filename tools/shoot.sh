#!/bin/sh
# tools/shoot.sh DEPTH EVERY LIMIT OUTDIR : windowed bot run that saves screenshots
GD=${GODOT:-/d/Programs/Godot/Godot_v4.8-stable_win64_console.exe}; mkdir -p "$4"
timeout 58 $GD --path . --resolution 1600x900 --audio-driver Dummy -- --bot ${GOD---god} --depth=$1 --until=${UNTIL:-$1} --hero=${HERO:-0} ${ROOM:+--room=$ROOM} --speed=${SP:-1} --limit=$3 --snap="$4" --every=$2 2>&1 | grep -E "ERROR|BOT|at: " | grep -vE "resources still|cleanup|clear \(" | awk '!s[$0]++' | head -20
