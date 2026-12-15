# 0191: Animal Stations: the Stego Tortoise

Date: 2026-12-15. Status: proposed (the owner asked for it in the game and chose no level, trait or moves; every
number is a first guess, not playtested).
Tasks: STATION-342. Changes part of 0182, 0184, 0187 and 0190 (the Dino Egg's shares).

## The fifth dinosaur

- `dino_tortoise`, the Tortoise's variant, called the Stego Tortoise: legendary, defence x3 (669 power), the same
  middle of the egg as the Raptor Jackal (658): under the Ankylo Rhino (928) and the Dino Lion (1,056), well under the
  Dino-Elephant (celestial).
- No trait of its own yet: it fights with the plain Tortoise's (Thorns), as the Raptor Jackal does with the Jackal's.
  `RumbleRules.traitOf` already falls back to the species' trait; the trait spec lists both as versions that may
  lack their own.
- Power attacks: the plain Tortoise's Spin Dash, Shell Nova (called Plate Nova here) and Jade Cannonball, and their
  effects.
- The Dino Egg holds the Raptor Jackal and the Stego Tortoise at 250,000 ppm each, the Ankylo Rhino and the Dino Lion
  at 200,000 each and the Dino-Elephant at 100,000, which stays the egg's best drop (the owner's ask). They were
  300,000, none, 280,000, 280,000 and 140,000.
- It is in no other egg and no family reward.

## The model

Generated in ForgeGUI from the owner's concept picture and rigged by `tools/blender/stations/rigs` (clip set
`tortoise_dino`: the Tortoise's, with a shorter, lower step in its walk because its column legs kinked at the knee
at the Tortoise's stride; the owner saw the walk and asked for the front legs to be looked at). `species.json` has
`rigid_body`, `stiff 0.4`, `paw 0.02`, `sink 0.06` and `soft 38`, so its shell rides the hips whole. The owner did
not pick its moves: it plays the ones the plain Tortoise does (Standing, Plod, Snap, Shell nova, Tuck, On its back,
Head high). Ten coats, like the other dinosaurs.

## Save

`VERSION` is 15: a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds.
- Measured in Blender, the worst stretch of its skin is about 18% in its power attacks and 13% in Tuck; the walk is
  4%. It is mostly the big flat faces of its legs and its head drawn into the shell; the shell does not bend.
- The shorter step makes its feet slide a little against the ground at its walking speed.
- Its moves are the plain Tortoise's by default, not picked: changing one is a clips-only export, with no new upload.
