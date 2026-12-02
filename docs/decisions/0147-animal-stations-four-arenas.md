# 0147: Four arenas, so several wave fights play at once

Date: 2026-12-02. Status: accepted (SHANNON). Task: STATION-228.

## Context

A lobby holds 12 players (decision 0138) who fight waves alone or in squads of up to three (decision 0108), but there
was one battlefield: while one party fought or picked its boon, every other party's wave was refused ("field").
SHANNON's answer on the Workboard: "Four arenas": lobbies of up to 12 players have solo and squad battles in several
arenas at once; a fifth party waits for the first free one and is told roughly how long.

## Decision

- Four battlefields, all built by `Battlefield.build` with the same seeds, so they look the same. The first stays
  behind the Wave Portal (`World.FIELD`, 970 studs north of the hub). The others stand far north, past every ranch
  group's valley (`World.ARENAS`): (-2300, -2600), (2300, -2600) and (0, -3400). Each has its own stand and gate parts,
  tagged as before, with an `Arena` attribute (1 to 4).
- Arenas 2 to 4 have no approach (the road and its pines behind the teams): only the first is reached on foot from
  the hub. They are walled round where the approach would open. Everyone else on them came through the portal.
- `src/shared/ArenaRules.luau` decides which arena a party gets, from when each is free: the one free the longest
  (an empty one before one still showing a finished fight's result, the lowest number on a tie). A run keeps its arena
  for every wave after its first; while the party fights, and for `HOLD_SECONDS` while it picks its boon, no one else
  gets it. A run whose arena was taken after that ends there, as before.
- With all four held, a new run's `wave` is refused `field:<seconds>`, the seconds until the first frees; the HUD
  says "All four arenas are busy: one is free in about 40 seconds" (minutes past 90 seconds) and that waiting in the
  portal joins a party's next wave, which is unchanged.
- The intro's fight and the admin's test fights take a free arena too, and count as busy for the longest a fight can
  last. With none free they are refused "busy", as before.

## Consequences

- Fact: the middles are 2,430 to 4,600 studs apart; the nearest land of another arena is about 1,200 studs from a
  stand, past the streaming radius (1,024), so a fighter's client mostly holds only their own arena.
- Fact: one arena is 4,798 parts (counted under Lune with the build code); arenas 2 to 4 without the approach are
  3,983 each, 16,747 for all four (the hub and ranches not counted).
- Fact: the place streams, so `WaveShow` asks for the arena round each fighter before moving them there, and the
  server does the same before moving them back to the portal.
- Fact: the far arenas get the battlefield's light (`ArenaMood`) anywhere more than 1,500 studs north.
- Assumption: four fights at once run smoothly on one server (four times the fight models and replays at most). Not
  measured: Studio cannot be run from this task.
- Assumption: watching another party's fight on foot is only for arena 1; no one asked for more.

## If rejected

Revert STATION-228: one battlefield, and a second party's wave is refused while the first fights or picks its boon.
