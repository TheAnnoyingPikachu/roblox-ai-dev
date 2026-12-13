# 0177: Animal Stations: animal traits and enemy types in Rumble Turns

Date: 2026-12-13. Status: accepted (the owner asked for both). Tasks: STATION-307 (traits), STATION-308 (enemy
types). Every number is a draft. All of it is in `RumbleRules`, so the server decides it; nothing is saved (a trait
is read from the species or variant) and nothing changes in the wave fights or the intro's scripted battles.

## Traits

One for each species and each variant (`RumbleRules.TRAIT_OF`); the versions of one species all differ.

| Trait | What it does |
|---|---|
| Hunter | its moves and cards hit a foe under half health 15% harder |
| Ambusher | its moves and cards hit a foe at full health 10% harder |
| Breaker | armour never halves its hits; ELITE and BOSS foes take 10% more from them |
| Thick Hide | takes 8% less damage |
| Nimble | its dodge windows are 20% wider |
| Thorns | a hit that hurts it throws back 20% of its damage |
| Second Wind | gets back 2% of its health after each turn |
| Life Drain | heals itself by 8% of the damage its moves deal |

No Titan has Second Wind or Life Drain: with 2% a turn a Titan left alone outlasted whole waves.

A trait is read on the animal's card in Animals, and in battle in the key on the left while planning.

## Enemy types

| Type | Foes | From battle | What it does | The answer |
|---|---|---|---|---|
| CHARGER | cavalry, cavalry commander | 14 (region 2, level 4) | winds up a turn, then a Full Charge of 2.6 times its hit on the animal it marked; no Doom Slam card | Guard (a Guard takes a quarter, not half), or knock it out first |
| ARMOURED | heavy knight, shieldbearer, shieldbearer commander, siege golem | 21 (region 3) | moves of 1 or 2 boxes do half | a move of 3 or 4 boxes, a power card, Hex Bolt, or a Breaker |
| HEALER | battle priest | 31 (region 4) | after the player's turn heals the most hurt foe by 40% of its own health; one heal a turn however many healers | target priority: knock it out first |

A boss never has a type. Region 1 has none. A turn in which every standing foe only winds up has no dodges.
Each is marked by an outline of its colour on the model, its word over its head and in the foe picker, and a line
in the key that says what to do. No new models or animation: a healer plays its own strike.

## Balance

Measured with the bot of decision 0167 (every dodge and press Good, no Guard, cards, items or RUMBLE!):

- Traits make a team a few stat levels stronger and the types take some of that back. Regions 2 to 7 are cleared by
  the starters (with the free Elephant) as often as before or nearly; a spec holds at least 16 runs of 20 at stat
  levels 0, 5, 10, 20, 30 and 30, both for that bot and for one that answers the types.
- Region 10's `late` goes from 0.45 to 0.46, so that the same team still needs about level 60 there and still fails
  at 45. Regions 8 and 9 keep theirs (0.7, 0.53).
- A player who answers the types (Guards a charge, takes the healer first) does better than that bot: at level 45 in
  region 10 it wins about 11 runs of 20 against the bot's 3.

Not changed: the War Map's "easy / even / hard" word, which counts neither traits nor types (its spec still agrees
with the bot).
