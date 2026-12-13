# Animal Stations: erasing a player's data

What to do when Roblox sends a "Right to erasure" request for a user of Animal Stations (decision 0121,
answer 35). Deleting player data needs SHANNON's approval (CLAUDE.md rule 7); this says what to delete.

## Store names: work them out, every time

A store's name is `StationConfig.store(<base>)` plus a suffix. **Delete from every set and every suffix**: the old
sets were kept on purpose (decision 0160), so they still hold data.

- Set: set 1 is the bare base name; from set 2 the number is added. `StationConfig.SAVE_SET` is the newest, so the
  sets to clear are 1 to `SAVE_SET`. Today `SAVE_SET = 2`.
- Suffix (`Saves.suffix`): none in the public universe (`StationConfig.PRODUCTION_UNIVERSE`, decision 0181), for
  every store; `_studio` for Studio testing; `_staging` for saves made before that was published.

So today `StationsProfile`, for example, means `StationsProfile`, `StationsProfile2`, and each of them with
`_staging` and with `_studio`.

## Where a player's data is

| Store (base name) | Key | What |
|---|---|---|
| `StationsProfile` | `player_<UserId>` | the whole save: coins, animals, eggs, upgrades, goals, receipts |
| `StationsTrades` | `player_<UserId>` | the player's own trade ledger: their sides of recent trades |
| `StationsBestWave`, an OrderedDataStore | `<UserId>` | the player's best wave, for the hub's top-100 board (decision 0129) |
| `StationsTower`, an OrderedDataStore a week: `StationsTower2_<week>` | `<UserId>` | the player's best tower floor that week (decision 0179) |
| Other players' saves (`trades.log`) and trade ledgers | inside `player_<OtherId>` | the player's **display name** as the trade partner (`with`), and the animals' names |

- Fact: analytics events are aggregated by Roblox and carry no data we store.
- Fact: nothing else is stored: no other OrderedDataStore, no MemoryStore or outside service (checked 2026-11-27).

## Steps

1. **Read the request** in the Roblox messages to the experience owner. It gives the UserId and the experiences.
2. **Delete the save, the ledger and the board entry** with the Open Cloud DataStore API or the Creator Hub's data
   store tools, in every universe the game runs in: `StationsProfile` and `StationsTrades` key `player_<UserId>`,
   and `StationsBestWave` key `<UserId>`, in every store name worked out above; then the key `<UserId>` in every
   `StationsTower…_<week>` store the data store tools list (one a week since the tower opened).
3. **Partners' trade logs:** the display name stays in other players' `trades.log` and ledgers. A save keeps its
   newest 40 trades (`StationProgress.TRADE_LOG`), so it falls out in time; if the request needs it gone now, a `sanitize`
   change that blanks `with` in entries naming that player is the way (shipped as an update, SHANNON approving).
   Trading is off at launch (`StationTrade.ON`), so these logs are empty unless it was on in the beta.
4. **Confirm** within the time Roblox gives, and note the date and UserId in the task of the request (no other
   personal details in the repo).
