# 0165: Rumble Turns: the score gauge, a rating for each set, RUMBLE! from the running points

Date: 2026-12-07. Status: proposed (built for SHANNON's checkpoint; every number is a draft). Task: STATION-275.
Changes decision 0164's meter (one number that rose and fell all battle, and that RUMBLE! spent).

## Context

SHANNON (2026-12-07):

- "instead we're gonna do a speedometer style point meter thats all firey and overcharges when you get scores above S,
  make it cool asf basically and use forge"
- "dont make it a literal speedo just make it a gauge with a pin that tracks the score for each attack, oh yeah and do
  what i said earlier where the rating is for each set of 4 attacks you do not your overall score, but at the end give
  an overall score based on your points"
- "The gauge should be dynamic when it breaks through to the S through ZZZ rating"
- "no need to stick to old rules, just make it the best score meter you can"
- Picked from concepts: the flat-bottomed arch with fire filling the glass behind the pin. RUMBLE! unlocks from the
  running points total ("Total points"), not from a set's rating.

## Facts (the code at c9c245a0)

- One meter, `b.rumble`, 0 to 300: D 0, C 25, B 50, A 75, S 100 ... ZZZ 300. It carried all battle, filled slower
  past S, lost 7% on a Miss press and 12% on a hit let through, and RUMBLE! (from S) spent all of it.
- The points a turn can score (unchanged here): a Perfect press 2, a Great 1, a card 10 / 16 / 22 by its stars, a
  combo 6 an animal in it, a KO 2, a Perfect dodge 3.
- Measured with the rules on the test team: the four heaviest attacks all Perfect, no card, score 32; with one ★
  card 46; a ten-stamina turn with cards and a combo 84 to 92.

## Decision

**A set is one turn's attacks.** The gauge rates it from nothing each turn (`b.set`):

| Rank | D | C | B | A | S | SS | SSS | Z | ZZ | ZZZ |
|---|---|---|---|---|---|---|---|---|---|---|
| Points in the set | 0 | 6 | 12 | 20 | 30 | 42 | 56 | 74 | 96 | 120 |

So S is a flawless set of heavy attacks with no card, and everything past S comes from cards, combos and KOs on
top of clean presses. A Miss press takes 7% of the set's points so far. A Perfect dodge's 3 points and the KO of
its hit back count for the stage and for RUMBLE!, not for the set (the set is the attacks').

**The points add up** (`b.points`, `b.sets`). A won level and the stage's end show an **overall rating**: the
rank the average set earned (points ÷ sets, on the table above) with the point total, for the level and for the
stage (`RumbleRules.overall`; the won event carries it).

**RUMBLE! charges from the points** (`b.rumble`, now its charge: every point scored since the last RUMBLE!). Ready
at 100. A charge kept past it is stronger, as the ranks past S were:

| Charge | 100 | 130 | 165 | 250 | 365 | 500 |
|---|---|---|---|---|---|---|
| RUMBLE! | ×1 | ×1.3 | ×1.6 | ×2.2 | ×2.6 | ×3, and the standing Titan joins |

The marks ask about the points decision 0164's slower meter did for the same strengths. A hit let through in the
dodges takes 12% of the charge (a Good dodge 6%), as before. RUMBLE! spends the whole charge. A full charge opens
the plan on the UNLEASH screen once, as ZZZ did.

**The gauge** (`RumbleMeter`, same file and API name): a ForgeGUI-painted dial at the right. The pin tracks the
set's points across the blocks D C B A S, a fan of fire fills the glass behind it, and the badge on its hub holds
the rank. Reaching S ignites it (the fire and the flames behind the dial turn the rank's colour, a callout). Past S
it overcharges: the pin pushes into the red zone, the gauge strains and cracks, then bursts and shifts gear: the pin
drops back and the whole dial is the new rank's, its blocks lighting up behind the pin. Each break is bigger than the
last (shards, rays, the callout, lightning from Z, the pin shaking harder); at ZZZ the pin stays pegged under a storm.
While planning a ghost pin shows the forecast (every press Perfect) with its rank. Under the dial: the set's points,
the stage's points, RUMBLE!'s charge bar and its button. Reduce Motion drops the shakes, cracks, shards and lightning.

## Remote contract and schema

- The battle sent to the client gains `set`, `points`, `sets` and `mark` (the points and sets as the level began);
  `rumble` keeps its name and is now the charge.
- Every event keeps `meter` (now the set's points after it) and gains `points` and `charge`. The `rumble` event's
  `rank` is replaced by `power`. The `won` event gains `overall` (and `stage` on the last level).
- Nothing is saved or paid (Rumble Turns is admin only and saves nothing), so no player data changes.

## Alternatives

- Keep one carried meter and only reskin it as a dial: refused by SHANNON's "the rating is for each set".
- RUMBLE! from a set's rating (S or better arms it next turn): offered; SHANNON chose the running total.
- Name the ranks past S on the dial: the dial still shows only D to S and a red zone; a gear past S shows only its
  own rank. Kept from decision 0163 because the breaks read better as surprises, not because it is required.

## Consequences and drafts

- Every mark above is a draft tuned from one test team; real play should retune the set marks and the charge marks.
- The forecast's SCORE in YOUR CHAIN is now the whole set's predicted points, in the colour of the rank it would
  earn.
- `RumbleRules.stage` (the tube's view) and the tube's art entries are gone; the gauge's seven pictures are in
  `RumbleArt.ART` and `docs/assets/register.md`.
- HOME_RECT's right edge moved from 0.86 to 0.8 of the screen: the gauge's column is wider than the tube's.

## For SHANNON's checkpoint

1. The set marks and the charge marks (tables above). Recommendation: play a few battles first, then retune.
2. Should a hit let through cost charge at all, now that the set has its own Miss penalty? Recommendation: keep
   it, it is the only thing dodging well protects besides health.
3. Still open from STATION-268: should attacks cost stamina? Recommendation: keep moves free.
