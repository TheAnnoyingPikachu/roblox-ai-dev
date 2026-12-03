# 0142: The Kopje Ranch

Date: 2026-12-02. Status: accepted (SHANNON). Task: STATION-219 (with the ranch group's valley, decision 0140). The ranch's look is replaced by decision 0151 (the Dune Oasis); the hub keeps it (decision 0143).

## Context

SHANNON asked for "a fuck load of concepts for the ranch" and Claude made 24 (the Workboard's Map tab, `rc_*`). Of them:
"ok fit the ranch into a kopje ranch and make it into those groups of three in game". The concept: a golden savanna
with granite kopjes (piles of boulders) standing between the training grounds, the Titan's den a cave under the
lookout rock, flat-topped acacias.

## Decision

- **The land** is golden savanna ("dry": terrain Mud coloured (206, 156, 74)), green only round the homestead and by the
  water. The swells are lower than the hills of decision 0140, and the snowy peaks are gone: the valley is closed by
  rounded granite domes (104 to 180 studs).
- **Kopjes:** nine piles of granite boulders (`ValleyMap.KOPJES`), terrain Rock: a big dome with round boulders leaning
  on it and one perched on top. One stands on the Titan's Den's hill, so the den is a cave under the lookout rock;
  a big one stands in the heart of the four inner grounds; two stand by the lines between ranches, so neighbours share
  a twin kopje on the ridge.
- **Trees** are flat-topped acacias (five parts each), with a few round trees by the water and bushes at each kopje.
- Everything else of decision 0140 stays: three homesteads round the teleporter, each ranch's grounds behind it, the
  watering hole by the pool's beach, the river and the waterfall behind the spring.

## Consequences

- Fact: the ground heights are flatter: 8 below the homestead (the pool) to 8 above (the library).
- Fact: no snow anywhere on a ranch.
- Assumption: Mud's texture reads as dry grass (it does in Studio on a desktop); it has no grass blades.
- Not checked: a phone, frame rate with all twelve ranches built, the far rim up close.

## If rejected

Revert this commit: the valley of decision 0140 (hills, snowy peaks, crags) returns.
