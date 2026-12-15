# 0190: Animal Stations: the Raptor Jackal

Date: 2026-12-15. Status: proposed (the owner asked for it in the game, "a mid level" Dino Egg drop and no trait
yet; every number is a first guess, not playtested).
Tasks: STATION-341. Changes part of 0182, 0184 and 0187 (the Dino Egg's shares).

## The fourth dinosaur

- `dino_jackal`, the Jackal's variant, called the Raptor Jackal: legendary, speed x4.2 (658 power). That is the middle
  of the egg: under the Ankylo Rhino (928) and the Dino Lion (1,056, both mythic), well under the Dino-Elephant
  (celestial), a little over the Zeus Jackal (633).
- No trait of its own, at the owner's word: it fights with the plain Jackal's (Hunter) until one is picked.
  `RumbleRules.traitOf` already falls back to the species' trait; the trait spec lists `dino_jackal` as the one
  version that may lack its own.
- Power attacks: the Jackal's Snap Bite and Pack Ambush round its own Carrion Pounce.
- The Dino Egg holds the Raptor Jackal at 300,000 ppm, the Ankylo Rhino and the Dino Lion at 280,000 each and the
  Dino-Elephant at 140,000, which stays the egg's best drop (the owner's ask). They were 400,000, 400,000 and 200,000.
- It is in no other egg and no family reward.

## The model

Generated in ForgeGUI from the owner's concept picture and rigged by `tools/blender/stations/rigs` (clip set `jackal`,
`species.json` with `rigid_body`, `stiff 0.4`, `paw 0.02`, `sink 0.06`, `soft 38`, `face_hold`, and its big claws
moved as whole pieces). The owner picked its moves from the board: On watch, Slink, Leap and worry, Carrion
pounce, Snarl, Topple and Play bow. Ten coats, like the other dinosaurs.

## Save

`VERSION` is 14: a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds.
- Measured in Blender, the worst stretch of its skin is about 16% in its power attacks and 15% in Topple; the 7% aimed
  for is not met. It is mostly squash in the big flat faces of the thighs.
- Seen in Blender renders only until the upload is looked at in Studio.
