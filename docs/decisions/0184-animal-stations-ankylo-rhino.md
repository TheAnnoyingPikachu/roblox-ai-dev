# 0184: Animal Stations: the Ankylo Rhino

Date: 2026-12-13. Status: proposed (the owner asked to see it in the game; every number is a first guess, not
playtested).
Tasks: STATION-324, STATION-325. Changes parts of 0182 (the Dino Egg).

## The second dinosaur

- `dino_rhino`, the Rhino's variant: mythic, defence x3.2 (928 power). Trait Ambusher (its first swing at a
  full-health enemy hits harder). Power attacks: the Rhino's Shoulder Charge and Stampede round its own Club Quake.
- The Dino Egg holds it at 750,000 ppm and the Dino-Elephant at 250,000, which stays the egg's best drop (the owner's
  ask). With three eggs a day that is a Dino-Elephant on most days at most, not three.
- It is in no other egg and no family reward.

## The grey Rhino's mesh

The generated model in the game had holes you could see through, mostly in its legs. `rigs/backing.py` puts a closed
skin just inside it. Its outside, texture, coats, bones and clips are as they were; only the mesh was uploaded again
(8,773 to 13,773 triangles).

## Save

`VERSION` is 12: a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds.
- The Club Quake stretches the skin more than the 7% aimed for (about 10%).
