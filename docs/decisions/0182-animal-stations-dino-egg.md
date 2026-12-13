# 0182: Animal Stations: the Dino Egg

Date: 2026-12-13. Status: proposed (the owner asked for the egg and its rate; every number is a first guess, not
playtested).
Tasks: STATION-320. Changes parts of 0180 (the Fossil Dig), 0136 and 0137 (which eggs hold the Dino-Elephant).

## A secret egg

- `StationConfig.SECRET_EGGS`, outside `EGGS`: no shop, podium, egg list or notice shows it, and `canBuy` refuses it.
  Only the game hands one out. The animal card and the met list say "From a secret egg". The owner's admin menu can
  give one.
- The Dino Egg hatches in 8 hours and holds the Dino-Elephant. It is the only way to a dinosaur (the owner's ask):
  the Dino-Elephant left the Golden, Divine, Celestial and starter eggs. The Divine and Celestial Eggs now hold the
  same five divine variants, a fifth each; every Celestial hatch still has a coat.
- The Elephant family's reward no longer asks for the Dino-Elephant. Animals already owned stay.
- This is the framework for dinosaur variants (the owner: every animal gets one). Adding one: its variant on its
  species (`tier` the rarity its power earns), its trait in `RumbleRules`, a row in the Dino Egg (the parts add up
  to a million), its model `creature_<species>_dino` and rainbow coat, and `VERSION`. Specs ask for each. A secret
  egg's variants do not count towards a species' two to four egg variants.
- The Dino-Elephant is meant to stay the egg's best drop: the smallest share once there are others.

## Finding one

The owner: "a few eggs a day maybe 2 or 3 but youve gotta be at it for a while", then "eggs must drop frequently
enough to keep people playing the minigame".

- The day's first egg is sure by the end of the third dig. Each bone brought up whole has a 6% chance of an egg;
  a whole skeleton always gives one. One a dig, three a day.
- Digging is no longer limited to three a day. Only the day's first three digs pay coins and samples; past them the
  egg is all there is to find, so the coins the dig can give are unchanged.
- Estimate (not measured): one egg in the first few minutes, about 15 to 20 digs for three.

## Save

`dug` gains `eggs` (found that day). `VERSION` is 11: a new egg.

## Known

- While it is the egg's only drop, three a day makes the Dino-Elephant common for a keen digger (four fuse into the
  next coat). Each dinosaur added thins that out.
- A script could dig all day; the three eggs a day bound what that earns.
