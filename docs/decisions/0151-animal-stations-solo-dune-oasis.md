# 0151: Solo ranches: each player's ranch is a Dune Oasis of its own, and teleporters list every ranch

Date: 2026-12-03. Status: accepted (SHANNON) for the oasis and the teleporter menu; the layout numbers are Claude's
draft. Task: STATION-235. Replaces the ranch groups of decisions 0138 and 0140 and the ranch look of 0142.

## Context

SHANNON asked for single-player ranches isolated in a canyon or dune, with room for everything including the War Camp,
"for load and to allow us to increase the ranches size". Five concepts went on the workboard (`solo_ranch`). SHANNON
then said: "we're gonna go for the solo ranch now, can you make the dune oasis now and implement it, also can you make
the little teleporter allow you to choose each ranch as a teleport option so people can visit each other".

## Decision

- **One ranch a player, far apart.** `LobbyRules.place` gives a joiner the lowest free ranch of 12; there are no groups
  and friends no longer decide the slot. `World.luau` stands the 12 homesteads four a row, three rows south of the hub,
  2,200 studs apart. A ranch's land reaches 1,020 studs round its middle, so ranches never meet and a client at one
  homestead is further than the streaming radius (1,024) from any other.
- **The Dune Oasis** (`src/shared/ValleyMap.luau`, written by `Valley.luau`):
  - a round of sand closed by dunes about 300 studs high, from 680 to 940 studs from the middle;
  - an unseen wall at 700;
  - a lake in the middle, with green and about 20 palms round it;
  - the homestead at the south end, with its green lawn;
  - the teleporter 200 studs south of the homestead, at the end of the road from its gate;
  - the six training grounds round the lake.

  The track and the pool stand just behind the house. Their paths leave the homestead at 62 and 110 degrees, the ways
  Ranch.luau's buildings were measured clear of, so the homestead and the War Camp (decision 0145) are unchanged. The
  gym and the spring are reached from the pool; the guard yard and the library from the track. The den keeps its knoll
  by the homestead (decision 0075), as before. Low sand swells fade out near the homestead and the road. The steep dune
  faces are Sandstone, a deeper gold.
- **Land is written when it is needed.** One oasis takes about 1.1 seconds to write (measured in Studio). Twelve at
  server start would add about 13 seconds. `World.land(i)` writes a ranch's land the first time its owner arrives,
  eight blocks a frame so other players do not stutter. The owner is moved to the ranch when it is done (`toRanch`,
  and the `home` and `visit` actions, wait for it). Only a ranch with an owner is ever visited, so the others are never
  written.
- **Every teleporter opens a Teleport menu.** That means the hub's teleporter and the one at each ranch. The menu lists
  "The hub", "My ranch" and "<name>'s ranch" for everyone else in the server. It scrolls past seven rows, so it fits a
  phone with a full server. Each choice uses an existing action (`travel` "hub", `home`, `visit`), so the server checks
  it as before. A visitor's prompts stay the owner's (decision 0128). The menu is the Travel button's Visit list with
  the hub and the player's own ranch added; the server no longer moves anyone on the prompt itself. The prompt pill now
  shows the travel icon (its tag was misspelt in `HudPrompts`).

## Consequences

- Fact: one oasis's terrain is written in 1.12 seconds in Studio; `ValleyMap`'s maths is 0.36 of that.
- Fact: the specs check:
  - every ground is level and clear of the homestead, the other grounds, the lake's hollow and the dunes;
  - every path is walkable and stays out of the water;
  - the homestead's two paths leave at 62 and 110 degrees;
  - the road and the teleporter's green are level;
  - the dunes close the oasis all round.
- Fact: checked in Studio Play:
  - the player spawns at their ranch, and its terrain is in place;
  - the ranch's teleporter opens "Teleport to…" with the hub and the player's own ranch;
  - `travel` "hub" and `home` move the player.
- Assumption: the visit rows work with several players. They are the same code as the Visit list, but this was not
  run with two clients.
- Assumption: dunes about 300 studs high behind the teleporter read as a closed oasis on a phone. They were seen only
  on a desktop.
- The concept's War Camp fort by the way in, its den in the north dune and its two empty plots were not built. The War
  Camp and the den stay where Ranch.luau has them.
