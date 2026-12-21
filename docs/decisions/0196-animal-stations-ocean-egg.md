# 0196: Animal Stations: the Ocean Egg and the Orca Elephant

Date: 2026-12-16. Status: proposed (the owner asked for the Orca Elephant to go in an Ocean Egg that the Fishing Hole
gives; every number is a first guess, not playtested).
Tasks: STATION-347. Changes part of 0159 and 0189 (the Fishing Hole's catches) and extends 0182 (secret eggs).

## The Ocean Egg

- A second secret egg, `StationConfig.OCEAN_EGG` in `SECRET_EGGS`: no shop, podium, egg list or notice shows it,
  `canBuy` refuses it, and the owner's admin menu can give one. It hatches in 6 hours (the Dino Egg's is 8).
- It is the only way to an ocean animal (`ocean_*` variants), as the Dino Egg is to a dinosaur. A secret egg's
  variants are in no other egg and no family reward.
- It held one animal at first, the Orca Elephant, so a hatch was always that animal; the Lionfish Lion joined it
  (decision 0197). More sea animals add rows: the shares must keep adding up to a million.
- Its model is `egg_ocean`: a teal shell scaled like a fish, a fin up its back, pink coral and pearls up one side and a
  starfish with a Neon heart on its front (`tools/blender/stations/assets/eggs.py`).

## Finding one

- A new Fishing Hole catch, "Ocean Egg" (`id = "ocean"`): tier 4 (it fights as hard as the Lost Egg), 10,000 in a
  million at fishing power 100, taken from the Coin Pouch (400,000 to 390,000). Power makes it likelier like every tier 4
  catch (at power 250 about 2.7%). It needs room for an egg like any egg catch.
- A bait comes back every ten minutes, so a player who casts all day has at most 144 casts: about one and a half eggs.
  A player who fishes for a few minutes a day gets one in a few days. An estimate, not measured.

## The Orca Elephant

- `ocean_elephant`, the Elephant's variant: mythic, strength x2.2 (the War Elephant is x2). Below the Frost Mammoth
  and the Dino-Elephant.
- No trait of its own, as with the dinosaurs: it fights with the plain Elephant's (the trait spec lists it as a
  version that may lack its own).
- Power attack: the plain Elephant's Titan Orb and its effect (its `power_orb` clip, a trunk raised to gather the orb).
  Its other moves are the Elephant's too: Sway, Amble, Tusk hook, Brace, Topple, Trumpet. The owner did not pick them.
- Ten coats, like the other variants.

## The model

Generated in ForgeGUI (Meshy) from the owner's concept picture (the right-hand one of the pair they approved) and a
back view, then rigged by `tools/blender/stations/rigs` with the `elephant` clip set (a four-bone trunk and two ear
bones). 15,418 triangles, 24 studs long, 17.5 high and 21 wide at the flippers (`export_game.py` sends the mesh in at
0.833 of its size to keep it in Roblox's size limit and scales it back).

## Save

`VERSION` is 20: a new egg and a new variant.

## Known

- Eggs already held and not yet hatched roll the new odds; no one holds an Ocean Egg yet.
- Measured in Blender, the worst stretch of its skin is about 18% (Topple), 14% (the Titan Orb) and 10% or under in
  the rest; the 7% aimed for is not met in the biggest moves.
- The fall to a topple was picked over the Elephant's kneel for its lower stretch (18%, not 31%).
- The egg's art is a first pass: flat hexagon scales and a thin coral branch.
- Its moves are the plain Elephant's by default, not picked: changing one is a clips-only export, with no new upload.
