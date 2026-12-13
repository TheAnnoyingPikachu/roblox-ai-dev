# 0173: Animal Stations: Perfect streaks, a choice between levels, held presses, and a hatch that stays hidden

Date: 2026-12-13. Status: accepted (the owner voted for each on the workboard). Numbers are a first guess.
Task: STATION-302.

- **Weaker free move.** A move's damage by weight is 1.8 / 2.8 / 3.5 / 4.7 times the animal's (was
  2.2 / 2.8 / 3.4 / 4.6), so the free move is worth less next to the costed ones. Bot runs with common animals 15
  levels under the mark cleared regions 8, 9 and 10 in 18, 20 and 16 runs of 20.
- **Perfect streak.** Every third Perfect press in a row gives back 1 stamina, up to the pool. Attack presses and
  dodges by hand count. A new level starts the count again.
- **Guard throws it back.** A Perfect block by a guarding animal hits back twice as hard.
- **Between levels.** Instead of one or two cards: heal every animal 40% of its health (the fallen too), or start
  the next level with a full stamina pool.
- **Held presses.** A card's power press may be a hold: press, then let go on the mark. The server judges the
  release.
- **The pen waits for the reel.** A hatched animal stays out of the pen until the client says the reel has landed
  (`seen`), or 30 seconds. Only a starter egg puts a hatch straight on the team, so this is what gave it away.
