# 0143: The hub in the Kopje Ranch's look

Date: 2026-12-02. Status: accepted (SHANNON). Task: STATION-224.

## Context

Of the Kopje Ranch in the game (decision 0142), SHANNON: "nah this is sick dude, can you do this kinda kopje turrain to
the current hub as well?"

## Decision

- **A green oasis in a golden savanna.** The grass stays green within about 84 studs of the middle (the plaza and the
  Watering Hole); beyond it the land is the ranches' golden savanna (terrain Mud).
- **Granite domes all round.** The hub's mountains are domes of granite written into the terrain, half sunk, each
  with a boulder perched on top, open only to the north where the road leaves. The part mountains with snow caps are
  gone. `mountain` keeps its name and arguments, so whatever stands a mountain (the gate's flanks, STATION-223) gets
  a granite dome.
- **Kopjes:** piles of granite boulders between the domes' feet and the unseen wall, and a few in the open ground
  inside (`Valley.pile`, the same piles as a ranch's).
- **Acacias** in place of the groves and the forest ring; a few round trees stay on the green.
- **No tree in the rock.** A tree is planted only where its crown is clear of solid terrain (`Valley.room`), checked
  after every dome and kopje is written, in the hub and on the ranches; beyond the wall, acacias stand at the domes' feet.

## Consequences

- Fact: the hub's scenery is mostly terrain now: fewer parts than the part mountains and tree groves.
- Fact: the battlefield's own peaks (violet stacked slabs) are unchanged and still show to the north.
- Not checked: a phone, the frame rate.

## If rejected

Revert STATION-224: the part mountains, the green hub and its tree groves return.
