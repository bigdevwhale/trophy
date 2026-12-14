#!/bin/sh
# Plays the slice by itself in both orientations and builds contact sheets in build/screens/.
cd "$(dirname "$0")/.."
G="$LOCALAPPDATA/Temp/gemmine-godot-4.5.1/Godot_v4.5.1-stable_win64_console.exe"
TROPHY_NOSAVE=1 "$G" --path . --resolution 1280x720 -s tests/screens.gd 2>&1 | grep -E "ERROR|SCRIPT|CLIP" | awk '!s[$0]++' | head -60
TROPHY_SHOTS=portrait TROPHY_NOSAVE=1 "$G" --path . --resolution 540x1170 -s tests/screens.gd 2>&1 | grep -E "ERROR|SCRIPT|CLIP" | awk '!s[$0]++' | head -60
python tools/sheets.py
