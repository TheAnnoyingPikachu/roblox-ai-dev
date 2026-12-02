# 0144: A look for every level of the ranch's buildings

Date: 2026-12-02. Status: accepted (SHANNON). Task: STATION-221.

## Context

The ranch's eight buildings had three looks each, spread over their levels. SHANNON asked for "a concept for every
single upgrade tier ... from run down humble beginnings to a proper ranch worthy of showing off", marked the six tier
sheets Love it on the Workboard (Ranch House, Barn, Hatchery, Egg Storage, Brooder, Windmill; `rt_*`), had earlier
marked the three-look sheets of the Trophy Lodge and Titan's Den Love it (`b_lodge`, `b_den`), and said: "can you make all
those models that i loved in game please?"

## Decision

- The Ranch House (5 looks), Barn, Hatchery, Egg Storage, Brooder and Windmill (6 each) have a model for every level,
  `home_<id>_<level + 1>`, built after the tier sheets in Blender (`tools/blender/stations/scenes/ranch_tiers.py`).
- Level 0 of each is run down. The Brooder and Windmill, which began as staked plots, begin as ruins: the loved sheets
  draw level 0 that way. A run-down windmill has no sails and no till.
- The Trophy Lodge and Titan's Den: first three looks after their loved sheets. On 2 December SHANNON loved their new tier sheets (`rt_lodge`, `rt_den`, made with ForgeGUI credits) and chose a ruin at level 0 (Workboard, `tier_zero`), so they have six looks like the rest and no staked plot. They give nothing until level 1; the Titan does not sleep in the ruined den.
  Their tier sheets wait on ForgeGUI credits.
- The Titan's Den's last look is the game's own Lion's head carved large; its mouth is the way in.
- The Hatchery shows a nest for every egg its level hatches, and the Egg Storage a place on its trays for every egg it
  stores (8 to 48). The game stands the glass, the smoke, the sails, the nests and the eggs.
- The ranch menu's pictures are renders of these models.

## Consequences

- Fact: 41 building models replace 24; the 24 old uploads are no longer used.
- Fact: the Brooder and Windmill at level 0 show a ruin with no board; the menu still says they are not built.
- Assumption: up to 20,000 triangles a building (the great barn) is fine on a phone with three ranches near. Not measured.

## If rejected

Revert STATION-221: the 24 three-look models return.
