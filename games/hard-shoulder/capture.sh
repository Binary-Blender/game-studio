#!/bin/bash
# Real-GPU screenshots of every screen (opens a Godot window briefly), into
# builds/shots/hard-shoulder/. One GPU job at a time (stack/04).
G=/mnt/z/game-studio/tools/.engine/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe
P='Z:\game-studio\games\hard-shoulder'
cd /tmp
timeout 300 "$G" --headless --path "$P" --import < /dev/null > /dev/null 2>&1
flock /tmp/binary-blender-gpu.lock timeout 240 "$G" --path "$P" --resolution 1600x900 --script res://tests/capture.gd < /dev/null 2>&1 | tr -d '\r' | grep -v "^Godot Engine"
