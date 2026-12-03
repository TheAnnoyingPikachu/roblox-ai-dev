# 0152: The first steps: the early goals teach buying, hatching, training and upgrading, and a ring shows the way

Date: 2026-12-03. Status: accepted (SHANNON) for the aim; the order, rewards and the ring are Claude's draft.
Task: STATION-240. Amends decisions 0115 (goals) and 0135 (the training goal).

## Context

SHANNON: "we're gonna focus on making players familiar with the game, buying and hatching their first egg,
training their first animal and buying their first ranch upgrade and such". After the intro, the goal strip asked
for wave 3 next. Training came after it, and the first upgrade (the Barn) only came after the wave 10 boss. Nothing
showed where to press.

## Decision

- **The early goals** are now:
  1. Hatch a team of three.
  2. Buy an egg and hatch it (new, 2 wave pays).
  3. Send an animal to train (the training goal, moved before wave 3).
  4. Upgrade a ranch building (new, 3 wave pays).
  5. Clear wave 3.

  Any building counts for the upgrade, so a player who bought a few eggs can still afford one: the Egg Storage
  costs 300 and the Barn 500, against about 580 coins after the first egg.
- **The training goal counts an animal at a ground** ("Send an animal to train"; its id `train` and its Golden Egg
  are unchanged). It used to count stat levels above 1. That never moved for the intro's starters, which start at
  level 0, and it was met at once by a hatched animal that rolled a level 2. A level gained while training is also
  only written to the save when the save next changes, so the strip could have waited after the level came.
- **Saves already past them skip the new goals.** A goal may have `skip`. `StationGoals.done` is finished or
  skipped, and `next` takes the first that is neither. The two new goals skip for a save that has finished
  `wave3`, so a player who was already further on never sees them and is not paid for them.
- **The guide** (`HudGuide.luau`): while the goal is one of the first steps or wave 3, a gold ring pulses round
  the next button to press. For each step it rings the first on screen of a short list, the deepest first:
  - the egg: Hatch one, then Buy 1, then the dock's Eggs;
  - training: Train, then Animals;
  - the upgrade: Upgrade (only on a building the player can afford), then Ranch, then More on a phone;
  - wave 3: To battle.

  It never presses anything or blocks the screen, and it is off in the intro and in a fight.

## Consequences

- Fact: the goal specs walk a new save through team, egg, train, build and wave 3, and check that a save past
  wave 3 skips egg and build.
- Fact: in Studio Play, a new save went through each step. The ring stood on Eggs, Buy 1, Hatch one, Animals,
  Train, Ranch, the Barn's Upgrade and To battle in turn. Each goal paid as soon as its action was done.
- Assumption: the phone path (Ranch under More, Buy 1 behind a picked egg) rings the way in. It was not played on
  a phone.
- A save from before the goals existed, with no `wave3` in its list, gets the new goals. It finishes the egg one at
  once if it has four or more animals.
