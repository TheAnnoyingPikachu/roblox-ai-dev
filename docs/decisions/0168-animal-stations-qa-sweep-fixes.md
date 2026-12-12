# 0168: Animal Stations: the QA sweep before the public beta, and its fixes

Date: 2026-12-12. Status: accepted (SHANNON's answers on the Workboard, 2026-12-09). Tasks: STATION-284 (batch 1);
later batches add their own sections here.

## Why

SHANNON, 8 December 2026: "i want you to rip the game apart, find everything thats wrong or unfinished. this public
beta needs to be extremely well polished".

## The sweep

It ran from 9 to 12 December: reviewers read the server, the rules and the economy, the world, the battle client
and the HUD, and played the game in Studio. 201 findings were merged into 74 cards on the Workboard's Now tab.
`docs/qa/stations-sweep-2026-12-09/RANKED.md` is the same list in fix order, and the files beside it hold every
finding with its file, line, case and smallest fix.

## SHANNON's answers (Workboard, 2026-12-09)

"Fix it as suggested" on all 67 standard cards. On the seven choices:

| Choice | Answer |
|---|---|
| Arenas | nine, one for each player, and an idle battle gives its arena back |
| The store for public saves | public players start on a fresh save store; the test saves are left behind |
| Enemies' power moves | enemies perform their power moves |
| War Drums, the Spectral coat, "starts charged" | each gets a meaning in Rumble Turns |
| Dodges and the late regions | a Great dodge takes a share of the hit; regions 8 to 10 need stat levels of about 40, 50 and 60 |
| Prices | lowered to fit 100 battles |
| The hatch reels and the wheel | re-skinned before launch |

## Batch 1 (STATION-284): the exploits and the stuck states

Seven cards, 17 findings (the farm's card also holds SRV-2, which stays open). Nothing here was run in Roblox Studio (another thread had it): the pure rules have
specs, the server and client changes were reasoned from the code, and the task file lists what a Studio check
must look at.

### Built

1. **A refused card pick leaves the hand as it was** (SRV-1, ECO-19). `RumbleRules.pick` checks every id before it
   adds a card. Spec.
2. **A wave started and left at once pays nothing extra** (SRV-3). The wait between wave fights is each player's
   own (`waitOf` in `StationsServer`), set for every member when a fight starts, shortened with the fight as before,
   and kept when the player leaves the party. A player whose wait is still running is not gathered into another
   party's wave either. A fight the team wins untouched is paid at its start only to a member who is still in the
   party with the show still on. The party keeps its `readyAt` for its arena and its next wave. No spec: all of it
   is server state (see "Reasoned, not tested").
3. **Every egg kind stands on its nest and on the rack** (WLD-3). `Ranch.eggs` no longer asks `World`'s table of
   four plain-shell colours whether a kind may stand. Eight kinds were left out by it; a save that holds one mends
   itself, since the prompt now exists.
4. **One error no longer freezes a battle, and a failed model is tried again** (SRV-5, RUM-15, RUM-16, WLD-2,
   WLD-1, WLD-4). The turn's play-out runs under `pcall` and always clears `busy` and sends its closing message; a
   model that is not there is skipped; an error in the battle's owner (`on`) no longer stops the turn from
   playing. The client sends refused dodges again after a second, twice at most. A model that failed to load or to
   build is missing for 60 seconds, then the next use tries it again; an error in a build no longer leaves its
   "loading" mark behind. A ranch's land write that throws leaves no mark, so the next call writes it again.
5. **A level banks its replay share once a day** (ECO-5). See "The daily bank" below.
6. **Four holes in the battle's rules** (ECO-13, ECO-15, ECO-16, HUD-8). A move with every press missed does
   nothing, on one foe or on all. While a battle is live the server refuses `team`, `train` for a team animal and
   `stop` with `in_battle`; `bank` and `settle` no longer ask for a team. The same item twice is one item
   (`RumbleRules.new`). A third item says "Two items at most: tap one to put it back", and each item has its effect
   under its name (`RumbleRules.ITEMS[id].about`). Specs for the three rules.
7. **Buttons look at the server's answer** (RUM-23, SRV-12). NEXT LEVEL, AGAIN, LEAVE, WAR MAP, x2 and SKIP say
   why on a refusal and leave the screen as it was (the picks stay picked, x2 turns gold only on a yes).
   `campaignStart` and `waveFight` end the player's battle only after the checks that can refuse.

### The daily bank (a change to the economy and to the save)

SHANNON's rule stays: each won level banks its replay share at once. New: a level's replay share is banked at most
once a UTC day for each level of each region for each player. A second win of the same level that day banks
nothing. The first clear's settlement when the boss falls and the chest are as they were, so a region cleared for
the first time still pays exactly ten first clears when it took several runs that day (spec); a run on an earlier
day adds the shares it banked then, as any replay does.

- The day is the server's: `StationRewards.day(os.time())`, captured before the save change.
- The save holds `banked = { day, list }`: the numbers of the battles banked on `day`. `bank` starts the list
  again on a new day; `sanitize` keeps whole numbers from 1 to 100, each once, so it cannot grow past 100 entries.
- `StationProgress.VERSION` stays 9. Its rule is for content an older server would strip from a save (species,
  variants, eggs, coats, upgrades, stations, cards: the spec's list). An older server that strips `banked` loses
  one day's record and nothing a player owns, and raising the version sends away players placed in an old server.
  A save from before has no `banked` and loads with none.
- `RumbleCampaign.bank(p, stage, level, day)` takes the day (a changed signature) and returns a pay of zeros with
  `already = true` when the level was banked earlier that day. `RumbleCampaign.banked(p, n, day)` is new, for the
  War Map.
- The HUD says so: the War Map's pay line shows 0 coins and 0 XP and reads "banked today: it pays again in 5h" (with
  what the boss still adds for a first clear), the level-won panel reads "Already banked today: it pays again in 5h" in
  place of "Banked: ...", and the launch panel says "Each level you win pays at once, once a day." (the cleared
  region's panel likewise)

What the farm is worth after it: level 1 of a region once a day, the same as every other level.

### Remote contract

- New refusal `in_battle` from `team`, `train` and `stop`.
- The "rumble" message's `note.banked` may carry `already = true` with zeros.
- `wave` answers `busy` while the player's own wait runs, also after they left their party.
- `rumble_campaign` and `wave`, when refused for the save, the region or the wait, leave a live battle and its
  run alone.

### Readings of a suggestion

- SRV-3 said to keep the wait "per player, not per party". The party's `readyAt` stays as well, because the
  arena's hold and the boon vote's delay read it; the player's own wait is what `wave` checks. Not in the finding:
  `muster` skips a player whose wait is running. Without it, players taking turns to host would each be paid by the
  others' fights while their own wait ran.
- WLD-3 asked for a spec or an assert that every egg kind can stand. `StationAssets.spec` already checks a still
  model for every `StationConfig.EGGS` id, and `Ranch.eggs` now has no table a kind can be missing from, so
  nothing was added.
- ECO-15 named `team` and `train`. `stop` is refused too: it walks an animal back on to the team.
- ECO-16 said to skip the item in the server's `rumbleItems`. It is in `RumbleRules.new` instead, where a spec
  can hold it and both ways into a battle pass through.
- SRV-12: in `campaignStart` the battle ends before the arena is asked for, not after. A player in a battle holds
  an arena, which is the one the new battle takes; asked for first, a full house would refuse them. The checks
  that can refuse (the save, the region, the team) come before.
- RUM-15 named the battle's owner (`on`) running between the rules and the show. It is under `pcall` too: an error
  there is logged and the turn plays; a level's pay may then be missing, which the log says.
- HUD-8: the effects are small lines under each item button. The column grows by about 90 units and scrolls when
  the screen is short.

### Reasoned, not tested

- SRV-3: `waveFight` sets `waitOf` for every member before `WaveShow.run` yields, so a second `wave` during the
  walk-in or after `wave_done` answers `busy` until the fight's own time plus four seconds has passed. `wave_done`,
  `home`, `visit` and `travel` all clear the show and leave the party, so the start's pay finds either no show in
  the arena or a player out of the party. A start that fails clears the wait: nothing was fought or paid.
- SRV-5 and RUM-15: every `return` in the play-out is for a battle that is gone, which `L.token ~= token` still
  catches after the `pcall`; anything else falls through to `busy = false` and the closing message.
- SRV-12: with no live battle `rumbleOut` does nothing, so nothing can be thrown away by a refused start; with one,
  the only refusals left after it are the arena's, and the battle's own arena has just come free.

### Not done

- The server's clock on a turn (SRV-2) and the server judging the presses (SRV-6): later tasks. Until then a
  script still wins a level in seconds, and the daily bank is what caps its pay.
- `visit` and `travel` still leave a Rumble battle standing (SRV-4, a later batch). The HUD offers neither during
  a battle; a hand-made request that does it finds `team`, `train` and `stop` refused until the battle is left.
- Three refused dodges in a row still leave the battle waiting with only LEAVE.
- The `wave` request itself stays until the waves retire.
