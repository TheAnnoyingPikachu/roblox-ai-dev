# 0203: Animal Stations: barn roaming and posed animation, in a test build only

Status: proposed. SHANNON has not approved these for the public game. Task: ANIMATION-002.

## Changes proposed
1. The pen no longer holds the team. Up to five (plus one per habitat tier) animals that are not on the
   team and not training roam the barn, rotating every two minutes (`src/stations/BarnLife.luau`). This
   would replace the team pen of decisions 0037 and 0080. The Titan still sleeps in its den.
2. Obtainable animals are posed at run time (`CreatureMotion`, `WildMotion`, `BarnPose`) on top of or in
   place of the baked clips of decision 0133.
3. New elephant attacks, and a preview map and scenery (`src/stations-preview`).

## Where it runs
`src/stations-preview/Preview.luau` is true in Studio files and test games and false in the public universe.
All of the above is behind it, so merging to `main` changes nothing a public player sees. Studio opened on
the public place also shows the public behaviour. Going live means SHANNON approves and the switch is removed.

## Left out
The Blender and Studio art files of PR 210 (about 3.7 GB) are not in this branch.
