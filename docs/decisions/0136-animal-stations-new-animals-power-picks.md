# 0136: Twelve new animals, and every animal's power as SHANNON set it

Date: 2026-11-29. Status: accepted (SHANNON). Task: STATION-211.

## Context

The pipeline (decision 0133) made twelve animals the game did not have. SHANNON gave each animal a power range and its
eggs on the Workboard, and on 29 November answered "Go: my picks are final" to "Build your egg and power picks into the
game?". SHANNON's rulings there: an animal in no egg is still to be decided (its model and whether it stays); the
old tortoises make way for the new plain Tortoise with the jungle-shelled, Woodland and Mesa ones as its variants.

## Decision

- Twelve new variants, each on the pipeline's rig with baked clips: Earth Rhino, Hurricane Cheetah, Moon Lion, Odin
  Jackal, Zeus Jackal, Black Hole Meerkat, Dino-Elephant, Woodland Tortoise, Mesa Tortoise, Amber Giraffe, Thunderbird
  Flamingo and Frost Phoenix Flamingo. A species may now have two to four egg variants (it was exactly two).
- Every variant's `mult` is set so its power lands in the range on its card: its power as it was when that was
  already inside the range, else a third of the way up it. Moved down a rarity or more: Lightning Cheetah (epic), Sun
  Lion (divine), Diamond Giraffe (mythic), Acacia Giraffe (legendary), Frost Mammoth (divine). Moved up: Pharaoh Jackal
  (mythic), Island Tortoise (mythic), Thunder Cheetah (mythic). The Flamingo is common (179, from 200).
- The Sphinx Jackal and the Gemshell Tortoise are in no egg on the board: they are left as they are until decided.
- The Amber Giraffe's spell is the Amber Burst (SHANNON took Claude's suggestion). The other eleven cast their
  species' spell until each has its own.
  Since STATION-215 (SHANNON's picks on the Workboard, 2026-12-01, each Claude's suggestion) each has its own: Fault
  Line (Earth Rhino), Eye of the Storm (Hurricane Cheetah), Moonfall (Moon Lion), Ravens (Odin Jackal), Thunderbolt
  (Zeus Jackal), Singularity (Black Hole Meerkat), Tail Smash (Dino-Elephant), Sprouting Grove (Woodland Tortoise),
  Rising Butte (Mesa Tortoise), Storm Stomp (Thunderbird Flamingo), Frozen Pyre (Frost Phoenix Flamingo).
- A variant no longer has to hatch from an egg: the twelve are in none until the egg picks are built (the next task).
- `StationProgress.VERSION` is 6: the new variants are content an older server would strip.

## Consequences

- Fact: nobody can hatch any of the twelve until the egg picks are in; the admin tools can give them.
- Fact: an owned animal whose variant moved rarity changes strength with it (a Sun Lion is weaker, a Thunder Cheetah
  stronger). The game is not published, so no player holds one.
- Assumption: a third of the way up a range is where SHANNON wants a new animal; each `mult` is one number to move.
- Risk: the fights were balanced against the old powers. The Lune fight specs pass; no wave fight was played.

## If rejected

Revert STATION-211: the variants, their models and clips go, and every `mult` and tier returns to what it was.
