# 0134: The Wild Egg opens at wave 5

Date: 2026-11-29. Status: accepted (SHANNON). Task: STATION-206.

## Context

Decision 0132 left the Meadow and Wild Eggs open from the start and put every later egg on a boss wave (10, 20, 40
and up). SHANNON, 2026-11-29: "can we lock the wild egg behind wave 5 please".

## Decision

The Wild Egg has `wave = 5`: a new player buys only the Meadow Egg until their best wave is 5. `canBuy`,
`StationRewards.bestEgg` and the egg vendor's lock ("Wave 5", "Beat wave 5 to unlock the Wild Egg") already read an
egg's `wave`, so nothing else changes. Wave 5 is not a boss wave: the Wild Egg is the one exception to decision
0132's "each on a boss wave".

## Not changed

- The Wild Egg's price (1,500), wait (10 minutes), XP and drops.
- The goal "Train a stat up a level" still pays a Wild Egg, which a new player can earn before wave 5: a reward egg
  is given, not bought, so the lock does not stop it. Fact: this is the only Wild Egg a player can hold before
  wave 5. Assumption: a first taste of the next egg is welcome there; say if that reward should change.
- A reward that pays the "best egg unlocked" pays a Meadow Egg until wave 5 (it paid a Wild Egg before).

## If rejected

Remove `wave = 5` from the Wild Egg in `StationConfig.EGGS` and restore the four specs.
