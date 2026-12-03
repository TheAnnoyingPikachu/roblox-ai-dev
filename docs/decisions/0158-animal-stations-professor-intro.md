# 0158: The Professor lends his team for three battles, then his eggs hatch the player's first team

Date: 2026-12-03. Status: accepted (SHANNON) for the aim; the waves, the lessons per battle and the goal order are
Claude's draft. Task: STATION-247. Amends decisions 0116 (the intro), 0152 (the first steps) and 0154 (the starter
eggs).

## Context

SHANNON, 2026-12-03: "the professor will give you his team for a few fights and then he'll give you the special
starter eggs that provide your first team". And on the two animals parked out of the eggs: "they are not in the
game anymore but keep them in the professors team" (the Sphinx Jackal and the Gemshell Tortoise).

Until now the Ranger lent four legends for one fight (wave 40) that taught all six lessons in a row. The first-15-
minutes sweep (Claude, 2026-12-03, Studio) found: the six lessons came up out of order in one fight; the wave ribbon
said "Stage 4 · Wave 40" over a fight that is no wave of the player's; the starter eggs' hatch strip showed only
Meadow commons around a rare; and a player who followed the guide lost wave 2 at about minute 8, because the
"Send an animal to train" step took the best starter out of a team of three.

## Decision

- **The Professor** (was the Ranger, everywhere a player reads it; the daily loan of decision 0119 is his too).
  His team: Sphinx Jackal, Gemshell Tortoise (in place of the Lava Rhino), Phoenix Flamingo, War Elephant, as before
  at level 1 with his blessing (four times the health) and `immortal`.
- **Three battles** (`StationIntro.FIGHTS`), each won whatever the player does or does not press:

  | Battle | Wave | Teaches | Length, untouched |
  |---|---|---|---|
  | 1 | 20 (The Charge) | clicking (meters stand still: `gain` 0) | 12 s |
  | 2 | 30 (The Siege) | the four presses, each the first time its meter fills | 14.5 s |
  | 3 | 40 (The Dark Host) | the shield, against the Shadow Dragon's power attacks | 40 s |

  The fight stands still for each lesson as before (`lessons` in the setup). Between battles one card says which
  battle was won and what the next one teaches, with one button ("Next battle", Space). Skip works throughout.
- **Remote contract**: the `intro` request is `("fight", k)` or `("skip", k)` with `k` from 1 to 3 (skip ignores
  it); the `intro` message carries `k`. Only the last battle's win finishes the intro. A battle reuses the arena of
  the player's own battle before it.
- **The starter eggs hatch on the spot**: the goodbye's button ("Hatch my team") opens the three eggs one scene
  after another, and so does Skip; their `hatched` message names the egg `starter`, so the strip spins
  `STARTER_EGG`'s animals.
- **A held press always lands** (a fix found in the Studio test): while the fight stands still for a press lesson,
  a press with no foe in reach at that moment (between rushes) lands as the next foe comes in. Before, the client's
  re-sends asked the same frozen moment and the battle waited for ever.
- **Retired animals** (`StationConfig.RETIRED`): the Sphinx Jackal and the Gemshell Tortoise come out of
  `STARTER_EGG`, the only egg that still dropped them. Anyone who hatched one keeps it. New best-of-three for a new
  player (simulated, 200,000): rare 88.7%, epic 10.4%, legendary or rarer 0.93% (about one in 107; was one in 97).
  The spec's 0.75% to 1.3% band still holds.
- **The first steps** (amends 0152): "Send an animal to train" comes after "Clear wave 3", so the first waves are
  fought with the whole team of three. The Wave Portal's verdict says when a team animal is away training ("Your
  Lion is training, not fighting") and offers to bring it back, instead of only "train first".

## Consequences

- The intro is longer: about 70 seconds of battles plus the lessons' pauses, against about 40 before.
- A save mid-intro when this ships starts again at battle 1 (the save only records that the intro is done).
- **Assumption**: the daily loan keeps the same four legends; the Gemshell Tortoise now stands in for a defender
  where the Lava Rhino did.
- Not changed here (sweep findings for later): the press cards overlapping, the hover card over the press card, the
  boss bar's jump, the faint way to the starter nests (the eggs now hatch from the goodbye instead), the guide's
  pick of the Barn, boons never explained, the welcome letter.
