# 0148: The Breach, the hourly boss at the Wave Portal

Date: 2026-12-02. Status: proposed; the numbers are drafts awaiting SHANNON. Task: STATION-225. Since decision 0178 a player with no Titan joins too.

## Context

SHANNON, 2026-12-02: make the wave portal huge (STATION-223) "and that'll be where the MASSIVE boss ... comes and
attacks"; picks: several bosses to choose from, every hour, everyone sends a Titan, a chest for every helper and an
extra prize for the top three. The boss is the Eclipse Hydra (`boss_hydra_forge`, about 70 studs tall). The plan is
`docs/checkpoints/STATION-BREACH.md`. It pays out, so it needs this record (rule 8), and it adds two requests.

## Decision

- When: every hour on the hour by the server's UTC clock (`BreachRules.nextAt`). Every screen counts down the last five
  minutes (`WARN`). It does not come when nobody with a Titan is in the hub (`MIN_TITANS` 1), as the plan recommended.
- Who: every player in the hub, or on the road up to the portal's ring, whose save has a Titan, when it comes. One
  Titan each, its Den's boost on (`StationProgress.fighters`). Players who arrive later watch.
- The fight is `src/shared/BreachRules.luau`, decided on the server in real time: not `BattleRules.battle`, which fights
  a wave's crowd of `StationConfig.FOES` and ends when side 1 is all down. Each Titan's numbers are still
  `BattleRules.fighter`'s (Strength damage, Speed and Stamina its tempo, Mana its power meter, which fires itself).
  The boss bites one Titan at a time round the line and breathes on all of them every fourth attack, each blow a share
  of the Titan's max HP, so weak and strong Titans stand about as long; a Titan knocked out gets up `DOWN` seconds
  later at full HP. Nobody's Titan is lost.
- Taps: a player whose Titan joined taps STRIKE; the HUD sends batches (`breach_tap`, half a token, like a wave's
  `strike`). Each tap is a strike worth a click's share of the Titan's attack, believed no faster than
  `BattleRules.STRIKE_GAP` on the server's clock.
- Health: what the joining Titans deal in `TARGET` seconds when each player taps `EXPECT_CLICKS` a second
  (`BreachRules.health`, a dry run of the same rules), so a pair and a full lobby both win in about two minutes. If it
  is not beaten in `LEAVES` seconds it goes back through the portal unbeaten.
- Rewards, paid by the server into each player's own save (`StationRewards.resolve` and `grant`, as a wave's boss
  chest): every helper (at least `HELPER_PCT` % of its health) gets the chest; when it is beaten, the top three by
  damage also get `TOP`. Coins are counted in the player's own wave pays (`StationRewards.wavePay`); an egg is the best
  egg the player has unlocked, stored or waiting like any reward egg.
- Bosses are data (`BreachRules.BOSSES`): the Hydra is the only entry; another boss is a new entry and a model.
- Admin: `breach_now` (Admin menu, Spawn tab, "Bring the Breach now") makes it come in ten seconds. It pays as the
  hourly one does, so on a live server it gives everyone in the hub real chests: SHANNON decides whether it stays
  admin-only everywhere or becomes Studio only (like `funds`).
- New requests: `breach_tap` (an int 1 to 20) and `breach_now` (admin only). Messages to the client: `breach`
  (`name`, `joined`) and `breach_done` (`name`, `beaten`, `top`, `dmg`, `rank`, `items`). ReplicatedStorage
  attributes: `BreachAt`, `BreachBoss`, `BreachHp`, `BreachMaxHp`.

## Draft numbers (awaiting SHANNON)

| Name | Draft | What it does |
|---|---|---|
| `TARGET` | 120 s | the fight's length when everyone taps twice a second |
| `EXPECT_CLICKS` | 2 a second | the tapping the health is sized for |
| `LEAVES` | 150 s | it leaves unbeaten after this |
| `MIN_HEALTH` | 100 (was 1,000; decision 0178) | its least health |
| Hydra `swing`, `bite`, `breath`, `breathEvery` | 3 s, 35 %, 20 %, every 4th | its attacks, as shares of a Titan's max HP |
| `DOWN` | 6 s | a knocked-out Titan's time down |
| `HELPER_PCT` | 0.2 % of its health | the least damage for a chest |
| `CHEST` | 3 wave pays and 5 samples | every helper's chest |
| `EGG_PPM` | 100,000 (10 %) | the chest's chance of the player's best unlocked egg |
| `TOP` | 1st: 10 pays, 20 samples and an egg; 2nd: 6 pays, 12 samples; 3rd: 4 pays, 8 samples | on top of the chest, when it is beaten |

## Consequences

- Fact (Lune, elephant Titans trained an hour at every station): two Titans give it 19,323 health and twelve 138,480.
  Tapping twice a second beats it in 120 s; four times about 93 s; as fast as allowed (12 a second) about 54 s. A lobby
  that never taps needs about 160 s, so it leaves unbeaten at 150 s.
- Fact: an unbeaten Breach still pays every helper the chest; only the top three's prizes need it beaten.
- Assumption: three wave pays an hour is small next to a wave run's pot and a star chest (10 pays): a bonus for being
  in the hub, not a reason to stop running waves. Not measured with players.
- Assumption: a 70-stud boss and twelve Titans run on a phone. To be measured in Studio's Device Simulator.
- Hypothesis: the hourly countdown brings players to the hub; the funnel can show it (`Analytics.because` "breach").

## If rejected

Change the numbers in `BreachRules` (one place) and this table. To drop the Breach, remove `Breach.start` from
`StationsServer` and the two requests; nothing is stored in a save but what it paid.
