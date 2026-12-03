# 0159: The Fishing Hole, a fishing minigame and its ranch upgrade

Date: 2026-12-03. Status: proposed (built on the branch; SHANNON approves the numbers at the checkpoint). Tasks:
STATION-249 (rules and save), STATION-250 (the jetty on the map and its models), STATION-251 (the minigame).

## Context

SHANNON loved the fishing idea on the Workboard's mini-game list with the note "fish for eggs and items instead", and on
3 December 2026 asked: "make a concept on the current single player map for a fishing hole and then make a fishing
minigame and give it upgrades that make it look better and increase your fishing minigame power and stuff". The concept
is the Workboard's Fishing Hole section (cards `fh_*`): where it stands, its six looks, how it plays, the catches and the
upgrade.

## Decision

- **Where:** a jetty on the oasis pond's bank nearest the homestead, 84 studs from the pond's middle towards the
  homestead's (`ValleyMap.FISH`: about 216 studs out at 135 degrees), its front to the homestead and its jetty out over
  the water towards the pond's middle. The bank round it is cut level (never filled, so the pond keeps its depth) and a
  short path leads to it from the ring road (`ValleyMap.FISHWAY`, for its look). The pond's water is raised from 12 to 2
  studs under the homestead (`ValleyMap.POND.water`), so the jetty stands low over deep water; the lagoon's stays.
- **The upgrade:** `fishing`, "Fishing Hole", in `StationConfig.UPGRADES`, gives fishing power in percent:

  | Level | 0 | 1 | 2 | 3 | 4 | 5 |
  |---|---|---|---|---|---|---|
  | Power, % | 100 | 130 | 160 | 190 | 220 | 250 |
  | Cost | free | 600 | 3,500 | 18,000 + 10 samples | 90,000 + 40 | 450,000 + 150 |
  | Bait bucket | 3 | 4 | 5 | 6 | 7 | 8 |
  | Reel zone, % of the bar | 26 | 27.8 | 29.6 | 31.4 | 33.2 | 35 |

  Power gives a bigger bucket (3, and one more every 30 power), a wider zone on the reel bar (`FishingRules.reel`) and
  luckier catches (a catch is (power / 100) ^ ((tier - 1) / 2) times likelier, then all are scaled to add up to one).
  Every level has its own look (decision 0144), from a few rotten planks at 0 to a gold-trimmed pier at 5: the models
  `home_fishing_1` to `_6` (`tools/blender/stations/scenes/fishing_hole.py`). It is in the Ranch menu's Earnings group.
- **Bait:** a cast takes one bait. One comes back every 10 minutes (`FishingRules.REFILL`) up to the bucket, on the
  save's `fish` clock (a number: a new save's 0 is a full bucket). About six casts an hour, plus a full bucket.
- **The catches** (eggs and items, never fish), rolled by the server at the cast; coins in wave pays (what the next new
  wave pays, at least 40), rounded down:

  | Catch | Gives | Tier | Chance at power 100 |
  |---|---|---|---|
  | Coin Pouch | half a wave's pay | 1 | 40% |
  | Meadow Egg | a Meadow Egg | 1 | 15% |
  | Sample Jar | 2 samples | 2 | 15% |
  | Training Charm | training x2, 10 minutes | 2 | 10% |
  | Hatching Charm | hatching x2, 10 minutes | 2 | 10% |
  | Coin Chest | 3 wave pays | 3 | 6% |
  | Lost Egg | the best egg unlocked | 4 | 3% |
  | Sunken Treasure | 8 wave pays and 8 samples | 4 | 0.9% |
  | Golden Egg | a Golden Egg | 5 | 0.1% |

  Eggs go to the egg storage or wait in the rewards list, as the planners' do (`StationRewards.grant`); a cast is
  refused while there is no room for one more egg.
- **The minigame** (`HudFishing.luau`): the prompt at the end of the jetty (tag `Fishing`) casts; the bobber bobs for 2
  to 6 seconds (rolled by the server) until a bite; a press within a second hooks it; then the reel bar: holding lifts
  the player's zone, letting go drops it, and the bar beside it fills while the zone covers the catch (which darts about
  faster the higher its tier) and empties while it does not. The zone starts round the catch and the bar 40% full; full
  lands it, empty loses it (an empty-from-full takes 6 seconds at power 100, 9 at 250). The player is held still while
  the line is out.
- **Remotes:** two new actions. `fish_cast` (no arguments): refused `fish_far` unless the player's character is within 14
  studs of the end of their own ranch's jetty, `no_bait`, `eggs_full`; on success the save loses a bait and the
  server sends the `fish` message `{ bite, tier, power }`. `fish_land` (no arguments): pays the catch rolled at the cast
  and sends `fish` `{ caught, items }`; refused `fish_none` (no cast), `fish_early` (sooner after the bite than a
  perfect reel could land it, `FishingRules.minReel`, less half a second) and `fish_gone` (more than a minute after the
  bite). A refused land drops the cast.

## Consequences

- Fact: the server decides what is caught and pays it; the client only says when the reel is done. It cannot see the
  reel, so a changed client could land every catch it hooks: it gains the catches a fair player would lose, never more
  catches (bait limits them) or better ones (the roll is the server's).
- Fact: at power 100 a cast is worth about 0.45 wave pays in coins on average, plus a 15% Meadow Egg, a 3% best egg and
  the charms; at six casts an hour about 2.7 wave pays an hour. Assumption: that tops up a day without out-earning the
  waves; not playtested.
- Fact (simulated, not playtested): a player who reacts a quarter second late and eases off ahead of the catch lands,
  at power 100, the tier 1 catches nearly every time, tier 3 about half the time and the Golden Egg's tier 5 about 1
  in 10; at power 250 nearly every catch. The first draft (a 20% zone, the bar a third full, 4 seconds to empty) landed
  even tier 1 under 1 time in 5 at power 100, so it was eased before review.
- Fact: saves need no migration: `sanitize` reads a missing `fish` as 0 (a full bucket) and gives the new upgrade level 0.
- Fact: the content check (decision 0121) asks for `StationProgress.VERSION` 8, since an upgrade is new content: a
  server on version 7 would drop its level from a save. Decision for SHANNON: approve raising it, as for the War Camp.
- Fact: the pond is deeper under its new face (the bed is where it was); the meadow's little pond in the homestead is
  not this one and is unchanged.
- Open, for SHANNON: the numbers above, the catches' list, and whether bait should also be sold or won (not built).
