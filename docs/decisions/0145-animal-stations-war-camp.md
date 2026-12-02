# 0145: The War Camp, three ranch upgrades for wave fights

Date: 2026-12-02. Status: accepted (SHANNON). Task: STATION-226.

## Context

The ranch upgrades (decisions 0034, 0072) make the ranch faster at training, hatching and earning; only the Titan's Den
touches a wave fight, and only the Titan. SHANNON was shown three upgrades for the whole team, together the War Camp, and
said on 2 December 2026: "love it all, go ahead and implement it all".

## Decision

- Three upgrades in `StationConfig.UPGRADES`, each with levels 0 (not bought) to 5, base 100:

  | Upgrade | Gives | Level 1 | 2 | 3 | 4 | 5 |
  |---|---|---|---|---|---|---|
  | Armory (`armory`) | the team's attack, % | 105 | 110 | 116 | 123 | 130 |
  | War Banners (`banners`) | the team's max HP, % | 105 | 110 | 116 | 123 | 130 |
  | War Drums (`drums`) | power attack charge speed, % | 110 | 120 | 130 | 140 | 150 |

- Prices are the Brooder's for every one of the three: 1,000 coins; 5,000; 25,000 and 10 samples; 120,000 and 50;
  500,000 and 150.
- They act only in wave fights, decided on the server: `StationProgress.fighters` puts the owner's values (`camp`) on the
  copies of the animals that fight, and `BattleRules.fighter` multiplies damage, HP and the meter's gain by them. In a
  shared fight each member's animals come from their own save, so each member's War Camp reaches only their own animals.
- The Ranch menu shows them as a fourth group, War Camp, without pictures for now. The ranch has no buildings for them
  yet: models and pictures come later, on this task's branch.

## Consequences

- Fact: at level 0 nothing changes: `fighters` returns the saved animals themselves, as before.
- Fact: the War Camp applies to every animal that fights for its owner, the Titan too; the Titan's Den comes on top.
- Fact: attack and HP are multiplied before the group bonuses (pack, solitary) and a run's boons, which multiply on top.
- Fact: saves need no migration: `sanitize` gives an upgrade a save does not have level 0.
- Fact: the content check (`StationProgress.spec`, decision 0121) asks for `StationProgress.VERSION` 7, because three
  upgrades are new content: a server on version 6 would drop their levels from a save it loads.
- Decision: SHANNON approved raising it to 7 (2 December 2026, "go ahead"). It is the content version every release that
  adds content raises (as #97 did); no save is migrated, and a save without the War Camp starts it at level 0.
- Assumption: the menus' power numbers (`BattleRules.powerOf` on the client) leave the War Camp out; they are estimates
  and no fight reads them.
- Assumption: the sum of all upgrade levels, which brings the ranch's extras (benches, lanterns and so on), now counts
  the War Camp's levels too, so they come a little sooner for a player who buys it.
- Hypothesis: at the Brooder's prices the War Camp makes the steep waves after 100 easier to reach; the run simulation
  of decision 0107 has not been run again with it.

## If rejected

Revert STATION-226: the three upgrades, their effect in fights and the menu group go; a save that bought levels keeps
them unread (`sanitize` drops unknown upgrade ids on the next load) and the coins are not refunded.
