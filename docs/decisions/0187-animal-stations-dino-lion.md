# 0187: Animal Stations: the Dino Lion

Date: 2026-12-14. Status: proposed (the owner asked for it in the game; every number is a first guess, not
playtested).
Tasks: STATION-330, STATION-331. Changes part of 0184 (the Dino Egg's shares).

## The third dinosaur

- `dino_lion`, the Lion's variant: mythic, strength x3.2 (992 power). Trait Thorns (when a hit hurts it, it hits
  back). Power attacks: the Lion's Claw Rush and Royal Maul round its own Dino Roar.
- The Dino Egg holds the Ankylo Rhino and the Dino Lion at 400,000 ppm each and the Dino-Elephant at 200,000, which
  stays the egg's best drop (the owner's ask). 0184 had 750,000 and 250,000.
- It is in no other egg and no family reward.

## The model

Generated in ForgeGUI from the owner's concept picture (the owner asked for Forge and added credits) and rigged by
`tools/blender/stations/rigs`. Clips: the Lion's idle, walk, roar, hit, fall and win, and a new Claw Slash for its
attack. Its `species.json` keeps the face solid and the chest mane off the forelegs, which the Lion's rig does not
(README, Warping). The other lions are unchanged.

## Save

`VERSION` is 13: a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds.
- Measured in Blender, its skin stretches more than the Lion's: up to 21% of it in the fall and the victory roar,
  against the Lion's 14%, mostly the legs. The 7% aimed for is not met.
- It has no jaw bone: its mouth stays a small snarl.
