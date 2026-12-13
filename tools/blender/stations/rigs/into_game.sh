#!/bin/bash
# After export_game.py: copies the built assets, paints the coats, measures the rig data and regenerates the
# asset module. into_game.sh <repo> <asset>...   (BLENDER=<path> for a Blender somewhere else)
set -eo pipefail
R="$1"; shift; P="$(cd "$(dirname "$0")" && pwd)"; B="/c/Program Files/Blender Foundation/Blender 5.2/blender.exe"
B="${BLENDER:-$B}"
for a in "$@"; do  # (coats.py would repaint from the repo's old model if export_game.py had not run)
  [ -f "$R/build/blender/stations/$a.fbx" ] || { echo "no build/blender/stations/$a.fbx: run export_game.py first" >&2; exit 2; }
done
export PATH="$PATH:$HOME/AppData/Local/Microsoft/WinGet/Packages/astral-sh.uv_Microsoft.Winget.Source_8wekyb3d8bbwe"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT; W=$(cygpath -m "$R"); T=$(cygpath -m "$TMP")
uv run -q --with pillow python "$W/tools/blender/stations/export_assets.py" "$@" | tail -n "$#"
"$B" --background --factory-startup --python-exit-code 1 --python "$W/tools/blender/stations/coats.py" -- "$@" 2>&1 | grep -E "^\[coats\]|Trace"
mkdir -p "$TMP/src/shared"
"$B" --background --factory-startup --python-exit-code 1 --python "$W/tools/blender/stations/moves/rigdata.py" -- "$T" "$W" "$@" 2>&1 | grep -E "^RIG|^DONE|rror|Trace"
python "$P/splice_rig.py" "$W" "$T"
(cd "$R" && PATH="$PATH:$HOME/.rokit/bin" stylua src/shared/AnimalRig.luau)  # (CI checks its format: a long row of numbers must be wrapped)
(cd "$R" && node tools/blender/write-assets-module.mjs stations | tail -1)
