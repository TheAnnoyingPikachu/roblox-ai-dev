# 0156: A server holds 9 players, each with a ranch of their own

Date: 2026-12-03. Status: accepted (SHANNON) for the count; the 3×3 layout is Claude's. Task: STATION-245. Amends decision
0151 (twelve ranches) and the Max Players of decision 0138.

## Context

Decision 0151 gave each server 12 players and 12 solo Dune Oasis ranches, four a row and three rows south of the hub.
SHANNON then said: "servers will be 9 individual ranches".

## Decision

- `LobbyRules.PLAYERS` is 9, so `World.RANCHES` is 9 too: a joiner gets the lowest free ranch of 9. Max Players must be
  set to 9 in Game Settings when the game is published (a place file cannot carry it).
- `World.luau` stands the 9 homesteads three a row, three rows south of the hub, still 2,200 studs apart: x = -2,200,
  0 and 2,200, z = 1,800, 4,000 and 6,200. The middle column is straight south of the hub.
- Nothing else changes: the oasis, land written when its first owner arrives, and the Teleport menu (it lists everyone
  else in the server).

## Facts and assumptions

- Fact (Studio, 2026-12-03): the server stood 9 ranches at those places, and a joiner got ranch 1 and spawned at its
  gate. Ranch 2's land was written in 1.8 seconds. Along x = 0 the hub's ground ends at z = 750 and ranch 2's sand
  begins at about z = 1,200, with nothing between them. That is the same kind of gap the old layout left beside the hub.
- Fact: a homestead is still 1,800 studs or more from the hub's middle and 2,200 from any other, beyond the streaming
  radius (1,024).
- Assumption: the Breach (decision 0148) needs no change. Its boss's health is set by who joins, and its spec now
  checks a full lobby of 9.

## Not yet

Setting Max Players to 9 at publish (SHANNON).
