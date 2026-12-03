# 0154: The starter eggs hatch any animal, at least one rare, a legend for about one player in a hundred

Date: 2026-12-03. Status: accepted (SHANNON) for the aim; the odds table is Claude's draft.
Task: STATION-242. Amends decision 0116 (the intro's starter eggs).

## Context

SHANNON first asked: "change the starter egg to a gold egg, one of the three new start eggs will give a rare or
epic at least, but all three could drop an extremely rare creature", then, before it was built: "keep them as
meadow eggs but make them drop like a gold egg with every creature and make them kinda generous like every 100 or
so players gets a legendary and give everyone a rare or epic at least".

Until now the intro gave three Meadow Eggs holding a fixed Jackal, Tortoise and Meerkat at level 0: one of each
class, the same for everyone.

## Decision

- **Still three Meadow Eggs**, already hatching (five seconds), given when the intro is won or skipped. Same name,
  same look, same 300 coins.
- **What hatches is rolled on the server** when the intro ends (`StationIntro.starters`), from a table of its own,
  `StationConfig.STARTER_EGG`. It is never sold, so it is not in the egg list or the shop. It holds every species
  and every variant an egg can drop (the Eternals are never from an egg, decision 0117). Each hatch is a normal
  hatch from it: rolled base levels, the level 70 jackpot, coats.
- **At least one rare or better**: when none of the three is, the last is rolled again until it is.
- **The odds** (variants in a million hatches; when none hits, a species by its share):

  | | each | together |
  |---|---|---|
  | Flamingo, Jackal, Meerkat (common) | 18% | 54% |
  | Cheetah, Tortoise (uncommon) | 12.35% | 24.7% |
  | Giraffe, Lion, Rhino (rare) | 7% | 21% |
  | Elephant (epic, Titan) | 0.3% | 0.3% |
  | 7 epic variants | 3,000 | 2.1% |
  | 10 legendary variants | 150 | 0.15% |
  | 7 mythic variants | 50 | 0.035% |
  | 5 divine variants | 40 | 0.02% |
  | Dino Elephant (celestial) | 20 | 0.002% |

- **What a new player gets** (simulated, 200,000 players): the best of their three is rare for 87.3%, epic for
  11.7%, legendary or rarer for 1.03% (about one in 97: legendary 0.75%, mythic 0.18%, divine 0.10%, celestial
  0.009%, about one player in 11,000). Nobody gets less than a rare. The StationIntro spec checks the guarantee,
  that the table holds every egg animal, and that the legendary share stays between 0.75% and 1.3%.

## Consequences

- The starters are no longer one of each class. A team may start with two attackers or no defender. The intro's
  goodbye says "Any animal can hatch, and one is rare or better".
- Starters start at rolled levels instead of 0, like every hatched animal.
- A legendary or rarer starter is the same animal as one from a dear egg, so it is worth something in a trade once
  trading opens. **Assumption:** at about one in a hundred new players this does not flood trading; watch it.
- The hatch scene (decision 0153, PR 128) fills its spinning strip from the egg the server names. Until it is
  pointed at `STARTER_EGG` for a starter, the strip shows Meadow animals around whatever landed.
