# 0192: Animal Stations: the Frill Meerkat

Date: 2026-12-15. Status: proposed (the owner asked for it in the game and said not to worry about traits; every
number is a first guess, not playtested).
Tasks: STATION-343. Changes part of 0182, 0184, 0187, 0190 and 0191 (the Dino Egg's shares).

## The sixth dinosaur

- `dino_meerkat`, the Meerkat's variant, called the Frill Meerkat (the Meerkat x Dilophosaurus): legendary, speed
  x4.3 (634 power), the middle of the egg with the Raptor Jackal (658) and the Stego Tortoise (669).
- No trait of its own, as with those two: it fights with the plain Meerkat's. The trait spec lists it as a version
  that may lack its own.
- Power attacks: the plain Meerkat's Quick Claw, Sun Orb (called Frill Flare here) and Burrow Blitz, and their
  effects.
- The Dino Egg holds the Raptor Jackal, the Stego Tortoise and the Frill Meerkat at 220,000 ppm each, the Ankylo Rhino
  and the Dino Lion at 130,000 each and the Dino-Elephant at 80,000, which stays the egg's best drop (the owner's
  ask). They were 250,000, 250,000, none, 200,000, 200,000 and 100,000.
- It is in no other egg and no family reward.

## The model

Generated in ForgeGUI from the owner's concept picture and rigged by `tools/blender/stations/rigs` (clip set
`meerkat`, `autoland_up.py`: it stands on its hind legs and its arms ride with the chest, as the Meerkat's do). The
owner did not pick its moves: it plays the ones the plain Meerkat does (Sentry, Scurry, Claw rake, Sandstorm, Reel,
Keel over, Stand tall). Ten coats, like the other dinosaurs.

## Save

`VERSION` is 16: a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds.
- Measured in Blender, the worst stretch of its skin in the clips it plays is about 20% (Burrow Blitz), 12%
  (Sandstorm) and 10% (Quick Claw); its idle, walk, attack, hit, fall and win are all under 6%. The 7% aimed for is
  not met in the power attacks; it is mostly squash in the big flat faces of its legs.
- Its moves are the plain Meerkat's by default, not picked: changing one is a clips-only export, with no new upload.
- Its frill rides its head and does not move on its own.
