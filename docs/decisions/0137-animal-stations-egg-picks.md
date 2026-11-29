# 0137: What each egg holds and how often, as SHANNON picked

Date: 2026-11-29. Status: accepted (SHANNON). Task: STATION-212. Builds on decision 0136.

## Context

SHANNON set every animal's eggs on the Workboard's Animals tab and every egg's purpose, wave, price and rates on its
Eggs tab, then answered "Go: my picks are final". SHANNON's rulings: every creature can be had early at a small
chance; the Golden Egg is "the gamble", holding every creature; the Safari Egg's variants hatch rarely but not never
("we want people to get a hit"); an animal in no egg is still to be decided; the Celestial and Crown Eggs stay empty
on purpose for later creatures.

## Decision

`StationConfig.EGGS` is generated from those picks. An egg holds the animals whose cards list it. Each rarity above
the egg's lowest hatches "1 in N" (the Eggs tab's rate); the animals of a rarity share it evenly; the lowest rarity
takes the rest.

| Egg | Opens at wave | Price | A hatch is | Animals |
|---|---|---|---|---|
| meadow | start | 100 | common 100% | 3 |
| wild | 5 | 1,500 | common 66.667%, uncommon 33.333% | 5 |
| safari | 10 | 6,000 | uncommon 72.5%, rare 25%, epic 2.5% | 12 |
| golden | 5 | 60,000 | common 48.872%, uncommon 33.333%, rare 16.667%, epic 1%, legendary 0.1%, mythic 0.013%, divine 0.013%, celestial 0.001% | 37 |
| dusk | 20 | 30,000 | rare 80%, epic 20% | 10 |
| oasis | 40 | 150,000 | rare 40%, epic 50%, legendary 10% | 19 |
| ivory | 80 | 750,000 | epic 80%, legendary 20% | 16 |
| legend | 100 | 2,750,000 | legendary 80%, mythic 20% | 16 |
| mythic | 140 | 25,000,000 | mythic 80%, divine 20% | 12 |
| divine | 180 | 200,000,000 | divine 80%, celestial 20% | 6 |
| celestial | 230 | 3,000,000,000 | celestial 100% | 1 |
| crown | 260 | 125,000,000,000 |  | 0 |

- The Golden Egg (`gamble`) opens at wave 5 for 60,000: it is outside the rule that eggs open later and dearer one
  after another, and the "best egg" a reward gives never counts it.
- The Dusk and Oasis Eggs open at waves 20 and 40 for 30,000 and 150,000. The Workboard says 25 and 45 (Claude's
  suggestion, which SHANNON applied); an egg opens on a boss wave (decision 0132), so each moved to the boss wave before.
- The Crown Egg is empty and cannot be bought; `hatch` gives nothing for an empty egg. The Celestial Egg holds the
  Dino-Elephant alone, the one animal SHANNON placed in it.
- The Sphinx Jackal and the Gemshell Tortoise are in no egg.
- The rules that an animal egg's variants are 1 in 400 or rarer and under 1 in 100 together (decision 0110), that a
  rate divides a million, and that the plain Titan hatches only from the Golden and Ivory Eggs, are gone.

## Consequences

- Fact: the Golden Egg's mythic and divine rates are both 1 in 7,500 on the board; they are built as written.
- Fact: variants hatch far more often than before from the middle eggs (half of all Oasis hatches are epic).
- Assumption: the prices and waves are untested against what a player earns a wave.
- Risk: the economy and the fights were tuned for rarer variants; nothing here was played.

## If rejected

Revert STATION-212: the eggs return to decision 0110's contents (the twelve new animals are then in no egg).
