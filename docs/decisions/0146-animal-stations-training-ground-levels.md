# 0146: The training grounds, level by level

Date: 2026-12-02. Status: accepted (SHANNON). Task: STATION-227.

## Context

Each of a ranch's six training areas grows with the Training Grounds upgrade (levels 0 to 5, decision 0065), but the
levels looked much alike: each one added a few props to the last. Claude painted twelve concept sheets, two an area
(levels 0 to 2, then 3 to 5). SHANNON: "love it all, go ahead and implement it all".

## Decision

Every level of every area is rebuilt to match its sheet: a ruin at level 0, growing to a showpiece at level 5. Pieces
are replaced as the area grows (a rope rail gives way to a white rail, then a stone kerb, then gold rails), not only
added.

- **Speed Track:** an overgrown dirt loop with a fallen fence, a broken hurdle and a toppled start post (0); a dirt
  ring with a rope rail, one straw hurdle and a start flag (1); the red oval, a white rail, two hurdles, a start gate
  with pennants, hay bales (2); a third hurdle, a timber start gate with chequered flags, a small grandstand (3); a
  stone kerb, a covered grandstand, a finish arch with chequered bunting, a lap-counter tower, lanterns (4); gold-tipped
  rails, stands under striped awnings, a golden finish arch, banners, a winners' podium, braziers (5).
- **Strength Gym:** cracked sandstone, a rotten log, a frayed rope round a stone, a split sack (0); a sandy yard, a
  log barbell on two stumps (1); a low sandstone wall, a rack of log barbells, a punching sack, a stone sledge (2);
  boulders on ropes (3); a walled yard with pillars, iron weights, a pulley tower with its boulder, chalk bowls,
  banners (4); carved walls capped in gold, a round arena floor, golden weights, a golden boulder on chains, gold
  statues of a rhino and an elephant, braziers (5).
- **Swim Pool:** a muddy puddle with reeds, a sunken plank, a bucket, a flat float (0); a clear pond among rocks with a
  jetty and a rope of floats (1); a stone-edged pool, two lanes of floats, a diving board, a little deck (2); a sandy
  lagoon edge, a diving rock, palms and thatched umbrellas (3); a tiled pool, a slide down a waterfall, a lifeguard
  tower, deck chairs, lanterns (4); mosaic tiles, a terrace, a golden diving tower, two waterfall slides, fountains,
  striped cabanas (5).
- **Healing Spring:** a dry cracked basin, a murky trickle, dead lilies, a split boulder, dry grass (0); a warm pool
  among smooth rocks with lily pads (1); the terrace, the source and two stone-rimmed baths, a bench, a lantern (2);
  two more baths, a little shrine with a bell and lanterns (3); the last two baths, a timber bathhouse, glowing lilies,
  white stones, stone lanterns (4); a gold-roofed pagoda with bells, pools spilling down to the baths, crystal lotus
  fountains, strings of lanterns (5).
- **Guard Yard:** a broken ring of rotten stakes, a fallen straw man, a split shield (0); a ring of sharpened stakes
  (1); a palisade pen, a lookout platform, a rack of shields (2); a taller palisade with a watchtower, a wall of
  painted shields, banners (3); the palisade on a stone footing, stone towers and gate towers, iron-banded gates (4);
  stone walls with golden shields, tall towers with crimson banners, a gatehouse with a golden crest, stone lion
  statues, flagstones (5).
- **Magic Library:** a tumbled ring of mossy stones, a rotten lectern, a tattered book, a dull cracked crystal (0); a
  circle of standing stones, a faint crystal on a plinth (1); a low round wall with shelves set in it, candles (2); an
  open-topped tower, tall shelves, floating books, a rune ring (3); a taller tower under a ribbed dome, a spiral stair,
  stained glass, floating candles (4); gold bands and a gold dome, runes on the walls, star-map windows, rings of
  books, a giant crystal over the dome (5).
- Where the animals train changes only where a sheet needs it: the track's hurdles (one at level 1, two at 2, three
  from 3), the pool's pond until level 1 (its pool from level 2), and the spring's terrace and second bath from level
  2, its next baths at 3 and 4 (each a level later than before). `SOLID` and the spring's steam follow.

## Consequences

- Fact: the areas are 63 models (`area_<station>_<first>_<last>`, `tools/blender/stations/assets/areas.py`), up
  from 40; six old ones are no longer used (`area_track_1_5`, `area_gym_3_5`, `area_pool_1_5`, `area_pool_3_5`,
  `area_pool_4_5`, `area_spring_1_5`). Each is under 10,000 triangles (the most, the gym's level 5, 9,256).
- Fact: the library's tower and dome are open towards the gateway, so the crystal and the animal reading are seen from
  the game's camera; the sheets show closed buildings.
- Fact: the track keeps its size; the sheets' "bigger oval" at level 3 is the same oval.
- Fact: the gym's frayed rope at level 0 is round a still stone, not the big boulder, because that boulder moves.
- Fact: the guard yard's two standing straw men stay at level 0 (an animal braces against them there), beside the
  fallen one.
- Fact: the finish arches carry no lettering.
- Assumption: walls, palisades and stands other than those in `SOLID` need not be solid (players walk through them).
- Checked in Studio (2 December) at levels 0 and 5. Not checked: a phone, the in-between levels in Studio.

## If rejected

Revert STATION-227: the areas go back to the models of decision 0065 as they were.
