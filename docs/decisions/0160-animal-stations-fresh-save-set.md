# 0160: Animal Stations: a fresh start for every save, by raising a number

Date: 2026-12-04. Status: accepted (SHANNON asked for the wipe). Task: STATION-252. Data change (rule 8).

## Context

SHANNON, 2026-12-04: "can you wipe all existing playdata saves for a fresh playtest experience", after version 15
went on the test place (universe 10778849796).

- Fact: the game keeps three stores, each with the kit's suffix (`_staging` on the test place, `_studio` in Studio):
  `StationsProfile` (every save), `StationsTrades` (the trade ledger, decision 0099) and `StationsBestWave` (the
  best-wave board, decision 0129).
- Fact: the trade ledger has to go with the saves. A login applies any recent ledger side the save lacks
  (`healTrades`), so fresh saves beside an old ledger could get old animals back.
- Fact: nothing is on sale for Robux yet (every `StationConfig.PRODUCTS` entry has no product id), so no save holds
  a paid purchase.
- Fact: deleting the entries needs an Open Cloud key with data store scopes (the only key is the publish key in
  GitHub's secrets, without them) or Studio with API access on the test place. And a server still running the old
  version would write its players' saves back after the delete.

## Decision

- `StationConfig.SAVE_SET` (2) and `StationConfig.store(name)`: every store the game opens is named through it, which
  adds the set's number from set 2 on (`StationsProfile2_staging`, `StationsTrades2_staging`,
  `StationsBestWave2_staging`). Set 1 is the first names.
- The wipe is raising the number: every player starts from nothing, and the board and the ledger start empty.
- Nothing is deleted. The old stores stay as they were (the new set never writes to them), so setting the number
  back brings them back.

## Consequences

- Servers still running the old version keep the old stores until they are restarted, so nothing they write reaches
  the new set. Restart them (Creator Hub > Servers) after publishing, so every tester is on the new set.
- Studio's `_studio` saves start fresh too.
- Analytics counts a returning tester's first join of the new set as a new player's.
- A later wipe is the same change: raise the number and publish.
