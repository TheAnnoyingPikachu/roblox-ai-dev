# The Breach: the Eclipse Hydra (plan)

SHANNON, 2026-12-02: "surround it all in mountains and make the wave portal HUGE and that'll be where the MASSIVE boss
... comes and attacks"; picks: several bosses to choose from, every hour, everyone sends a Titan, a chest for every
helper and an extra prize for the top three; then "make the hydra plan and then make it both in forge".
The giant portal is STATION-223 (#109). Task: STATION-225.

## Steps and who decides

| Step | What | Credits | SHANNON |
|---|---|---|---|
| 1 | Three ForgeGUI concepts of the Eclipse Hydra (clean pose, plain grey) | about 4,800 | picks one (Workboard) |
| 2 | ForgeGUI 3D model of the pick (standard quality) | about 4,000, again if it comes back fused | sees renders of it |
| 3 | Rigged by hand in Blender (`skin_forge.py`): body, three necks of five bones each, heads, jaws, four legs, tail | none | |
| 4 | Clips (`moves/`): climb out of the portal, idle (heads sway out of step), roar, bite (each head), three-head breath, death | none | picks idle and attack |
| 5 | The Breach in the game (below) | none | Studio check, then the PR |

## Done

- 2026-12-02: three concepts, ForgeGUI job 6aec2c5c (`mcp-artifact:6aec2c5c-ecd5-48ea-af2c-1ff6b81e718d:0..2`). Claude took #2 for the
  model (its necks most spread, legs apart, heads clearest); SHANNON may pick another.
- 2026-12-02: 3D model of #2, ForgeGUI job 590d734c (standard quality).
- 2026-12-02, step 5 built (decision 0148, waiting on the model's upload and a Studio check): `BreachRules` (when, health,
  the fight, damage shares, prizes; Lune spec), `Breach.luau` (the clock, who joins, the fight live on the server, the
  show), `HudBreach` (countdown, arrival, health bar and STRIKE, result card with the top three), admin "Bring the
  Breach now". The prizes and timings are drafts in decision 0148's table, for SHANNON.

## The Breach (draft, needs a decision record: it pays out)

- Fact: the wave portal stands six times its size in the hub's mouth (STATION-223).
- Every hour on the hour (UTC): a countdown on every HUD for the last five minutes; the portal flares; the Hydra climbs
  out into the canyon mouth, about 70 studs tall.
- Everyone in the hub sends their Titan: the Titans stand before the gate and fight it; players cheer and tap to boost
  (as a wave's clicks). Its health is set by how many Titans join and how strong they are, so a full lobby and two
  players both win in about two minutes.
- A chest for every helper (coins in wave pays, samples, sometimes an egg) and an extra prize for the top three by
  damage; a board by the gate shows them.
- The rules (when it comes, its health, damage shares, prizes) are a pure module in `src/shared/` with Lune tests.
- Assumption: a 70-stud boss and twelve Titans run on a phone. To be measured in Studio's Device Simulator.

## Not decided

- The prizes' sizes and the fight's timings (drafts in decision 0148, SHANNON approves).
- What happens if nobody is in the hub on the hour: built as recommended (it does not come); SHANNON confirms.
- Whether a lobby that never taps should lose (built so: it needs about 160 s and leaves at 150 s).
