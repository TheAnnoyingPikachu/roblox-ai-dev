# 0200: Animal Stations: the Anglerfish Rhino

Date: 2026-12-18. Status: proposed (the owner picked the left-hand concept of the pair; every number is a first
guess, not playtested).
Tasks: STATION-358. Extends 0196 (the Ocean Egg) and 0197 (the Lionfish Lion).

## The Anglerfish Rhino

- `ocean_rhino`, the Rhino's variant: legendary, defence x2.4 (696 power with its twist; the Rhino's total is 270). In
  the same band as the Lionfish Lion (792 with its twist), below the Orca Elephant, so the Ocean Egg's rarest animal
  stays the Orca Elephant. (0197 gave the Lionfish Lion's power as 744, the stats times 2.4 without the twist.)
- No trait of its own, as with the dinosaurs and the other ocean animals: it fights with the plain Rhino's (the trait
  spec lists it as a version that may lack its own).
- Power attacks: the plain Rhino's Shoulder Charge and Stampede, with their effects, round its Earthshaker. Its other
  moves are the Rhino's too: Snort and paw, Heavy walk, Horn gore, Stagger, Topple, Horn salute. The owner did not pick
  them.
- Ten coats, like the other variants.

## The Ocean Egg

- Its drops are now the Lionfish Lion at 400,000 in a million, the Anglerfish Rhino at 400,000 and the Orca Elephant at
  200,000 (0197 had 700,000 and 300,000). The Orca Elephant is the egg's best drop and keeps the smallest share. Decision
  0201 adds the Shark Jackal in the same release and sets the final shares.

## The model

Generated in ForgeGUI (Meshy) from a picture of the in-game Rhino restyled as an anglerfish (the owner's loved
Anglerfish Rhino concept, redrawn on the Rhino's body) and a back view, then rigged by `tools/blender/stations/rigs`
with the `rhino` clip set. 13,063 triangles, 21 studs long, 9.9 high and 7.1 wide (the Rhino is 16 long). The lure
stalk, spine fins and tail fin are part of the one skinned mesh.

## Save

`VERSION` is 22: a new variant.

## Known

- Measured in Blender, the worst stretch of its skin is about 26% (Topple), 20% (Shoulder Charge), 15% (Stampede), 12%
  (Earthshaker) and 10% (Heavy walk); the 7% aimed for is not met.
- It is longer than the Rhino and the lure stalk stands above its head, which a hitbox or a low doorway would feel.
- Eggs already held and not yet hatched roll the new odds; no one holds an Ocean Egg yet.
