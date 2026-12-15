# 0193: Animal Stations: the Carno Cheetah

Date: 2026-12-15. Status: proposed (the owner asked for every dinosaur to go in and said not to worry about traits;
every number is a first guess, not playtested).
Tasks: STATION-344. Changes part of 0182, 0184, 0187, 0190, 0191 and 0192 (the Dino Egg's shares).

## The seventh dinosaur

- `dino_cheetah`, the Cheetah's variant, called the Carno Cheetah (the Cheetah x Carnotaurus): epic, speed x2.4, the
  egg's lowest level so far, so the egg has a common drop and not only legendaries and better.
- No trait of its own, as with the Raptor Jackal, Stego Tortoise and Frill Meerkat: it fights with the plain
  Cheetah's. The trait spec lists it as a version that may lack its own.
- Power attacks: the plain Cheetah's Sky Pounce, Wind Blades and Gale Rush, and their effects.
- The Dino Egg's shares are now Carno Cheetah 200,000 ppm; Raptor Jackal, Stego Tortoise and Frill Meerkat 170,000
  each; Ankylo Rhino and Dino Lion 110,000 each; Dino-Elephant 70,000, which stays the egg's best drop. They were
  none, 220,000 x3, 130,000 x2 and 80,000.
- It is in no other egg and no family reward.

## The model

Generated in ForgeGUI from the owner's concept picture and rigged by `tools/blender/stations/rigs` (clip set
`cheetah`, `autoland.py`). The owner did not pick its moves: it plays the plain Cheetah's (Lookout, Stalk, Dash
strike, Wind blades, Skid, Tumble, Prance). Ten coats, like the other dinosaurs. 15,046 triangles, 13 studs long.

## Save

`VERSION` is 17: a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds.
- Measured in Blender, the worst stretch of its skin is about 25% (Sky Pounce), 23% (Gale Rush), 21% (Tumble) and
  12% or less in the rest (idle, walk, attack, hit, win); the 7% aimed for is not met in its big moves.
- Its moves are the plain Cheetah's by default, not picked: changing one is a clips-only export, with no new upload.
- Its horn and the studs along its back ride the skin and do not move on their own.
