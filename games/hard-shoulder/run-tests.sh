#!/bin/bash
# Runs one of the dev scripts in tests/ (balance, swarm) headless from WSL with the
# studio's pinned Windows Godot. The real tests run with `npm run check`.
# Usage: games/hard-shoulder/run-tests.sh balance 900
G=/mnt/z/game-studio/tools/.engine/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe
P='Z:\game-studio\games\hard-shoulder'
LOG=$(mktemp)
cd /tmp
# < /dev/null: after a script error Godot's debugger waits on stdin and would hang.
timeout 300 "$G" --headless --path "$P" --import < /dev/null > /dev/null 2>&1
timeout "${2:-300}" "$G" --headless --path "$P" --script "res://tests/${1:-swarm}.gd" < /dev/null > "$LOG" 2>&1
echo "exit $?" >> "$LOG"
tr -d '\r' < "$LOG" | grep -v "^Godot Engine"
rm -f "$LOG"
