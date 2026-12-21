# 0195: Animal Stations: the Diplo Giraffe

Date: 2026-12-15. Status: proposed (the owner asked for every dinosaur to go in and said not to worry about traits;
every number is a first guess, not playtested).
Tasks: STATION-346. Changes part of 0182, 0184, 0187, 0190 to 0194 (the Dino Egg's shares).

## The ninth dinosaur

- `dino_giraffe`, the Giraffe's variant, called the Diplo Giraffe (the Giraffe x Diplodocus): legendary, health x1.9,
  the same level and multiplier as the Acacia Giraffe.
- No trait of its own, as with the other new dinosaurs: it fights with the plain Giraffe's. The trait spec lists it
  as a version that may lack its own.
- Power attacks: the plain Giraffe's Sky Kick, Sky Lance and Rain of Lances, and their effects. It has no Hot core
  look, as the plain Giraffe has none.
- The Dino Egg now holds nine animals. Shares: Carno Cheetah and Ptero Flamingo 140,000 ppm each; Diplo Giraffe,
  Raptor Jackal, Stego Tortoise and Frill Meerkat 120,000 each; Ankylo Rhino and Dino Lion 90,000 each;
  Dino-Elephant 60,000, which stays the egg's best drop. They were 160,000 x2, none, 140,000 x3, 100,000 x2 and
  60,000.
- It is in no other egg and no family reward.

## The model

Generated in ForgeGUI from the owner's concept picture and rigged by `tools/blender/stations/rigs` (clip set
`giraffe`). The owner did not pick its moves: it plays the plain Giraffe's (Browse, Pace, Sky kick, Sky lance, Neck
whip, Timber, Stand tall). Ten coats, like the other dinosaurs. 15,094 triangles, 22 studs long, 17.8 studs high
(`export_game.py` sends the mesh in at 0.909 of its size to keep it in Roblox's size limit and scales it back).

## Save

`VERSION` is 19: a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds.
- Measured in Blender, the worst stretch of its skin is about 15% (Timber), 10% (Rain of Lances), 9% (Sky Kick) and
  8% (Pace, Sky kick); the rest are under 3%. The 7% aimed for is not met in its biggest moves.
- Its moves are the plain Giraffe's by default, not picked: changing one is a clips-only export, with no new upload.
