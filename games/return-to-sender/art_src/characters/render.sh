#!/usr/bin/env bash
# Render characters from WSL:  ./render.sh stamp howie ...   (add --quick for 128 px previews into builds/)
# With no names, renders every character script.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
B="$REPO/tools/.blender/$(tr -d '\r\n' < "$REPO/tools/blender-version.txt")/blender.exe"
QUICK=""; NAMES=()
for a in "$@"; do [ "$a" = "--quick" ] && QUICK="--quick --out $(wslpath -w "$REPO/builds/charquick")" || NAMES+=("$a"); done
[ ${#NAMES[@]} -eq 0 ] && NAMES=($(cd "$HERE" && ls *.py | grep -v '^rig.py$' | sed 's/\.py$//'))
for n in "${NAMES[@]}"; do
  (cd /mnt/c && "$B" -b --factory-startup -P "$(wslpath -w "$HERE/$n.py")" -- $QUICK 2>&1 | tr -d '\r' \
     | grep -E "RENDERED|Error|Traceback|line [0-9]+|Exception" || true)
done
