# 0168: Animal Stations: the QA sweep before the public beta, and its fixes

Date: 2026-12-12. Status: accepted (SHANNON's answers on the Workboard, 2026-12-09). Tasks: STATION-284 (batch 1),
STATION-286 (batch 2); later batches add their own sections here.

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

## Batch 2 (STATION-286): a battle of your own, and nothing leaks into or out of it

Five cards, ten findings (SRV-4, ECO-1, RUM-1, WLD-17; WLD-18; RUM-14, PLAY-30, WLD-13; HUD-27 of its card, whose
other four findings stay open; WLD-11), and one thing batch 1's fixer found. SHANNON's choice for the arenas: "Nine
arenas, and an idle battle gives its arena back". Nothing here was run in Roblox Studio (another thread had it):
the two pure rules have specs, the rest was reasoned from the code, and the task file lists what a Studio check
must look at.

### Built

1. **Nine arenas, one for each player** (SRV-4, ECO-1, RUM-1, WLD-17). `ArenaRules.COUNT` is `LobbyRules.PLAYERS`
   (it was 4), and `World.ARENAS` has five more frames north of the four, at (-2300, -5000), (2300, -5000),
   (0, -5800), (-2300, -7400) and (2300, -7400): WLD-17's places. The loops that were there build the rest: the
   battlefield, its stand and gate marks (`Arena` 1 to 9), its unseen walls. Specs: the count against the player
   count, and one arena free when every other player holds one.
2. **An idle battle gives its arena back.** A campaign or admin battle with no accepted turn, dodge or pick for
   five minutes (`ArenaRules.IDLE`, 300 seconds; the clock starts with the battle) is ended by the server as
   leaving the game ends it: `campaignKeep`, then `Rumble.stop`. The run is kept for the hour and resumes from the
   level being played; a card pick left open is made first, as when leaving. The battle's screen closes, a message
   says "No move for five minutes, so your battle ended. Your run is kept for an hour: start the region again to go
   on." (the second sentence only when a run was kept) and stays ten minutes, and the player stands before the
   portal as after LEAVE. A loop in `StationsServer` looks every ten seconds. Spec for the rule.
3. **`visit` and `travel` end a Rumble battle** as `home` does (`rumbleOut`: a campaign run is dropped, like LEAVE).
   And `muster` no longer gathers a player who has a Rumble battle, wherever their character stands: that is what
   closes the gap batch 1's fixer found for a character moved by a script, which no teleport request passes through.
4. **The first arena is closed like the others** (WLD-18). Its unseen wall now runs across the road too, 350 studs
   past the Moon Gate. The portal, its ring and the place players are put back to are on the hub's side.
5. **A character reset in a battle** (RUM-14, PLAY-30, WLD-13). A character that spawns while its player has a
   Rumble battle is put on the battle's spot (`Rumble.spot`), not on the ranch. When a battle closes the HUD sets
   the camera's subject to the character's Humanoid. The five teleport places (`toRanch`, `toPortal`, `home`,
   `visit`, `travel`) go through one helper, `moveTo`: it loads the place, then moves the character only if it is
   still the one that asked; `home`, `visit` and `travel` answer `loading` if it is not.
6. **Walking and prompts during a battle** (HUD-27). The world's prompts do nothing while a battle or the intro is
   on. The character's walk and jump are set to nothing every frame a Rumble battle's screen is open, a character
   that respawns in it too, and given back when it closes.
7. **Players ten to twelve** (WLD-11). The server's note says 9. A player who joins when every ranch has an owner
   is kicked with "This server is full. Please join again to play in another." and nothing is loaded for them.
8. **A wave show cleared during its walk-in** (found by batch 1's fixer). `waveFight` looks whether the show is
   still in the arena when `WaveShow.run` returns. If it is not (the host left the game, or left the fight), no
   fight ran: the arena is not marked as the party's, no loan is used, nobody is told a wave began, and whoever is
   still in the party has their pot paid and is sent back to the portal, with no wait.

### What it costs in parts

Counted by running `Battlefield.build` under Lune on its Roblox instances (a stand-in for `Random`, so a draw that
decides whether a part stands may fall a few either way): the first battlefield is 4,646 parts, 56 PointLights and
32 Fires; each other is 3,988 parts, 43 PointLights and 22 Fires. Five more are 19,940 parts, 215 PointLights and
110 Fires, and 19 more unseen wall parts. All nine battlefields are 36,550 parts on the server, built at start
with no yield. A client still holds only the arena it stands in: a battlefield is 2,200 studs wide and reaches
1,160 north and 836 south of its frame, the frames are 2,300 studs or more apart (over twice the streaming radius),
and no two overlap (the nearest are 100 studs apart side by side and 404 end to end).

### Remote contract

- The "rumble" message's `closed` may carry `why = "idle"`.
- `visit` and `travel` end the player's Rumble battle and drop its campaign run, as `home` and `rumble_leave` do.
- `home`, `visit` and `travel` answer `loading` (they threw) when the character was reset while the place loaded.
- A player with no ranch free is kicked as they join.

### Readings of a suggestion

- **The intro's battles are not ended for idling.** SHANNON's worry was a new player refused an arena. With an
  arena for each player that cannot happen: a player holds one arena at most (their battle, or their party's
  fight), so with nine players eight at most are held by others. An idle lesson therefore takes nobody's arena,
  and ending it would leave a new player with no battle, no card and a hidden HUD. Only campaign and admin battles
  end.
- **Who gets which arena is still `ArenaRules.pick`.** WLD-17 ends with "give each player the arena of their
  ranch's number", once the waves are retired. They are not: a wave party of three shares one arena. Counting
  gives the same promise without it, and it rests on nobody holding two arenas, which `muster`'s new line and
  `visit` and `travel` keep.
- **The clock counts `rumble_again` too**, not only a turn, a dodge and a pick: it is a move the player made.
- **Told why with a toast** that stays ten minutes, since the player is away when it happens.
- **"Sent on" is a kick** with the message, as WLD-11 suggests. It only runs when Max Players is set above 9.
- **WLD-13's helper also refuses a new character.** The finding asked for a nil check. A character that respawned
  while the place loaded is left to its own spawn's move, so the two no longer race.
- **HUD-27's guard covers every prompt for the whole intro**, as suggested, also the moments between its battles.
- **In 8, the others' wait is cleared** and the leaver's is kept (batch 1, SRV-3): the others never had a fight.

### Reasoned, not tested

- Nobody holds two arenas. A Rumble battle starts only after `partyOf` is checked (`in_run`) and after the
  player's own battle and show are ended; a wave fight calls `rumbleOut` first; `muster` skips a player with a
  battle. A finished fight's result holds nothing (`arenaTo`), and a party picking its boon holds its one arena.
- The idle loop is started before `saves` is set, further down the script; it reads `saves` only for a player with
  a campaign battle, who has a save, and its first pass is ten seconds later.
- A kicked player has no ranch, no save session and no battle: every line of `PlayerRemoving` and of the save's
  `beforeFinish` already did nothing for such a player (the old code left them in the server like that).
- The first arena's wall is at z = -610; the portal is at -260, `World.arenaGate` at -218, a wave team's players at
  -912 and a Rumble player's spot at -901: both sides of it are where they should be.

### Not done

- An arena by ranch number, and deleting `freeArena`, `arenaTo`, `heldBy`, `showTo` and `makeWay`: when the waves
  retire.
- No warning before an idle battle ends, and no card that waits for a tap: a player back after more than ten
  minutes sees no message.
- A tenth player is not teleported to a fresh server. With Max Players above 9 Roblox may offer the same server
  again. SHANNON sets Max Players to 9 in Creator Hub, and then it never runs.
- The prompt's pill is still drawn in the intro and does nothing when pressed.
- A character reset in a wave fight (the old real-time fights) still goes to the ranch.
- After 8, the players left behind read "Another party took the field: your run is banked", which is not why.
- The other four findings of HUD-27's card (HUD-28, PLAY-33, PLAY-8, RUM-9).
