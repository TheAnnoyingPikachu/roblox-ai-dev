# 0179: Animal Stations: the weekly tower

Date: 2026-12-13. Status: accepted (the owner asked for the whole idea list built). Numbers are a first guess.
Task: STATION-314.

- A card on the War Map, open once region 1's boss has fallen. No new foes and no new curve: it is the campaign's
  battles back to back, health and hand carried over, with the usual choice between levels, until the team falls or
  region 10's boss does (floor 100).
- A climb starts at the region under the highest the player may start, so nobody replays the easy floors. A floor's
  number is its battle's number, so every player's "floor 37" is the same fight.
- Own team, own deck, no items. Nothing is banked for a level and nothing is kept: leaving ends the climb, and the
  floors already won still count.
- Rewards: every fifth floor pays twice that battle's first-clear coins, once a week each.
- The week runs Monday to Sunday (UTC). The top three of the week show on the card. Each week has its own ordered
  data store (`StationsTower2_<week>`), so the data-erasure runbook lists it.
