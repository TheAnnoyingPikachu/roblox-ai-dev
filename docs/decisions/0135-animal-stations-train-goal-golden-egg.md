# 0135: The "Train a stat up a level" goal pays a Golden Egg

Date: 2026-11-29. Status: accepted (SHANNON). Task: STATION-208.

## Context

Decision 0134 locked the Wild Egg behind wave 5, but the early goal "Train a stat up a level" still paid one.
Asked whether to keep that, SHANNON answered on the Workboard: "give them a golden egg instead".

## Decision

The goal's reward is one Golden Egg (`StationGoals`, `reward = { egg = "golden" }`). A reward egg is given, not
bought, so the Golden Egg's wave-20 lock does not stop it.

## Consequences

- Fact: a new player holds a Golden Egg (four hours to hatch; a Cheetah, Lion, Giraffe or, at 5 %, the Elephant, with
  a small chance of a variant) within their first session, long before wave 20.
- Assumption: that early taste of the "gamble" egg is the hook SHANNON wants; it fits the plan to make the Golden Egg
  hold every creature at a small chance.

## If rejected

Set the reward back to `{ egg = "wild" }` and restore the spec.
