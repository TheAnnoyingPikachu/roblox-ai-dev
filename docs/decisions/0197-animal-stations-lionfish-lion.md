# 0197: Animal Stations: the Lionfish Lion

Date: 2026-12-16. Status: proposed (the owner picked the left-hand concept of the pair; every number is a first
guess, not playtested).
Tasks: STATION-348. Extends 0196 (the Ocean Egg).

## The Lionfish Lion

- `ocean_lion`, the Lion's variant: legendary, strength x2.4 (744 power; the Lion's total is 310). A tier below the
  Orca Elephant (mythic), so the Ocean Egg's rarest animal stays the Orca Elephant.
- No trait of its own, as with the dinosaurs and the Orca Elephant: it fights with the plain Lion's (the trait spec
  lists it as a version that may lack its own).
- Power attacks: the plain Lion's Claw Rush and Royal Maul, with their effects, round its King's roar. Its other moves
  are the Lion's too: King's watch, Prowl, Claw swipe, Flinch, Topple, Victory roar. The owner did not pick them.
- Ten coats, like the other variants.

## The Ocean Egg

- Its drops are now the Lionfish Lion at 700,000 in a million and the Orca Elephant at 300,000 (decision 0198 added the Anglerfish Rhino and moved them to 400,000 / 400,000 / 200,000). The Orca Elephant is
  the egg's best drop and keeps the smallest share, as the Dino-Elephant does in the Dino Egg.

## The model

Generated in ForgeGUI (Meshy) from a picture of the in-game Lion restyled as a lionfish (the owner's loved Lionfish
Lion concept, redrawn on the Lion's body) and a back view, then rigged by `tools/blender/stations/rigs` with the
`lion` clip set. 15,081 triangles, 14 studs long, 8.9 high and 12.7 wide across the spines (the Lion is 13 long and 5
wide). The mane's spines are 39 small pieces held rigid on the neck bones, so they ride with the head and do not bend.

## Save

`VERSION` is 21: a new variant.

## Known

- Measured in Blender, the worst stretch of its skin is about 16% (Claw swipe, Victory roar and Topple), 24% to 26%
  in the Claw Rush and Royal Maul, 11% in the roar and 7% in the walk; the 7% aimed for is not met in the bigger moves.
- In one frame of the King's roar the long thin tail dips into the floor; there is no floor in the game's animation, so
  the tuft only passes through the ground.
- Its spines make it wider than the Lion, which a hitbox or a tight doorway would feel.
- Eggs already held and not yet hatched roll the new odds; no one holds an Ocean Egg yet.
