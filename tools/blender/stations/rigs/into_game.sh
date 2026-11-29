#!/bin/bash
# After export_game.py: copies the built assets, paints the rainbow coats, measures the rig data and regenerates the
# asset module. into_game.sh <repo> <asset>...
set -e
R="$1"; shift; P="$(cd "$(dirname "$0")" && pwd)"; B="/c/Program Files/Blender Foundation/Blender 5.2/blender.exe"
export PATH="$PATH:/c/Users/pikachud/AppData/Local/Microsoft/WinGet/Packages/astral-sh.uv_Microsoft.Winget.Source_8wekyb3d8bbwe"
W=$(cygpath -m "$R"); T=$(cygpath -m "$P/../rigtmp")
uv run -q --with pillow python "$W/tools/blender/stations/export_assets.py" "$@" | tail -n "$#"
"$B" --background --factory-startup --python "$W/tools/blender/stations/rainbow.py" -- "$@" 2>&1 | grep -E "^\[rainbow\]|rror|Trace"
uv run -q --with pillow python "$W/tools/blender/stations/export_assets.py" --rainbow "$@" | tail -n "$#"
rm -rf "$P/../rigtmp"; mkdir -p "$P/../rigtmp/src/shared"
"$B" --background --factory-startup --python "$W/tools/blender/stations/moves/rigdata.py" -- "$T" "$W" "$@" 2>&1 | grep -E "^RIG|^DONE|rror|Trace"
python "$P/splice_rig.py" "$W" "$T"
(cd "$R" && stylua src/shared/AnimalRig.luau)  # (CI checks its format: a long row of numbers must be wrapped)
(cd "$R" && node tools/blender/write-assets-module.mjs stations | tail -1)
