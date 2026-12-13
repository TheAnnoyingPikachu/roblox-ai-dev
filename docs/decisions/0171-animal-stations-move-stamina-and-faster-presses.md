# 0171: Animal Stations: moves cost stamina, and faster presses

Date: 2026-12-13. Status: accepted (the owner asked for stamina costs, tradeoffs and faster presses, was shown the table
below, and said to do what would make it better). Numbers are a first guess: change any of them. Task: STATION-300.

## Moves

Each animal's four moves cost 0, 1, 2 and 4 stamina (the Titan's too). The stamina is the team's, shared with cards.

| Cost | Attack | Defence | Utility |
| - | - | - | - |
| 0 | Swipe | Shove | Peck: +1 stamina if no press misses |
| 1 | Pounce | Ram: takes a quarter less that turn | Hex Bolt: the team hits that foe 25% harder that turn |
| 2 | Maul: +50% on a foe under half health | Bulwark Slam: the Legion's hits come to it | Mend: heals the most hurt |
| 4 | Savage Rush: it takes half as much again that turn | Quake: every foe | Storm: every foe |

- The pool is 8 plus 1 for each 100 of the team's Stamina stat, 14 at most. Guard gives back 2 plus 1 for each 250, 5 at
  most. Each turn still brings in 2 to 4 (decision 0168, ECO-12). A scripted battle starts full.
- Damage is the animal's times 2.2, 2.8, 3.4 and 4.6 by the move's presses, so the free move still clears early foes.
  Without that, costing moves cut the team's damage to a third and region 1 could not be won.

## Presses

- A Tap's mark comes after 0.65 s (was 0.9), a Stop's after 0.8 s (was 1.1). The timing windows are the same.
- The pause between rings is 0.05 s and a grade shows for 0.15 s (both halved). A card's banner and the dodge volley's
  read are about half as long.
- The next three presses show to the right of the ring, on the dodge queue's widget.
- A press's time is believed at most 0.36 s before it arrives (was 0.45): more would reach back past a faster ring's Good
  window. A player whose round trip is over 420 ms is judged a little later than they pressed.

## Screen

Each move's tile shows its cost and what else it does, and greys out when the team cannot pay. The plan's moves and cards
both come off the stamina shown.

## Not done

Perfect-streak bonus, hold-and-release presses, a perfect block that reflects damage: offered for later, not asked for.
