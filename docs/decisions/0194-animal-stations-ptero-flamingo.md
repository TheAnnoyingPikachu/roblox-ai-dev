# 0194: Animal Stations: the Ptero Flamingo

Date: 2026-12-15. Status: proposed (the owner asked for every dinosaur to go in and said not to worry about traits;
every number is a first guess, not playtested).
Tasks: STATION-345. Changes part of 0182, 0184, 0187, 0190 to 0193 (the Dino Egg's shares).

## The eighth dinosaur

- `dino_flamingo`, the Flamingo's variant, called the Ptero Flamingo (the Flamingo x Pteranodon): epic, mana x2.5,
  beside the Carno Cheetah as the egg's lower level.
- No trait of its own, as with the other new dinosaurs: it fights with the plain Flamingo's. The trait spec lists it
  as a version that may lack its own.
- Power attacks: the plain Flamingo's Stilt Kick, Feather Darts and Flamboyance, and their effects.
- The Dino Egg's shares are now Carno Cheetah and Ptero Flamingo 160,000 ppm each; Raptor Jackal, Stego Tortoise and
  Frill Meerkat 140,000 each; Ankylo Rhino and Dino Lion 100,000 each; Dino-Elephant 60,000, which stays the egg's
  best drop. They were 200,000, none, 170,000 x3, 110,000 x2 and 70,000.
- It is in no other egg and no family reward.

## The model

Generated in ForgeGUI from the owner's concept picture and rigged by `tools/blender/stations/rigs` (clip set
`flamingo`, `autoland_bird.py`: a bird's backward-bending knees, its neck and its beak). The owner did not pick its
moves: it plays the plain Flamingo's (One leg, Stalk, Peck, Skyward call, Recoil, Fold, Bow and rise). Ten coats, like
the other dinosaurs. 9,624 triangles, 9 studs long.

`export_game.py`'s check that a packed turn reads back right now allows 0.6 degrees, not 0.06, for a turn of nearly
half a circle (its w is about 0, which three coordinates give back less exactly); the Ptero Flamingo's hind feet turn
so in the Stalk.

## Save

`VERSION` is 18: a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds.
- Measured in Blender, the worst stretch of its skin is about 8% (Fold); every other clip it plays is under 4%.
- 26% of the mesh's edges are open: its wings are single sheets (the Forge model draws them so), which Roblox shows
  from one side only unless they are doubled. Seen in Studio before the pull request opens.
- Its moves are the plain Flamingo's by default, not picked: changing one is a clips-only export, with no new upload.
