# 0168: Animal Stations: the QA sweep before the public beta, and its fixes

Date: 2026-12-12. Status: accepted (SHANNON's answers on the Workboard, 2026-12-09). Tasks: STATION-284 (batch 1),
STATION-286 (batch 2), STATION-287 (batch 3); later batches add their own sections here (batch 6, the numbers:
STATION-290).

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

## Batch 3 (STATION-287): the server judges every press and times every turn

One card and its neighbours, nine findings: SRV-6 (both halves), SRV-2 (the clock; its replay pay was capped by
batch 1's daily bank), SRV-14 and RUM-25 (the battle's part), RUM-2, RUM-17, PLAY-1, RUM-6, RUM-22. This is the
change `StationConfig.RUMBLE_OPEN` was waiting for; the switch itself is not flipped here. Nothing here was run in
Roblox Studio (another thread had it): the judging is a pure rule with specs, the server and client around it were
reasoned from the code, and the task file lists what a Studio check must look at.

### The design

A turn's presses are a list of rings (`RumbleRules.rings`: a Tap, a Stop, a combo or a mash each; the Legion's
turn is `dodgeRings`). One pure walker judges a list: `judging`, `open`, `input`, `settle`, `finish`. The server
runs it and its grades are the only ones the battle ever sees. The client runs the same walker on the same times,
only to show a grade at once.

Who stamps what:

- The client stamps the moment it opens a ring and the moment each key or finger goes down, both with
  `Workspace:GetServerTimeNow()` (the clock the two share), and sends each as it happens.
- The server notes when each message arrives on its own clock, and asks its own measure of the player's delay
  (`Player:GetNetworkPing()`, the round trip). It believes a stamp only between `arrival - allowance` and
  `arrival` (`RumbleRules.believed`); a stamp outside is moved to the nearer end. So a grade is never worked out
  from client numbers alone: both ends of every interval are held by the server's clock.
- The allowance is `min(0.45, ping / 2 + 0.15)` seconds (`RumbleRules.allowance`, `TIMING.lag` and
  `TIMING.jitter`): the one-way delay the server measured, plus 150 ms for jitter and for the two clocks'
  disagreement, and never more than 450 ms. A phone on 150 to 250 ms each way is believed 300 to 400 ms back.
- A ring opens no sooner than 0.1 s (`TIMING.gap`) after the one before ended, whatever its stamp says. A ring
  nobody opens, or one skipped, is a Miss that takes its full length (a Tap 1.18 s, a Stop 1.38 s, a combo 2.5 s,
  a mash 2 s). A power card's rings run only if the server's own chain reached the card's need.
- `finish` is the clock on a turn (SRV-2): it refuses `early` while a ring is running, and while rings that were
  never opened would still be running. A turn cannot be answered sooner than its presses take.

What a turn takes at the least: a Tap cannot score before its Good window opens, 0.62 s after its ring (0.82 s for
a Perfect); a Stop 0.82 s (1.02 s); a mash always runs its 2 s; then 0.1 s to the next ring. Four Perfect Taps are
3.6 s, less the allowance a ring (see "What a cheat can still do"). A turn answered faster than that is a turn of
Misses, which does nothing (batch 1, ECO-13). The Legion's dodges are a phase of their own with the same clock.

How x2 and SKIP fit: they change only `hold`, which paces the play-out of a turn already resolved (`show` in
`Rumble.luau`); nothing is judged there. The press phase and the dodge phase are never open during a play-out, and
their rings run at their own length whatever the speed is. The dodge phase's clock starts when the play-out ends,
so SKIP brings the dodges sooner and makes none of them shorter.

What the player sees:

- Their own grade at once, as before. If the server judged the press otherwise, the server's word pops over it a
  moment later and the chain is corrected. Before a power card the client waits (a second at most) for the
  server's grades of the rings so far, so the card fires or is wasted as the server has it.
- **With bad jitter**: a press whose message reaches the server more than the allowance after the finger went
  down is judged as later than it was. The screen shows PERFECT, then GREAT, GOOD or MISS over it. The server
  also takes that ring to have ended later. The screen leaves 0.3 s between rings and the server asks for 0.1 s,
  so the next ring is untouched unless the press was taken more than 0.2 s late; past that the next ring starts
  later on the server than on the screen (0.08 s at most for a press made on its mark) and a press on it reads
  that much early. A press is never judged earlier than it was made (but for the few milliseconds the two clocks
  can differ), and a slow but steady line loses nothing: only spikes above 150 ms over the player's usual delay
  cost a grade.

### The wire, before and after

| | Before | After |
|---|---|---|
| The plan | `rumble_turn(plan, grades, mash)`: resolved at once with the client's grades | `rumble_turn(plan)`: checked, opens the press phase; refuses `pressing` while one is open |
| A press | not sent | the `Press` RemoteEvent in `StationsRemotes`: `(ring, what, time)`, `what` = `"open"`, `"press"`, `"up"`, `"down"`, `"left"`, `"right"` or `"end"` (the ring ran out on the client: no key, it only lets the server's clock close its own) |
| The end of the presses | (the same request) | `rumble_done(sent)`: `sent` is how many `Press` messages the client fired this phase; refuses `early` until they have all come and `finish` agrees, `phase` when none is open |
| The dodges | `rumble_dodge(grades)` | gone: the dodge phase opens on the server when the turn has played out, takes `Press` messages and ends with `rumble_done` |
| The server's grades | none | the "rumble" message with only `judged = { { ring, grade }, ... }` |
| The battle | whole, twice a turn: `seed`, `deck`, every wave of the level, `pays`, `start`, `began` | `RumbleRules.public`: `seed = 0`, `deck`, `pays` and `start` empty, `began` nil, `waves` emptied but its count; once a turn (the message with a turn's events carries no battle) |
| The profile | `run.seed` | `run` without `seed` |

`Press` is an event because a mash is faster than the router's four requests a second and because events keep
their order. A request may overtake an event, which is why `rumble_done` carries the count. The server reads at
most 60 `Press` messages a second from a player; past that a message is counted and not read. The pure functions
`encodeGrades` and `decodeGrades` are deleted: nothing may send a grade.

### What the client is no longer told (SRV-6, SRV-14, RUM-25)

- The seed. `Rumble.start` draws it from `Random.new()` (it was the clock's second plus a counter), and gives the
  battle a new one before every step that draws: a turn's resolve, the dodges', a card pick, a restart. The rules'
  generator has 31 bits, so one seed for a whole battle could be searched out from the draws a client sees.
- The press patterns need a seed on both sides (which arrows a combo asks for). They have their own,
  `battle.keys`, which is sent and from which nothing else is drawn.
- The deck (the cards not dealt yet) and the level's coming waves. The HUD reads only how many waves there are.
- A kept run's seed (`StationProgress.public`). The save still stores one, so the save's shape is unchanged; a
  resumed level gets a new seed and so new waves and targets (it replayed the same ones before).

### On the phone and at the first mash

- **A press counts when the finger lands** (RUM-2). The pad's arrows, PRESS and the mash button act on
  `InputBegan`, as the old fights' press cards do.
- **A tap anywhere on the press stage is a press** (RUM-17), a click too. One finger is one key: a tap on an arrow
  that lies over the stage is that arrow only.
- **A lesson's mash starts at its first press** (PLAY-1). In a paid battle a mash starts with its ring as before:
  a late start costs the time lost and nothing more, since a mash is graded by its count.
- **A hand still mashing does not miss the next ring** (RUM-6). A timed ring drops any press in its first 0.3 s
  (`TIMING.early`; less on a dodge so wide that its Good window opens sooner). The screen also leaves 0.3 s
  between rings.
- **RUMBLE! fills at 14 presses** (RUM-22): `RUMBLE_MASH` is `MASH.perfect`. This is a balance change: 14 presses
  now give the x2 the menu forecasts, where they gave x1.47 and the forecast assumed 30.

### Remote contract

The table above. Changed signatures: `Rumble.turn(player, plan)`; `Rumble.press` and `Rumble.done` are new;
`Rumble.dodge` is gone; `RumbleRules.new` always seeds from its argument (a resumed run's kept seed is not used);
`Battle.keys` is new. No change to the save's schema or to any pay.

### What a cheat can still do

- **A script that sends each press at the right moment scores Perfect.** The server cannot tell a script from a
  steady hand. What it can no longer do is skip the time: each Perfect takes as long as it takes a person, and
  batch 1's daily bank caps what a level's replay pays.
- A changed client can date a press up to the allowance earlier than it was made (0.15 s plus half its measured
  delay, 0.45 s at most), and open each ring that much earlier than its message. It gains a late press judged as
  on time, and about that much off each ring.
- A combo has no least time: three right arrows the moment the ring opens are a Perfect, and the arrows are
  known from `keys`. A mash's 14 presses can be sent at once; the ring still takes its 2 s.
- It still knows what the screen shows: its hand, the foes standing, the Legion's queued hits, this turn's press
  patterns.
- It can answer a turn fast with wrong arrows (a Miss each after 0.3 s). That turn does nothing and the Legion
  hits in full.

### Reasoned, not tested

- The client and the server give the walker the same calls in the same order: `open` with the stamp sent, each
  key with its stamp, and `settle` with the time of `"end"`. The spec "gives a slow phone with jitter the grades
  its own screen showed" plays a turn through both with 150 to 250 ms of delay.
- `rumble_done` cannot close a phase before its last press is in: the server counts every `Press` message of an
  open phase, also one over the rate cap or with a wrong type, and waits for `sent` of them.
- The dodge phase is set before `busy` is cleared and before the closing message is sent, in one step with no
  yield, so the client's first dodge message always finds it.
- A message for a phase that is not open, or during a play-out, is dropped and not counted; the client sends
  none there.
- The intro's scripted battles: a lesson's ring that ran out untouched opens again on the server as on the client
  (`again`, only when the battle is scripted); they pay nothing. The old wave fights do not use any of this.

### Not done

- `RUMBLE_OPEN` is still false. What still stands before the flip: a Studio check of this batch (the task file's
  list), on a phone or with the network simulator too; then `StationConfig.RUMBLE_OPEN = true` and
  `tests/StationIntro.spec.luau`'s line that expects false. The switch has four readers (`campaignStart` and
  `intro` in `StationsServer`, `HudIntro`, `HudWaveMenu`) and none needs a change.
- SRV-14's other half, the profile message once a frame: other code, left for its own task.
- No rate cap on a mash and no least time on a combo (see above).
- No server timeout on a press phase: a client that opens one and goes quiet holds its battle until the idle rule
  ends it (five minutes). If a client loses track of an open phase (a script error mid-turn), `rumble_turn`
  answers `pressing` and only LEAVE or AGAIN gets out.
- A gamepad still reads "Press (Space)" (RUM-18).

## Batch 4 (STATION-288): a new player's first ten minutes

The twelve cards of the sweep's second set (13 to 24) and two findings of the campaign play-through that a new
player meets in the same minutes (CMP-1, CMP-9). Card 17's three findings (PLAY-1, RUM-6, RUM-22) were built in
batch 3 with the judging; nothing more was needed for it here. Nothing in this batch was run in Roblox Studio: the
rules have specs, the server and the HUD around them were reasoned from the code, and the task file lists what a
Studio check must look at.

### Built

- Card 13, region 1 (PLAY-32, ECO-9). A Legion's turn whose every hit would take no more than
  `RumbleRules.SLIGHT` (0.05) of its animal's health is not dodged: the hits land by themselves, each as a Good
  dodge lets it, in one event (`glance`), outside the level's letter and costing RUMBLE!'s charge nothing. Never in
  a scripted battle. A run lost to the boss for the first time is kept at the boss's level for an hour with the
  team rested and marked `retry` (`RumbleCampaign.lost`); the next loss ends it. LEAVE between two levels (the card
  pick) keeps the run for the hour, as leaving the game there does. The spec plays a badly pressing new player
  through region 1 and asks for at least 8 clears in 10.
- Card 14, the goal (PLAY-31, ECO-6). The save counts campaign levels won (`won`, added by `RumbleCampaign.bank`
  whether or not the win banks that day); "wave3" reads "Win 3 battles" and counts `max(best, won)`, its id kept.
  The boss goals end at the ten regions (`StationGoals.REGIONS`), worded "Beat the Region N boss", ids `boss10` to
  `boss100` as before, the strip's small print "battle 7 of 10". What the goals of stages 11 to 30 paid is folded
  into the ten: region r's boss pays its own and those of stages r + 10 and r + 20 (`bossPay`). A save that holds
  the later ids still loads.
- Card 15, tapping through (PLAY-2). A press is dropped for a moment after a lesson card's words change, longer for
  a card that only tells, and the goodbye and the card between two battles wait for the last presses of the battle
  before.
- Card 16, Skip (RUM-7). "Skip intro" asks once (the button reads SURE? for a few seconds, as LEAVE does). The
  Sound panel has "Replay the intro" for every player: the `intro` request takes a save that has done it, and gives
  nothing a second time (`StationIntro.finish` refuses a done save, under spec).
- Card 18, the first look (PLAY-3, PLAY-4). A cover is over a battle's first moments until everyone standing is on
  the client and the home shot is taken (six seconds at most). The loading cover at a join holds until the server
  has moved the player to their ranch (the `AtRanch` attribute) and the Professor's four pictures are here, for
  `HOLD` seconds at most.
- Card 19, the first card (REL-4). The intro lends the Pharaoh Jackal and the Island Tortoise, which have all three
  card attacks baked.
- Card 20, Guard (PLAY-18, RUM-19). In the third intro battle RUMBLE! is ready one turn later and no foe falls
  before that turn (a hit leaves its last point of health), so the big hit lands on the guarded animal and is seen
  to be halved.
- Card 21, the lessons' slips (PLAY-5, 6, 9, 15, 16, 17, 19, 20, 21, RUM-21). The next animal's picture counts as
  the arrow. The strip reads "PRESSES" and the intro's battles leave SET and PTS off the gauge. A lesson's missed
  ring comes round twice more (`RumbleRules.LESSON_TRIES`, 3), and one left alone waits for its player; the server
  opens the same rounds (`again`). The gold ring sits inside the veil's gap, off the words. The healer takes an
  attack in the wasted-card lesson. BLOCK!'s middle names its key. A card has one name ("Attack ★★") and one line
  says what Defence and Utility cards do. A model standing in front of the one a lesson shows is hidden, not
  faded. The eggs have one name. The lines that said something the rules do not were reworded.
- Card 22, "Add to my team" (HUD-12, PLAY-23). The hatch scene's button sends the team change itself. With a full
  team it reads "Swap into my team", asks "Who leaves?" with the three team animals, and the server makes the swap
  in one change (`StationProgress.swapTeam`, the new `swap` request). On an animal's page the buttons stand above
  the six stats.
- Card 23, "Continue" (PLAY-12). The hatch scene's backdrop is a button with no words, so it takes its own clicks,
  and the scene does not close by itself while the pointer is on its buttons or while it asks who leaves.
- Card 24, the guide's ring (HUD-11, HUD-19). An egg's Buy row is straight under its price. With an egg in the
  storage the ring's path is "Hatch one", the egg page's Back, then Eggs, never another "Buy 1". "Ranch menu" (a
  phone's More panel) is on the path to the first upgrade, and when no upgrade can be paid for the ring is on To
  battle. With Animals open and no Train button on screen (a phone's grid) the ring is on the first animal's card.
- CMP-1, the starters. The three starter eggs are rolled again until they hold one Attack, one Defence and one
  Utility animal, so each of the nine starter cards has an animal to play it. No starter egg holds a Titan.
- CMP-9, after a first clear. The War Map opens on the next region with its first battle picked when the clear was
  the save's furthest; the region just cleared is one ‹ away.

### Remote contract

- New request `swap(id, out)`: animal `id` takes team member `out`'s place; refused `in_battle` during a Rumble
  battle, `animal` for a Titan, an animal already in the team or an `out` that is not, `training` for one at a
  station.
- `intro` now takes a save that has done the intro (a replay); refused from a wave run.
- The "rumble" message's events may hold `glance` (the hits too small to dodge, all at once).
- The player's `AtRanch` attribute, set by the server once at a join.
- The save: `won` (a number, 0 for a save from before it) and the run's `retry`. No version change: both are plain
  new fields.

### Changes to the numbers

- `RumbleRules.SLIGHT` = 0.05: a starter team dodges nothing in region 1's levels 1 to 3 and about half its turns
  after; at the boss and in region 2 nearly every turn is still dodged.
- One more go at a region's boss, with the team at full health.
- Each region's boss goal now pays three stages' rewards (for region 1: a Safari Egg, 12 wave pays and 64 samples;
  for regions 5 and 10: three best eggs). The total over the game is what the thirty goals paid, but it comes
  three times sooner. Card 61 (`qa_side`: goals out-pay fighting) is the place to cut it; it was left whole here
  so that no reward SHANNON had seen was dropped without a word.

### Readings of a suggestion

- Card 14 says "with the later goals' rewards folded into them": read as the sum, stage by stage, not a new table.
- Card 22 says "tap the one to swap out": the three are buttons with the animals' names, not their pictures.
- Card 24, HUD-19 (c) says "ring To battle when no Upgrade is affordable": with the Ranch menu open the dock is
  hidden, so nothing is ringed there until the menu is shut; then the ring is on To battle.
- Card 24: the ring matches the text "‹  Back", which a phone's animal page has too. With an egg waiting and that
  page open the ring is on its Back, which is the way out towards Eggs.

### Reasoned, not tested

- The guide's ring (card 24), the hatch scene's buttons (cards 22, 23), both covers (card 18), the lesson cards'
  quiet moments (card 15), Skip's SURE? and the replay (card 16), the War Map's opening region (CMP-9): HUD code
  that cannot run under Lune. They compile (Compile.spec) and were read against the code around them.
- `swapTeam`, `won`, the goals, the starters' classes, `slight`, `lost` and `again` are rules with specs.

### Not done

- Nothing was seen in Studio. Batches 1 to 4 are one Studio check away from their pull requests.
- No "Play anyway" on the loading cover; it lifts by itself after `HOLD` seconds.
- A gamepad's way through "Who leaves?" was not looked at (card 41, `qa_gamepad`, is the gamepad pass).
- The ring does not say how to earn coins when nothing at the ranch can be paid for: it only points at To battle.

## Batch 5 (STATION-289): in a battle

Six cards of the sweep's third set: 26 (what the battle never says), 27 (a turn's end), 29 (other screens showing
through, what batch 3 left of it), 32 (three things players pay for that did nothing in Rumble Turns: SHANNON,
"Give each a meaning in Rumble Turns"), 35 (the deck) and 36 (the save sent once a frame, what batch 3 left of it).
Nothing in this batch was run in Roblox Studio: the rules have specs, the server and the HUD around them were
reasoned from the code, and the task file lists what a Studio check must look at.

### Built

- Card 26, the third star (ECO-14). `RumbleRules.starTier(stage)`: a level's third star asks rank A in regions 1
  and 2 and S from region 3 on. `onward` uses it.
- Card 26, the stars (RUM-12, PLAY-34). The won panel's second line names what three stars would have needed, by
  the rules' own two tests: "For ★★★: nobody knocked out and rank A or better". The region's last panel has the
  same line for its last level. With three stars there is no line.
- Card 26, the offer (PLAY-34). A card no animal of the team can play (`RumbleRules.fits` on every team animal) is
  greyed in the card pick with "NO DEFENCE ANIMAL". It can still be picked.
- Card 26, what a card does (RUM-20). A power card's line at a desk starts with whom it hits: "Hits one foe.",
  "One foe, the rest at half.", "Hits every foe.", then the chain ("Chain 4/6: wasted.").
- Card 26, the combo (RUM-11). When two or more cards of the same stars would fire, each wears a gold ribbon
  "COMBO ×2" in the hand (with three and a standing Titan, "COMBO ×3 + TITAN"; a card not yet chosen wears it too
  when choosing it would make the combo), its line says "COMBO: plus a hit on all foes." and its row in YOUR CHAIN
  shows the combo icon in place of the card icon. Never in a locked battle, where the rules make no combo.
- Card 26, who is hit next (RUM-8), in part. The Guard menu's header says what is aimed at the animal ("Next on it:
  Doom Slam ×2", "Nothing aimed at it", and for a Defence animal "On Guard it draws all 3 hits"), at a desk. With a
  mouse, resting on a foe while planning shows "Next: Doom Slam → Tortoise" (card 29's hover card), also when one
  foe is left.
- Card 27, presses for nothing (PLAY-11). An attack already passed to the nearest standing foe. Now an attack that
  comes up with no foe left is `idle`: its presses add nothing to the set, a Miss in them takes nothing off, they
  are left out of the level's letter, a move card on it stays in the hand with its stamina back, and neither the
  server nor the play-by-play spends time on a swing at nothing ("no foe left to hit, so nothing scored and
  nothing lost"). They still count in the chain, so a card after them behaves as before. A power card that comes
  up with the field clear scored its presses before; now it does not. `forecast` marks the row, and YOUR CHAIN
  says "no foe left" on it.
- Card 27, the damage preview (PLAY-13). `forecast`'s rows carry their strikes (`hits`), and a foe's box takes
  what the acts planned before this one leave of it: "3 dmg" on a foe with 49 health that an earlier Pounce leaves
  on 3 now reads KNOCKS IT OUT.
- Card 27, old words (PLAY-14). The play-out box is emptied when it is hidden; the press header and the dodge bar
  are cleared as a turn's presses start, and the dodge bar is hidden, not only slid away.
- Card 27, long names (PLAY-7). A row's name in YOUR CHAIN shrinks to fit (9 px at least), as the name between the
  chevrons does.
- Card 27, two labels (RUM-26). The lit tile no longer adds " (active)"; a combo's line prints "COMBO ★★ ×2".
- Card 29, the Breach (HUD-28). STRIKE! is hidden whenever the ranch's HUD is (a battle, the intro, an open menu).
  The result card does not open during a battle or the intro; the notice with the chest still comes.
- Card 29, the pills (PLAY-33). The level and purse pills are hidden while a Rumble battle is on screen.
- Card 29, the hover card (RUM-9). In a Rumble battle the card under the mouse is the name and the health; no
  "hits for", no power meter. A foe's adds its next move and target while planning.
- Card 32, War Drums (ECO-11). A region starts with part of RUMBLE!'s charge: `RumbleRules.headStart(value)`, read
  from the team's War Camp in `new` and kept on the battle (`drums`), given each time the stage starts (AGAIN too).
  A resumed run keeps the charge it had, and the intro's battles keep their script's. The ranch card and the
  upgrade notice print that number under "RUMBLE! charge at a region's start".
- Card 32, the Spectral coat (ECO-11). Once a level, a hit that would knock the animal out leaves it on 1 health
  (not when it already stands on 1), and the play-by-play says so. It then counts as not knocked out for the
  second star.
- Card 32, "starts charged" (ECO-11). Each animal in such a coat (Galaxy) gives the team 1 more stamina as each
  level begins, never past the cap. The hatch scene's words are "+1 stamina in battles".
- Card 32, the words (ECO-11). The lodge, the den, the armory and the banners say "battles", not "waves"; a spec
  keeps "in waves" and "from waves" out of every upgrade's text.
- Card 35, the deck (ECO-10). `RumbleCampaign.deck` fields the best `DECK_SUIT` (12) power cards of each suit,
  most stars first, and at most 4 of each move card. The save keeps every card, and a small save's deck is what it
  was.
- Card 36, the save (SRV-14). `onChanged` marks the profile due; it is sent at the frame's end, or sooner: just
  before the next message to that player, before a message to everyone, and before a request's answer. So several
  changes in one frame send one save, and the client never reads a message or an answer against an older save
  than it did before.

### Remote contract

- No new request. The "rumble" message's events may hold `idle` on a `move` (no foe was left) and `spared` on a
  `hit` (the Spectral coat held). The battle sent to the client has `drums`, and its team's units may have
  `spectral`, `spared` and `charged`.
- The "profile" message can come later in a frame than it did, never later than the next message or answer to
  that player.
- The save is unchanged.

### Changes to the numbers

All drafts, each under spec.

- `RumbleRules.STAR_EASY` = 2: the third star asks rank A in regions 1 and 2.
- `RumbleRules.DRUMS` = 0.5 a percent over 100: War Drums' five levels start a region with 5, 10, 15, 20 and 25
  of the 100 RUMBLE! needs. Once a region (ten levels), so it is worth about a quarter of one RUMBLE! at the top
  level for 651,000 coins. Low on purpose; raise `DRUMS` if it should be felt.
- The Spectral coat holds once a level, where the wave fights said once a fight.
- `RumbleRules.CHARGED_STAMINA` = 1 for each Galaxy animal, each level: a team with three of them starts a level
  on 7 stamina, not 4.
- `RumbleCampaign.DECK_SUIT` = 12, and 12 // 3 = 4 of each move card: a deck is 48 cards at most.
- An attack with no foe left scores nothing. A turn that clears the field early now rates a little higher when its
  late presses were poor and a little lower when they were Perfect.

### Readings of a suggestion

- Card 26, "show each foe's next move and target on the main screen": not built as a list on HOME. No place there
  could be checked for room without Studio, so it is said where Guard is chosen and on the hover card. A phone
  gets neither, unless a long press on a foe opens the docked card there (not checked).
- Card 26, "show the lined-up combo while planning": on the cards (a ribbon and a line) and as an icon in YOUR
  CHAIN, not as a new line of words on HOME, for the same reason. The combo keeps its name; RUM-11's note that
  "COMBO!" is also a press's name is SHANNON's to settle.
- Card 26, "add one line to each card for what it does": at a desk. A phone's card line has room for the chain
  only.
- Card 27, "score nothing for presses that were never played": the presses are still asked for, because every
  press of a turn is made before any blow lands. They now cost and pay nothing and their swing is not shown.
- Card 29, "give the card a Great button": not added; the card is not shown over a battle.
- Card 32, War Drums: "starts the RUMBLE! meter part full" is read as once a region's run, not every level.
- Card 35, "best 12 cards of each kind": 12 of each of the three suits; the three move cards have no stars, so
  each gets an equal share of 12.

### Reasoned, not tested

- The server's once-a-frame save (card 36): server script, no Lune test. It was read against every caller of
  `remotes.fx` and the kit's `Saves` and `Remotes`.
- Everything in `HudRumble`, `RumbleMenu`, `RumblePlan`, `RumbleQte`, `HudHover`, `HudBreach`, `HudIntro`,
  `HudRanch`, `HatchSpin` and `Hud.client`: HUD code that cannot run under Lune. It compiles (Compile.spec) and was
  read against the code around it. The new words were sized by counting letters against lines already there, not
  seen: the Guard header's hint (a field `RumbleMenu` had and nobody set), the fifth line on a region's last
  panel, the ribbon "COMBO ×3 + TITAN", the card line at a desk, the smaller hover card.
- The server skipping an idle move's swing and the client's clock skipping it too (0.15 s each side).
- `starTier`, `headStart`, the coats, `idle`, the rows' `hits` and `deck` are rules with specs.

### Not done

- PLAY-10 (card 27): foes felled in a battle's last turn still standing on the won screen. The cause was not found
  by reading: the server sets `Hp = 0` and `Anim = "die"` and leaves them, and nothing in the client's posing was
  seen to stop at the battle's end. It needs to be watched in Studio with one two-foe level.
- PLAY-8 (card 29): a notice over the score gauge. Notices stack in screen pixels at the top right; the stage pill
  is in the battle's scaled units, and the room under it is also the lesson card's and the press header's. Not
  placed blind.
- RUM-8 on a phone and on HOME, RUM-20 on a phone: see the readings.
- The wave fights' own meaning of War Drums (charge speed) is still in `BattleRules`; only the words moved.
- Nothing was seen in Studio. Batches 1 to 5 are one Studio check away from their pull requests.

## Batch 6 (STATION-290): the numbers

The four cards of the sweep's seventh set: 58 (the first Titan), 59 (the wall of regions 8 to 10: SHANNON, "Great
dodges take a share; regions 8 to 10 need levels 40, 50, 60"), 60 (prices: SHANNON, "Lower prices to fit 100
battles") and 61 (fishing, the Breach, goals and star chests against fighting). All of it is draft balance that
SHANNON may tune. Every table below was measured with Lune scripts on the rules themselves, before and after
(`build/scratch`, not committed); what was only reasoned is listed apart. Nothing in this batch was run in Roblox
Studio.

### Built

- Card 58, the first Titan (ECO-18). The Region 2 boss's goal, which gives the Elephant, is marked `early`:
  `StationGoals.due` pays it as soon as that boss has fallen, whatever goal the save is on. The strip stays on the
  goal the save was on and passes the paid one when it comes to it. The Elephant goes into the empty Titan slot
  (`StationProgress.give` always did that). The War Map's region 3 has one more line: "Your first Titan comes when
  the Region 2 boss falls. This region needs one.", or, with a Titan in its slot, that it fights beside the team,
  or, with the goal paid and the slot empty, to put it in.
- Card 59, Great dodges (ECO-2). `RumbleRules.LET.great` is 0.25: a Great dodge lets a quarter of the hit through
  (a Good half, a Perfect nothing, as before). A Great still costs RUMBLE!'s charge nothing, and the intro's own
  blocks (battles 1 and 2) still let nothing through.
- Card 59, regions 8 to 10 (ECO-2). A region may have a `late`: its foes' health and hits times this, in a campaign
  battle only. Regions 8, 9 and 10 have 0.7, 0.53 and 0.45.
- Card 60, eggs (ECO-3, ECO-21). Seven egg prices are lower (table below). The rule: the egg a region's boss opens
  costs 5 to 10 replays of that region.
- Card 60, buildings (ECO-3). Levels 3, 4 and 5 of twelve buildings are about 0.6, a third and a quarter of what
  they were (table below). The rule: the Brooder's level k costs 5 to 10 replays of region 2k - 1, and no building
  costs more than three Brooders at the same level.
- Card 61, a pay (ECO-4). `StationRewards.wavePay` is a tenth of what replaying the region of the save's best
  battle pays, never under 40. It was the next battle's first clear.
- Card 61, the eggs (ECO-4). The Lost Egg (fishing), the Breach's eggs, the star chests' two eggs, every tenth
  level's goal and the Fuse goal give the egg below the best the save has opened. They gave the best.
- Card 61, the boss goals (ECO-4). A region's boss goal pays what its own stage paid before batch 4, and nothing
  of stages 11 to 30. See "What was cut from the boss goals".

### Card 58: measured

300 rolled starter teams as they hatch, one run each, region 3 with Good presses and dodges: 11 of 300 without a
Titan (47 of 300 when the bot also plays its cards, RUMBLE! and Acacia Pods), 300 of 300 with the goal's Elephant.
The rules of the battle did not change; what changed is when the Elephant comes. Before, nine goals stood before
it, and they cost 2,600 coins (an egg, the Barn, the Windmill).

### Card 59: the stat level each region needs

Every stat of every animal at one level; the lowest level at which the bot clears the region 36 times of 40. The
bot is decision 0167's (heaviest move on the first standing foe, every press and every dodge one grade, no cards).
Commons are the Jackal, the Tortoise and the Meerkat; rares the Lion, the Rhino and the Giraffe; both with the
free Elephant from region 3 on.

| Region | Good, commons | Good, rares | Great, commons | Great, rares |
|---|---|---|---|---|
| 1 | 5 → 5 | 0 → 0 | 0 → 0 | 0 → 0 |
| 2 | 15 → 15 | 0 → 0 | 0 → 0 | 0 → 0 |
| 3 | 0 → 0 | 0 → 0 | 0 → 0 | 0 → 0 |
| 4 | 5 → 5 | 0 → 0 | 0 → 0 | 0 → 0 |
| 5 | 20 → 20 | 10 → 10 | 0 → 10 | 0 → 0 |
| 6 | 25 → 25 | 15 → 15 | 0 → 10 | 0 → 5 |
| 7 | 30 → 30 | 20 → 20 | 0 → 15 | 0 → 5 |
| 8 | 85 → 45 (level 40: 35 of 40) | 55 → 25 | 0 → 20 | 0 → 10 |
| 9 | 120 → 50 | 100 → 30 | 0 → 25 | 0 → 15 |
| 10 | 140 → 60 | 120 → 35 | 0 → 25 | 0 → 15 |

- Training one stat of one animal to the level: 40 is 8 hours, 45 is 13, 50 is 19, 60 is 40. It was 527 hours for
  85, 1,608 for 120 and 2,300 for 140.
- How each `late` was chosen (commons and the Elephant, Good and Good, runs cleared of 40). Region 8 at 0.7: level
  35 clears 10, level 40 clears 35, level 45 clears 39 (of 80 runs: 19, 71, 79). Region 9 at 0.53: level 45 clears
  22, level 50 clears 37. Region 10 at 0.45: level 50 clears 19, level 55 clears 32, level 60 clears 37 (17 of the
  first 20: at the edge of the bar), level 65 clears 40. The factors are not rounded to 0.05 as regions 1 to 3
  are, because 0.02 already moves the level: region 8 at 0.68 clears 57 of 80 at level 35 and 75 of 80 at level 40
  (at 0.69: 30 and 75). So 0.69 would put region 8's 40 inside the bar; 0.7 was kept, as "about 40".
- The same bot playing its cards, RUMBLE! and Acacia Pods needs 35, 40 and 45 with commons (85, 120, 140 before)
  and 20, 20 and 25 with rares (35, 85, 100 before).
- The share of a Great dodge, by what it asks of commons in regions 5 to 10 (Great presses, 18 of 20): 0.1 asks
  0, 5, 5, 10, 10, 10. 0.25 asks 10, 10, 15, 20, 25, 25. 0.5 (the same as a Good dodge) asks 15, 20, 25, 35, 40,
  45. 0.25 was taken: half of what a Good lets through.
- A Perfect dodge still lets nothing through and hits back. A bot that dodges everything Perfect clears all ten
  regions with untrained commons, as before (75 to 83 turns in regions 8 to 10).
- The War Camp and the Titan's Den take levels off the wall, as they did before. With level 2 of the Armory, the
  War Banners and the Den (30,000 coins for the three, from nothing) regions 8, 9 and 10 ask 30, 35 and 40. With
  level 3: 25, 30, 35. With level 4: 25, 25, 30. With level 5: 20, 20, 25. The 40, 50, 60 are for a save with none
  of them.
- The specs pin it: commons and the Elephant at levels 40, 50 and 60 clear regions 8, 9 and 10 at least 16 times of
  20 with Good presses and dodges, and at most 5 times of 20 fifteen levels lower; with Great presses and dodges
  they clear at most 2 of 20 untrained, and at least 16 of 20 fifteen levels under the Good level.

### Card 60: prices before and after

What fighting pays, for the tables (unchanged): a region's first clear, a replay of its ten levels (each level
banks once a UTC day, batch 1), and the most a day: every region up to it replayed once.

| Region | First clear | First clears so far | A replay | The most a day |
|---|---|---|---|---|
| 1 | 511 | 511 | 200 | 200 |
| 2 | 876 | 1,387 | 346 | 546 |
| 3 | 1,497 | 2,884 | 594 | 1,140 |
| 4 | 2,561 | 5,445 | 1,021 | 2,161 |
| 5 | 4,380 | 9,825 | 1,748 | 3,909 |
| 6 | 7,485 | 17,310 | 2,990 | 6,899 |
| 7 | 12,787 | 30,097 | 5,113 | 12,012 |
| 8 | 21,847 | 51,944 | 8,734 | 20,746 |
| 9 | 37,322 | 89,266 | 14,924 | 35,670 |
| 10 | 63,754 | 153,020 | 25,496 | 61,166 |

Eggs, against the region whose boss opens them. A replay is ten battles. Hours are a model, not a measurement (the
sweep's: 13 seconds to plan a turn, 1.3 a press, 1.7 a move played out, 2 a dodge, 10 a level; 29 to 40 minutes a
region). Days are at the most a day, for a save that has just opened the egg.

| Egg | Opens after | Price | Replays of that region | Battles | Hours of replays | Days |
|---|---|---|---|---|---|---|
| Meadow | the start | 100 → 100 | | | | |
| Wild | region 1 | 1,500 → 500 | 7.5 → 2.5 | 75 → 25 | 3.6 → 1.2 | 7.5 → 2.5 |
| Safari | region 1 | 6,000 → 1,500 | 30 → 7.5 | 300 → 75 | 14.6 → 3.6 | 30 → 7.5 |
| Golden (the gamble) | region 1 | 60,000 → 2,000 | 300 → 10 | 3,000 → 100 | 146 → 4.9 | 300 → 10 |
| Dusk | region 2 | 30,000 → 3,000 | 86.7 → 8.7 | 867 → 87 | 45 → 4.5 | 54.9 → 5.5 |
| Oasis | region 4 | 150,000 → 10,000 | 146.9 → 9.8 | 1,469 → 98 | 82.9 → 5.5 | 69.4 → 4.6 |
| Ivory | region 8 | 750,000 → 80,000 | 85.9 → 9.2 | 859 → 92 | 60.1 → 6.1 | 36.2 → 3.9 |
| Legend | region 10 | 2,750,000 → 250,000 | 107.9 → 9.8 | 1,079 → 98 | 82.3 → 6.6 | 45 → 4.1 |
| Mythic, Divine, Celestial, Crown | never (battles 140 to 260) | unchanged | | | | |

Buildings, coins for each level (samples and values are unchanged):

| Building | Level 1 | Level 2 | Level 3 | Level 4 | Level 5 |
|---|---|---|---|---|---|
| Ranch House | 1,000 | 8,000 | 60,000 → 36,000 | 400,000 → 100,000 | |
| Barn | 500 | 3,000 | 15,000 → 9,000 | 75,000 → 25,000 | 400,000 → 100,000 |
| Training Grounds | 750 | 4,000 | 20,000 → 12,000 | 100,000 → 35,000 | 500,000 → 125,000 |
| Hatchery | 400 | 2,500 | 12,000 → 7,000 | 60,000 → 20,000 | 300,000 → 75,000 |
| Egg Storage | 300 | 1,500 | 8,000 → 5,000 | 40,000 → 14,000 | 200,000 → 50,000 |
| Brooder, Armory, War Banners, War Drums (each) | 1,000 | 5,000 | 25,000 → 15,000 | 120,000 → 40,000 | 500,000 → 125,000 |
| Windmill (unchanged) | 2,000 | 10,000 | 40,000 | 150,000 | 500,000 |
| Trophy Lodge | 1,500 | 8,000 | 40,000 → 24,000 | 180,000 → 60,000 | 600,000 → 150,000 |
| Titan's Den | 3,000 | 15,000 | 60,000 → 36,000 | 250,000 → 80,000 | 800,000 → 200,000 |
| Fishing Hole | 600 | 3,500 | 18,000 → 11,000 | 90,000 → 30,000 | 450,000 → 110,000 |

Level k against a replay of region 2k - 1 (where a player who keeps a few buildings up meets it: a model). Days are
at the most a day in that region.

| Level | Region | The Brooder, in replays | The Brooder, in days | All thirteen, coins | All thirteen, in days there | All thirteen, in days at region 10 |
|---|---|---|---|---|---|---|
| 1 | 1 | 5.0 | 5.0 | 14,050 | 70 | 0.2 |
| 2 | 3 | 8.4 | 4.4 | 75,500 | 66 | 1.2 |
| 3 | 5 | 14.3 → 8.6 | 6.4 → 3.8 | 373,000 → 240,000 | 95 → 61 | 6.1 → 3.9 |
| 4 | 7 | 23.5 → 7.8 | 10.0 → 3.3 | 1,825,000 → 674,000 | 152 → 56 | 29.8 → 11.0 |
| 5 | 9 | 33.5 → 8.4 | 14.0 → 3.5 | 5,750,000 → 1,810,000 | 161 → 51 | 94.0 → 29.6 |

- Every level of every building: 8,037,550 → 2,813,550 coins. That is 52.5 → 18.4 times all ten first clears, and
  129 → 43 days at the most a day after them.
- All ten first clears alone buy levels 1 and 2 of everything and 17% → 26% of level 3. Lowering levels 3 to 5 did
  not change much there: levels 1 and 2 are 89,550 of the 153,020, and they were already at 5 and 8.4 replays.
- The specs pin both rules: no egg in reach costs more than 10 replays of the region that opens it, the dearest
  egg a region opens costs at least 5, and prices rise up the ladder; the Brooder's level k is 5 to 10 replays of
  region 2k - 1, no building but the Windmill is over three Brooders, and every building's prices rise.

### Card 61: what each source pays, before and after

Coins, plus eggs at their shop price (which the price pass also lowered: the two effects are together here). A
save at best battle 100; fishing is six casts an hour (one bait every ten minutes); the Breach is once an hour.

| Source, an hour | Coins | Eggs at shop price |
|---|---|---|
| Fighting: a replay of region 10 (about 40 minutes; at most 61,166 a day from all ten regions) | 25,496 | |
| Fishing, power 100 | 22,938 → 6,912 | 495,450 → 14,502 |
| Fishing, power 250 (the Fishing Hole's top level) | 33,547 → 10,109 | 1,385,617 → 40,377 |
| The Breach, a helper | 25,374 → 7,647 | 275,000 → 8,000 |
| The Breach, third place | 59,206 → 17,843 | 275,000 → 8,000 |
| The Breach, second place | 76,122 → 22,941 | 275,000 → 8,000 |
| The Breach, first place (a player alone in a server is always first) | 109,954 → 33,137 | 3,025,000 → 88,000 |
| The Windmill at level 5, for comparison (unchanged) | 2,500 | |

| Source, once | Coins | Eggs at shop price |
|---|---|---|
| Region 10's first clear, for comparison | 63,754 | |
| Two star chests (the stars of one region; the average of the five) | 101,496 → 30,588 | 2,224,000 → 64,800 |
| The level goals up to player level 30 (what all first clears reach; when each comes is a model) | 14,192 → 4,348 | 2,930,000 → 84,500 |
| All ten boss goals | 201,648 → 20,016 | 8,706,000 → 84,500 |

The same at best battle 50 (a replay of region 5 pays 1,748 in about 35 minutes; at most 3,909 a day): fishing at
power 100, 1,574 + 27,450 → 472 + 642 an hour; a Breach helper 1,743 + 15,000 → 522 + 300; first place 7,553 +
165,000 → 2,262 + 3,300; two star chests 6,972 + 144,000 → 2,088 + 3,200. At best battle 20 (346 in about 31
minutes; 546 a day): fishing 315 + 5,850 → 108 + 372; a helper 348 + 3,000 → 120 + 150; first place 1,508 +
33,000 → 520 + 1,650; two star chests 1,392 + 48,000 → 480 + 2,000.

- A pay: 116 → 40 coins at best battle 20, 581 → 174 at 50, 8,458 → 2,549 at 100. Ten pays are one replay of the
  region.
- The Lost Egg comes as often as before (3% of casts at power 100, 8.4% at 250: one every 5.6 or 2 hours). At best
  battle 100 it was a Legend Egg (108 replays of region 10 at the old price) and is an Ivory Egg (3.1 replays).
- What still pays more than an hour of fighting, with eggs counted at shop price: the Breach's first place (33,137
  coins and an Ivory Egg for one short fight, every hour, and always for a player alone in a server), and fishing
  at power 250 (10,109 coins and 40,377 in eggs). In coins alone nothing does. By the day, anything on a timer
  can out-pay fighting, because fighting banks once a day (61,166 at most) and a timer does not stop: 144 casts a
  day are 165,881 coins at power 100.

### What was cut from the boss goals

Batch 4 folded the goals of stages 11 to 30 into the ten regions' boss goals, so each paid three stages' rewards.
With that, and a pay worth a next battle's first clear, a boss goal paid 2.4 times its region's whole first clear
in coins. Now a region's boss goal pays its own stage's reward and no more: 0.24 of its region's first clear.

| Region | First clear | The boss goal before (batch 4) | The boss goal now |
|---|---|---|---|
| 1 | 511 | a Safari Egg, 12 pays (816 coins), 64 samples | a Safari Egg (1,500 at the shop) |
| 2 | 876 | the Elephant, 12 pays (1,392), 68 samples | the Elephant |
| 3 | 1,497 | 18 pays (3,582), 78 samples | 6 pays (354), 6 samples |
| 4 | 2,561 | 18 pays (6,120), 84 samples | 6 pays (612), 8 samples |
| 5 | 4,380 | three best eggs (Oasis: 450,000 at the old price) | one egg below the best (Dusk: 3,000) |
| 6 | 7,485 | 18 pays (17,874), 96 samples | 6 pays (1,794), 12 samples |
| 7 | 12,787 | 18 pays (30,546), 102 samples | 6 pays (3,066), 14 samples |
| 8 | 21,847 | 18 pays (52,182), 108 samples | 6 pays (5,238), 16 samples |
| 9 | 37,322 | 18 pays (89,136), 114 samples | 6 pays (8,952), 18 samples |
| 10 | 63,754 | three best eggs (Legend: 8,250,000 at the old price) | one egg below the best (Ivory: 80,000) |

Cut in all: 96 pays, 640 samples and four best eggs (what stages 11 to 30 paid), and the two best eggs left are
now the egg below the best. A save that was paid a boss goal keeps what it got; nothing is taken back. The spec
holds that a boss goal's coins are under one replay of its region and that it gives one egg at most.

### Changes to the numbers

All drafts, each under spec.

| What | Before | After |
|---|---|---|
| `RumbleRules.LET.great` (what a Great dodge lets through) | 0 | 0.25 |
| `RumbleRules.STAGES[8..10].late` (campaign foes' health and hits) | none | 0.7, 0.53, 0.45 |
| Wild, Safari, Golden, Dusk, Oasis, Ivory, Legend Egg | 1,500, 6,000, 60,000, 30,000, 150,000, 750,000, 2,750,000 | 500, 1,500, 2,000, 3,000, 10,000, 80,000, 250,000 |
| Levels 3, 4, 5 of every building but the Windmill | see the table | about 0.6, a third, a quarter |
| `StationRewards.wavePay` | the next battle's first clear | a tenth of a replay of the best battle's region |
| The Lost Egg, the Breach's eggs, star chests 2 and 4, every tenth level's goal, the Fuse goal | the best egg | the egg below the best |
| A region's boss goal | three stages' rewards | its own stage's |
| The Region 2 boss's goal | paid in its turn | paid when the boss falls |

The save's shape is unchanged, and `StationProgress.VERSION` stays as it was. A lower price takes nothing from a
save that bought at the old one; no coins are given back.

### Readings of a suggestion

- Card 58, "whatever goal the player is on": only the goal that gives the Elephant is paid out of turn. The other
  boss goals still wait their turn.
- Card 58, "say 'your first Titan' on region 3 of the War Map": one line on region 3's panel, in three wordings
  (none yet, in its slot, owned but not in its slot). Region 2's panel says nothing new.
- Card 59, "a small share": a quarter. It costs RUMBLE!'s charge nothing, so the gauge does not fall on a press
  the game calls Great; only the damage changed.
- Card 59, "lower `ease` or flatten `sized`": neither as written. An `ease` also softens the admin test, which
  sizes foes from the team, and `sized` is "as strong as wave n" by decision 0167 and its spec. `late` is the same
  factor in a campaign battle only.
- Card 59, "about 40, 50 and 60": for the weakest trio a starter roll gives, with the free Elephant, no War Camp
  and no cards played. Better animals need less (the table).
- Card 60, eggs: the card names Dusk, Oasis, Ivory and Legend. The Safari Egg had to come under the Dusk Egg, and
  the Wild Egg under the Safari Egg, so both moved. The Golden Egg is priced at the rule's top for the region that
  opens it (10 replays of region 1), as a ticket and not as ten Safari Eggs.
- Card 60, buildings: the card gives no rule for them. The eggs' rule was carried over to the Brooder's line, with
  level k met in region 2k - 1. Levels 1 and 2 already fitted it and were left.
- Card 60, the Windmill: left. Its price buys coins an hour, so it is priced by how soon it pays itself back (33
  to 333 hours of milling for each level), not in replays.
- Card 61, "coin prizes are cut to a tenth of a region replay": read as the unit (ECO-4: "make a pay ... a tenth
  of a region replay"), not as every prize being one tenth. So the daily gifts and the wheel, which are counted in
  pays too, pay less as well: the week's 35 pays were 296,030 coins at best battle 100 and are 89,215.
- Card 61, "these prizes give the egg below your best": the four the card names. The daily gifts and the wheel
  still give the best egg (two in a week of gifts, three among a month's milestones, 4.75% of wheel spins).
- Card 61, the Breach: ECO-4 also said to give the first-place egg only when two or more helped. The card does
  not, so it was not built.
- Card 61, the Region 1 boss's Safari Egg: it is named, not "your best egg", so it was left. It is worth 7.5
  replays of region 1 at the shop.

### Reasoned, not tested

- The War Map's line for region 3 (`HudWaveMenu`): HUD code that cannot run under Lune. It compiles (Compile.spec)
  and was sized against the line above it.
- The server's goal payer (`payGoals`) was read, not run: it asks `StationGoals.due` and `finish`, which are under
  spec, so an early goal is paid on the save's next change after the boss falls.
- Hours of replays are the sweep's time model, not a clock.
- Whether a quarter through a Great dodge feels fair, and whether regions 8 to 10 feel like a wall or a slope, was
  not felt in play: the bot presses one grade for a whole run, and a real player mixes them.
- Nobody has played with the new prices. The tables say what a price costs in battles, not whether it is fun to
  save for.

### Not done

- Card 56 (the eggs past battle 100) is another batch's. The Mythic, Divine, Celestial and Crown Eggs keep their
  old prices, and the Wild, Golden and Safari Eggs still all open with the Region 1 boss. When that card moves an
  egg's opening, the price spec fails until the egg is priced for its new region.
- A Perfect dodge still lets nothing through. A player who dodges everything Perfect has no wall. For SHANNON:
  should a Perfect take a share too, or is that the reward for the 80 ms window?
- For SHANNON: the Breach's first place for a player alone in a server (33,137 coins and an Ivory Egg an hour at
  best battle 100, against 25,496 for a replay of region 10). ECO-4's rule (no podium prize under two helpers)
  would end it; so would dropping the egg from first place.
- For SHANNON: the Lost Egg's chance (3% to 8.4% of casts). At the Fishing Hole's top level its eggs are worth
  40,377 coins an hour at shop price. A third of the chance would put fishing under fighting by the hour.
- For SHANNON: the Golden Egg at 2,000. It is the only place the divine and celestial animals hatch until card 56.
- For SHANNON: the Region 1 boss's Safari Egg (2.9 times region 1's first clear at shop price) or the Wild Egg.
- For SHANNON: the Windmill. Level 1 (2,000 coins) mills 1,440 coins a day when emptied every eight hours, more
  than a save in region 2 can bank from replays (546). Level 5 mills 60,000 a day, as much as every replay of all
  ten regions. Seen while measuring; not in these cards, not changed.
- For SHANNON: levels 1 and 2 of the buildings were left. All thirteen at level 2 are 66 days of replays for a
  save in region 3; a player there picks one or two.
- The daily gifts' and the wheel's best eggs, and the old wave runs' boss chests, were left.
- Finishing "Buy an egg and hatch it" by owning a fourth animal is as it was; the early Elephant now also counts
  as that fourth animal for a save still on that goal.
- Regions 1 to 7 were not retuned. Region 2 still asks commons for level 15 from a player who dodges Good.
- Nothing was seen in Studio. Batches 1 to 6 are one Studio check away from their pull requests.

## Batch 7 (STATION-291): menus and words

The sweep's fifth set, cards 47 to 53: what the menus say and how they behave. Nothing in this batch was run in
Roblox Studio: the rules and the text helpers have specs, the server and the HUD were reasoned from the code, and
the task file lists what a Studio check must look at.

### Built, card by card

- Card 47, the press (HUD-18, PLAY-25). For whoever plays Rumble Turns an animal's page names its class's press
  (tap, stop, combo, mash), with "tap" on a touch screen and "press" elsewhere. Everyone else keeps the wave
  fights' line, now with a touch wording.
- Card 48, Fuse 4 (HUD-13, PLAY-41). The first tap turns the button to "Sure?" and writes that four become one with
  a better coat, the power of each of the four, and that each stat level becomes the average. The second sends. A
  fuse that went through shows the new animal on the hatch reveal's card with a notice naming it.
- Card 49, the lists (HUD-10). `Style.column` remembers where it was scrolled, by the page's `View` attribute and
  the column's order, and puts that back as the rows arrive. Pictures out of sight are not drawn
  (`Portrait.keepCulled`).
- Card 50, the War Map (HUD-3, ECO-8, PLAY-35, PLAY-42). In Rumble Turns the ten nodes are the run's levels and are
  not buttons; a kept run's level is gold and flies the banner; the bar names the boss, the odds and the pay of all
  ten levels; the button reads "Start Region n" or "Resume level k". `RumbleRules.odds(team, stage)` says easy,
  even or hard from the team's damage and health against the boss battle's sizing. `Hud.teamPower` is the one team
  power number. The leave notice says "You keep the coins and XP. Stars count when the boss falls."
- Card 51, training (ECO-12, PLAY-26, HUD-20, PLAY-38). The team's Stamina brings one more stamina in a turn for
  every 600, two more at most (`b.gain`; a scripted battle keeps two a turn). A team animal's page says "Train
  takes it off your team. Stop puts it back." and every Train button is greyed with all places taken. The training
  row shows the level as it is, the Training pill reads "+1" with a chime when a level lands, and the Visit and
  Teleport lists hold the player's six grounds.
- Card 52, only what exists (HUD-22, PLAY-36, REL-10, HUD-16). With trading off the Trade window says only that.
  The portal has no Modes tab. A product's card shows only while it is on sale. The Crown Egg is off the shelf
  while it has nothing inside. No notice names the Beta Shop or "the group".
- Card 53, words and numbers:
  - HUD-17: the place is "Egg Storage" everywhere, never "cellar".
  - HUD-25: `Format.a` picks "a" or "an"; plurals for coins, samples and days; "115% training speed"; "New gifts
    in" for "New at midnight UTC"; the wheel's "2 wave pays" and "5 wave pays" are "Coins" and "More coins", and its
    odds line grows to fit. The group had gone with card 52.
  - HUD-6: countdowns and waits show two units (`Format.left`: "1h 59m").
  - HUD-7: the welcome-back card uses a variant's own name, with "1 coin" and commas.
  - PLAY-29: "1 day played"; an upgrade out of reach reads "Need 1K" or "Need samples"; the Gifts page says once
    what the green gems are. "They are stronger" had gone from the Rumble Turns War Map with card 50.
  - PLAY-39: "Collected 5 coins from your ranch".
  - PLAY-40: "Eggs · 11 of 12": every egg against nests and storage together.
  - PLAY-28: the Eggs window says what a purchase bought once, after it ("3 Meadow Eggs bought").
  - HUD-15: a finished goal reads "Done".
  - HUD-21: the level and unlock cards wait their turn.
  - PLAY-27: key 5 closes the open menu and opens the Go to… list.

### Remote contract

- `home` takes an optional training ground, 1 to 6 (`Payload.int`), and sets the player down on its path
  (`World.areaSpot`). Without it, the ranch's gate as before. No other request or message changed.

### Changes to the numbers

No price, pay or prize changed. The battle's numbers are drafts.

| What | Before | After |
|---|---|---|
| Stamina in at each turn's start, after the first | 2 | 2, plus 1 for every `STAMINA_GAIN` (600) of the team's summed Stamina, `GAIN_MAX` (2) at most |
| `RumbleRules.ODDS` (the War Map's word only, no effect on a battle) | none | even from 1.7, easy from 2.3 |

Measured with Lune, the team's Stamina alone trained: 3 a turn from Stamina level 20 for a Lion, a Rhino, a
Flamingo and an Elephant, and from level 30 for a Jackal, a Tortoise, a Meerkat and an Elephant; 4 a turn from
levels 95 and 115. Without a Titan the first three have 711 at level 140 (3 a turn) and the second three 436 (never
more than 2).

### Readings of a suggestion

- Card 48, "list the four names": the four share a name, so each is told by its power.
- Card 50: `odds` is fitted to the bot that presses and dodges Good and plays no cards. A better player wins
  regions it calls hard.
- Card 51, "Train · leaves the team" on the button: a line over the stats, as the button is 96 wide.
- Card 51, "add the stations to Travel": to its Visit list and the Teleport menu, not to the Go to… panel itself.
- Card 52, "name the real group": the game holds no group name, so the sentence was taken out.
- Card 52, the Modes tab: its drawing code stays, for when a mode opens.
- Card 53, "one name": the upgrade's own, "Egg Storage", also where PLAY-28 said "cellar".
- Card 53, "Need 1K": the price, not what is still missing, so it never reads short.
- Card 53, "drop UTC": "New gifts in 5h 12m"; "midnight" alone would be wrong where the player lives.
- Card 53, two units: with them the animal's card would be cut off, so it reads "+1 Speed in 1h 59m", and the
  hover card "Speed to level 4 in 12m 5s".
- Card 53, "the unlock cards one after another": a level card still waiting is replaced by the newer one. After
  "See what is inside" the next card waits until the menu is closed.

### Reasoned, not tested

- All of the HUD: cards 47, 48, 49, the War Map of 50, 51's page, pill and lists, 52's shelf, window and tab, and
  all of 53 but `Format`. HUD code cannot run under Lune; it compiles (Compile.spec) and selene is clean.
- The `home` request's ground, `World.areaSpot` and the hatch announcement's "a" or "an".
- Card 48's card and notice read the new animal right after `fuse` returns: they count on the save reaching the
  client before the answer does.
- Widths were worked out from the code, not seen: the countdown labels, "Need samples" on a 112-wide button, and
  the wheel's odds line, which grows downwards and may pass the foot of its card with a boost running.
- Whether one or two more stamina a turn makes regions 8 to 10 too soft was not felt in play. Their specs at stat
  levels 40, 50 and 60 still pass.

### Not done

- Notices still stand over the right side of an open menu (PLAY-28), over the chosen animal's chip in Animals too.
  Where they should stand instead needs a look at the screen.
- The unlock card still says "For beating wave N", and other wave words remain: card 54.
- PLAY-29's "also seen" list and PLAY-39's "Animals earn 1/h" pill, which looks like a button, are not in the
  card's suggestion and were left.
- Card 49 keeps the place; every picture is still rebuilt on each draw.
- For SHANNON: the group's name, if the notice should ask for bug reports again.
- For SHANNON: a team without a Titan gets little or nothing from card 51's Stamina rule.
- Nothing was seen in Studio. Batches 1 to 7 are one Studio check away from their pull requests.

## Batch 8 (STATION-292): the server, the saves and the release checks

Seven cards, each answered "Fix it as suggested": 55 (the B key), 56 (the best eggs past battle 100), 66 (a
session that cannot save), 67 (three small save and server slips), 68 (Roblox's rules for a public game), 70 (the
funnel) and 73 (tests for the release switches and the server's requests). Nothing in this batch was run in
Roblox Studio or on a Roblox server. What a spec holds is said; the rest is listed under "Reasoned, not tested".

### Built

- Card 55, the B key (HUD-9). B on the open portal window closes it, as every other dock key does. The branch
  that sent the old `wave` request from any tab is gone (`Hud.client.luau`), and the Rift Dive tab's "Fight wave
  N" button no longer shows a B (`HudWaveMenu.luau`). The button itself still fights.
- Card 56, the eggs (ECO-7, SRV-18). Eggs open by region, as the card lists: the Wild Egg from the start, then a
  region's boss opens Safari (1), Dusk (2), Oasis (3), Ivory (4), Legend (5), Mythic (6), Divine (8) and Celestial
  (10). Each egg whose opening moved is priced again by batch 6's rule (table below). The Crown Egg holds nothing
  yet and stays out of reach. `RumbleCampaign.spec` holds that every egg with an animal in it opens inside the
  campaign's 100 battles and that the openings are these.
- Card 66, a session that cannot save (SRV-11). The save kit counts failed flushes in a row for each session
  (`SaveStore.TROUBLE`, 3). At the third it calls `onTrouble(key, true)`, once; the next flush that is stored
  calls `onTrouble(key, false)`. Kit Saves hands that on as the status "unsaved", then "online". The server logs
  `SaveTrouble` with "unsaved" and sets the player's `Unsaved` attribute; `LoadCover.client.luau` shows a strip
  at the top of the screen, "Saving is having trouble. What you do now may not be kept.", for as long as it is
  set. Nobody is kicked and the session keeps trying.
- Card 67, a busy save (SRV-15). In `SaveStore.load` a locked record and a record from a newer build are answers,
  not errors: one call, no retries. They were thrown inside the retry loop, so each look cost three calls and six
  seconds, and the two minutes of `waitBusy` took over four.
- Card 67, a name on the board (SRV-16). `BestBoard` no longer keeps a failed name lookup: "?" is asked again at
  the next refresh.
- Card 67, live values (SRV-17). `LiveConfig` reads the Configs page once, when the server starts, and no longer
  listens for updates. A change reaches new servers only.
- Card 68, Roblox's rules (REL-8). The server asks `PolicyService:GetPolicyInfoForPlayerAsync` once as a player
  loads (three tries, five seconds apart, each in a `pcall`) and keeps the answer for the session. No answer is
  "not allowed". Two things read it. A trade invite is refused unless both players have `IsPaidItemTradingAllowed`
  true. The shop's shelf prompts a Robux animal, whose coat is rolled, only for a player whose
  `ArePaidRandomItemsRestricted` is false (the server sets the player's `PaidRandomOk` attribute; anyone else
  gets a message). Trading and every product are still off, so no player meets either today.
- Card 70, the funnel (REL-11). The onboarding funnel has 26 steps in the order a new player meets them (table
  below). Two new custom events come from the campaign: `RumbleLost` and `RegionCleared`. The wheel's `spin` and
  the planners' `claim_week` and `claim_month` are typed "TimedReward" (the table held "claim", which no request
  is called).
- Card 73, the tests (REL-19). `tests/StationRelease.spec.luau` pins the release switches and reads the server's
  request table as text (below).

### Card 56: openings and prices, before and after

A replay is a region's ten levels, each banked once a UTC day (batch 6's table: 200, 346, 594, 1,021, 1,748,
2,990, 5,113, 8,734, 14,924, 25,496 for regions 1 to 10). Days are at the most a save can bank in a day when it
has just opened the egg.

| Egg | Opened by | Price | Replays of the region that opens it | Days |
|---|---|---|---|---|
| Meadow | the start | 100 | | |
| Wild | battle 5 → the start | 500 | | |
| Safari | the Region 1 boss | 1,500 | 7.5 | 7.5 |
| Golden (the gamble) | battle 5: in the campaign, the Region 1 boss | 2,000 | 10 | 10 |
| Dusk | the Region 2 boss | 3,000 | 8.7 | 5.5 |
| Oasis | region 4 → region 3 | 10,000 → 5,000 | 9.8 → 8.4 | 4.6 → 4.4 |
| Ivory | region 8 → region 4 | 80,000 → 9,000 | 9.2 → 8.8 | 3.9 → 4.2 |
| Legend | region 10 → region 5 | 250,000 → 15,000 | 9.8 → 8.6 | 4.1 → 3.8 |
| Mythic | wave 140 (never) → region 6 | 25,000,000 → 25,000 | 8.4 | 3.6 |
| Divine | wave 180 (never) → region 8 | 200,000,000 → 75,000 | 8.6 | 3.6 |
| Celestial | wave 230 (never) → region 10 | 3,000,000,000 → 220,000 | 8.6 | 3.6 |
| Crown (empty) | wave 260 (never) | 125,000,000,000 | | |

What follows from the openings, with no rule changed:

- "The best egg" and "the egg below the best" are better eggs at the same battle. At best battle 50 the best is
  the Legend Egg (it was the Oasis Egg) and the one below is the Ivory Egg (it was the Dusk Egg). At best battle
  100 the best is the Celestial Egg (it was the Legend Egg) and the one below is the Divine Egg (it was the
  Ivory Egg).
- So at best battle 100 the Lost Egg, the Breach's eggs and the star chests' eggs are Divine Eggs (75,000 at the
  shop; the Ivory Egg they gave was 80,000). The shop value is about what batch 6 measured. What hatches is not:
  a Divine Egg holds divine animals and, one hatch in five, the celestial one.
- The daily gifts and the wheel still give the best egg: at best battle 100 that is a Celestial Egg.
- The boss goals of regions 5 and 10 give an Ivory Egg and a Divine Egg (they gave a Dusk Egg and an Ivory Egg).
- A new save's best egg is the Wild Egg, not the Meadow Egg.

### Card 70: the funnel

| Step | Name | Logged when |
|---|---|---|
| 1 | Joined | the player joins |
| 2 | Intro battle 1 started | the `intro` request starts battle 1 for a save that has not done the intro |
| 3, 4 | Intro battle 1 won, Intro battle 2 won | that battle is cleared, on a first go |
| 5 | Intro done | battle 3 is cleared, or the save shows the intro done (finished or skipped) |
| 6 | First animal | the save holds an animal (a starter egg was opened) |
| 7 | Started a battle | a campaign battle or a wave fight starts |
| 8 to 16 | Won battle 1 to Won battle 9 | region 1's level is won (`campaignStep`), or the save's best is that battle (the waves) |
| 17 to 26 | Beat the region 1 boss to Beat the region 10 boss | the save's best battle is 10, 20 ... 100 |

- Roblox counts a step once however often it is logged, and counts every step before a logged one as done. So
  the list is in the order a player meets it, each step means the ones before it, and of the steps a save shows
  only the furthest is logged (one event, not ten, when an old save loads).
- A battle's number is the same in the campaign and in the real-time waves, so both kinds of player are in one
  funnel while `RUMBLE_OPEN` is false.
- `RumbleLost` carries "region r" and "level n"; `RegionCleared` carries "region r" and "s stars" (the run's
  stars added up). `IntroSkipped` and `WaveLost` are as they were.
- The steps of the old list that are gone: Bought an egg (the intro's starter eggs fired it), Started a hatch,
  Has a team, Player level 5.

### Card 73: what the spec holds

- The switches, at what they are today: `SAVE_SET` is 2 and the save's store is "StationsProfile2"; the server
  starts its saves with no production universe id (the staging stores); `StationTrade.ON` is false; none of the
  four `PRODUCTS` has an id; `RUMBLE_OPEN` is false; `BETA_GIFT` is the Sahara Lion, and with it set to nil
  `StationProgress.betaGift` gives nothing. Opening a switch now means changing its line in the spec too.
- The request table, read from `StationsServer.server.luau` as text (the script cannot load under Lune): every
  request has a handler and an `args` list, and the list holds kit `Payload` validators and nothing else. The
  kit's router refuses any argument past that list (`Kit.spec`), so a handler is only ever handed checked values.
- The listeners: in `src/stations` and the kit's Roblox side, only the kit's Request (`OnServerInvoke`) and
  Rumble Turns' Press (`OnServerEvent`) hear a client. A new one fails the spec until it is added there.
- Tried by hand: with a request given a hand-written validator and with `StationTrade.ON` set to true, the spec
  failed on each; both were put back.

### The Roblox pages each API use was checked against

All on create.roblox.com/docs, as served on 13 December 2026.

- `PolicyService:GetPolicyInfoForPlayerAsync(player)`: `reference/engine/classes/PolicyService`. It yields and
  returns a dictionary; the page's samples call it in a `pcall` and read `ArePaidRandomItemsRestricted`. The page
  has no table of fields and does not say whether a server may ask for any player (its samples pass the local
  player).
- The two fields' meaning: `production/monetization/paid-random-items`. `ArePaidRandomItemsRestricted` true: "the
  user cannot interact with paid random item generators". `IsPaidItemTradingAllowed` true: "the user can trade
  virtual items that they purchased with game currency or Robux"; false: no access to trading. Odds must be shown
  as percentages that add up to 100% before a paid random purchase.
- `AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)` and `LogCustomEvent(player, eventName,
  value, customFields)`: `reference/engine/classes/AnalyticsService`. Neither is marked deprecated.
- How a funnel counts: `production/analytics/funnel-events`. A repeated step counts once; a later step logged
  without the earlier ones marks them complete; events are only sent from a server of a published game; after a
  change to the steps the dashboard's date range should start after the change.
- The limits: `production/analytics/event-types`. 120 + 20 a player events a minute, 100 custom event names (the
  game uses 8), 3 custom fields, 10 funnels of up to 100 steps (the game uses 1 of 26).
- No new DataStore call was written (the save kit's one `UpdateAsync` is as it was) and no text filtering: the
  game still has no box a player can type in.

### Remote contract

- `trade_ask` has one more refusal, `trade_policy` ("Trading isn't open to your account"). When it is the other
  player whom Roblox's rules stop, the answer is the existing `trade_off`, so nothing about them is told.
- Two new attributes on the player, set by the server: `Unsaved` (true while saving is in trouble) and
  `PaidRandomOk` (true once Roblox has said paid random items are not restricted for them).
- Kit Saves' `onStatus` may now be called after the load, with "unsaved" and later "online". Animal Stations is
  the only game that passes `onStatus`.
- No request was added, removed or given another argument.

### Changes to the numbers

All drafts, each under spec.

| What | Before | After |
|---|---|---|
| The Wild Egg opens | at battle 5 (decision 0134) | from the start |
| The Oasis, Ivory and Legend Eggs open | with the bosses of regions 4, 8, 10 | 3, 4, 5 |
| The Mythic, Divine and Celestial Eggs open | at waves 140, 180, 230 (never) | with the bosses of regions 6, 8, 10 |
| Oasis, Ivory, Legend Egg | 10,000, 80,000, 250,000 | 5,000, 9,000, 15,000 |
| Mythic, Divine, Celestial Egg | 25,000,000, 200,000,000, 3,000,000,000 | 25,000, 75,000, 220,000 |
| Looks at a save another server holds, in the two minutes before the kick | 24 looks of three calls, over four minutes | 24 looks of one call, two minutes |
| Failed flushes in a row before the player is told | never told | 3 (nine failed calls, 20 seconds or more) |
| Funnel steps | 10 | 26 |

The save's shape is unchanged: `StationProgress.sanitize`, `defaults` and `VERSION` are untouched. No egg, animal
or coat was added, so an older server strips nothing. A lower price gives nothing back to a save that bought at
the old one.

### Readings of a suggestion

- Card 56, which eggs move. The task's brief spoke of the four best eggs and of changing no other price. The
  card itself lists Oasis 3, Ivory 4 and Legend 5 as well, and the brief's reading cannot be built: with the
  Legend Egg left at region 10 for 250,000, an egg above it would have to cost between 250,000 and 254,960 (ten
  replays of region 10), so three eggs would share a band of 2%. The card's list was built, and the three eggs it
  moves were priced again, as the house rule says ("an egg whose `wave` moves must be priced again"). No other
  price changed: the Wild, Safari, Golden and Dusk Eggs, every building and everything else are as batch 6 left
  them. If the smaller reading was meant, this card is one commit to take back.
- Card 56, the prices. Each is a round number at about 8.5 replays of its region, inside batch 6's 5 to 10.
- Card 56, the Crown Egg. The card's title says four eggs and its list places three. The Crown Egg is empty on
  purpose (decision 0137) and "cannot be bought", so it was left at wave 260.
- Card 56, the Wild Egg. Opening it from the start takes back decision 0134 (SHANNON, 2026-11-29: "lock the wild
  egg behind wave 5"). The card asks for it, because the campaign's best battle first moves at 10, when the
  Safari Egg opens too.
- Card 56, the Golden Egg. Not in the card's list. It is still `wave = 5`, which in the campaign means the
  Region 1 boss.
- Card 55. "Make B only close the window": the branch was deleted, and so was the B on the Fight button, which
  would have been a lie. Nothing else about that button changed.
- Card 66, "three failed saves in a row". A save is a flush, and a flush is already three tries, two and four
  seconds apart. So one bad write that a retry mends is not even one failure, and one failed flush that the next
  one mends says nothing. Three in a row are nine failed calls over 20 seconds or more.
- Card 66, where the words are. A plain strip of its own in `LoadCover.client.luau`, which already says what the
  save is doing at a join, and not a toast: it stays for as long as the trouble does. Another agent is working in
  the `Hud*` files.
- Card 66, "log it". The existing `SaveTrouble` event, with the status "unsaved". It is logged once for each
  spell of trouble, not for each failed write.
- Card 67, "apply live price changes only when a server starts". All four live values, not prices alone: the
  replay share, the coin boost and the hatch time are read by the same twice-run changes. The first reading still
  comes a moment after the server starts (the defaults are in place until ConfigService answers).
- Card 68, when to ask. Once as the player loads, kept for the session, never inside a request: a request that
  waited on Roblox between its checks could act on a trade that had changed meanwhile.
- Card 68, "any shop shelf". The shelf's prompt is on the client, so the server publishes its answer as an
  attribute and the shelf reads it. A receipt that Roblox sends is still granted whatever the attribute says: the
  player has paid.
- Card 68, links. The finding lists none and the game shows none, so nothing asks about external links.
- Card 70, "each campaign level and region". The nine battles before the first boss are a step each, and then
  each region's boss: where new players are expected to stop is seen battle by battle, and later only region by
  region. The finding's "First upgrade" and "First training" are not steps: a player may do them at any time, and
  a step logged out of order marks every step before it as done.
- Card 70, the finding's `RumbleLeft`. Not built. A battle can be left five ways (LEAVE, another start, travel,
  idle, leaving the game), and the funnel's last step already shows where a player stopped.
- Card 73, "walk the server's request table". The table cannot be loaded under Lune, so it is read as text. A
  first draft also counted each handler's arguments against its validators; it was dropped, because the `wave`
  handler rightly takes one more (`continuing`, which only the server passes) and the router already refuses any
  argument a client adds.

### Reasoned, not tested

- Everything in `StationsServer.server.luau`, `Analytics.luau`, `LiveConfig.luau`, `BestBoard.luau`, kit
  `Saves.luau` and the client files: they compile (`Compile.spec`) and were read against the code round them.
  None can run under Lune.
- Card 55: read. `hot.sheet and S.openName == hot.sheet` is the branch every dock key closes its menu by.
- Card 66: the kit's count and its two calls are under spec. That the strip shows, where it sits on a phone, and
  that it clears, are not: no DataStore can be made to fail in Studio by hand without a test hook.
- Card 67: the one-call load is under spec. `waitBusy` taking two minutes follows from it (24 rounds of 5
  seconds) and was not timed. The name lookup and the single reading of the Configs page were read.
- Card 68: never called. Whether a server may ask for any player is not on the page; if it may not, every ask
  fails and everyone reads as "not allowed", which keeps trading and the shelf shut and is seen at once in a
  test. In Studio `PolicyService` may answer differently from a live server.
- Card 70: no event was sent (Roblox takes them only from a published game's server). The step numbers were
  checked by reading. On the old path the intro's "won" steps are logged from `soloShow`'s report, which is also
  called when a show is cleared early, so a battle abandoned there can count as won.
- Card 56: the walls of batch 6 (stat levels 40, 50, 60 for regions 8 to 10) were measured with commons and
  rares. A player who buys Legend Eggs after region 5 and Mythic Eggs after region 6 meets softer walls. Not
  measured again.

### Not done

Steps for SHANNON on Roblox's website (REL-8), none of which code can do:

1. Game Settings of the public place: Max Players 9. The Studio place is at 12.
2. Create the public experience under the same account that uploaded the models, not under a group, or every
   animal, building and enemy is missing.
3. The creator account: age check, ID verification and 2-step verification.
4. The content ratings questionnaire, after the name, description and genre are set. Fantasy violence against
   human-like knights with no blood, mild fear, the gambling question as card 69 is decided, "users can talk to
   each other" yes, digital purchases yes once a product is on sale.
5. Reaching under-16s (Kids and Select): the fee or two months of Plus or Premium, then the 100 plays and the
   safety review. Progress is under Publish Settings, Manage Audience.
6. The store page: "Courtesy of APM Music" and "Courtesy of Pro Sound Effects" in the listing.
7. Search the store name on Roblox and in a trade mark register before paying for advertising.
8. After the first publish of this build: in the Analytics dashboard set the funnel's date range to start after
   it, because the steps changed. The first days will show old saves entering at a boss step.
9. An event's coin boost or a price change on the Configs page now reaches new servers only: restart the servers
   to start it everywhere.

Left for another task:

- `.github/workflows/publish.yml` still says Max Players 3 in a comment. This batch may not edit workflows.
- Before a Robux animal goes on sale (REL-8): its coat's chances shown as percentages that add up to 100%, or
  the coat fixed. The check built here only keeps the shelf from players Roblox restricts.
- Before `StationTrade.ON` is set: see `trade_policy` and `trade_off` refuse in a test place with a restricted
  test account.
- REL-19's larger tests: a golden save kept in `tests/fakes` and loaded by every later build, a test that drives
  each handler (it needs a fake `game` or a test place), the wave wait as a pure rule, the engine smoke check of
  REL-17. `RUMBLE_OPEN = true` cannot be "run through the specs": no pure rule reads the switch.
- REL-18's two specs that read `BETA_GIFT` as set, and the welcome notice, are card 74's.
- For SHANNON: with the eggs open by region, the egg below the best at battle 100 is the Divine Egg, from fishing
  (3% to 8.4% of casts), every Breach and two star chests; and the wheel's and the daily gifts' best egg is the
  Celestial Egg. Batch 6 cut these sources by shop price; by what hatches they are now far richer. One way: give
  "two below the best" there, or a named egg.
- For SHANNON: the Golden Egg still opens with the Region 1 boss, beside the Safari Egg.
- The HUD's words for a locked egg still say "wave" ("Beat wave 30 to unlock"). The numbers are right; the words
  are the other batch's.
- The game design document's line on eggs was out of date before this batch (it says they unlock by player
  level) and was not touched.
- Nothing was seen in Studio. To check there: the list in `studio/tasks/STATION-292.json`.

## Batch 9 (STATION-295): the world, the waste and the records

Six cards, each answered "Fix it as suggested": 54 (wave words in the campaign), 63 (two ways out of bounds), 64
(eight kinds of waste), 65 (downloads nothing uses), 72 (a written playtest) and 74 (the records and the pipeline).
`RUMBLE_OPEN` is still false, so the public plays the wave fights and only the admin plays Rumble Turns: nothing the
wave fights use was removed, and no line a wave player reads stopped saying "wave". Nothing in this batch was run in
Roblox Studio or on a Roblox server.

### Built

- Card 54, the words (PLAY-22, PLAY-24, HUD-26). For whoever plays Rumble Turns: the portal window is the "War Map"
  and hides "Best: wave" outside the Rift Dive tab; To battle reads "Region r · Level k"; the travel list says
  "Battle arena"; a locked egg, its toast and its unlock card name the region's boss; the arena's prompt reads "Open
  the War Map"; the Windmill, trading and coat lines say "battle"; the loading tip about parties is left out.
  `RumbleCampaign.gate(wave)` and `here(profile, size, now)` hold the arithmetic, under spec.
- Card 63, the wall (WLD-8). A ranch's unseen wall starts at the land's depth (`Valley.DEPTH`, 44). The lowest
  ground under its circle is 28 studs down (measured with Lune on `ValleyMap`).
- Card 63, the sails (WLD-6). The server keeps network ownership of the Windmill's hub (`SetNetworkOwner(nil)`,
  once the ranch is parented).
- Card 64, what a device animates (WLD-14, WLD-15). A creature whose root has not streamed in is skipped, and its
  spells and powers stopped. A health bar is hooked when its box arrives, once.
- Card 64, the Hall of Fame (WLD-9). Rebuilt only when its four animals or their owners change.
- Card 64, the land (WLD-10). One ranch's land is written at a time.
- Card 64, the pictures (WLD-5). The server publishes the intro's four models first and the rest once nothing else
  is loading, or after 30 seconds.
- Card 64, the pets and the leavers (WLD-12, SRV-13). A pet's ground ray skips characters and things nobody
  collides with; a player who has left is given no new pet and no board entry.
- Card 65, the models (REL-6). The 26 jointed models nothing uses are gone from the Blender manifest and uploaded
  list and from `StationAssets` (252 assets). A spec holds that no animal model is unused.
- Card 65, the modules (REL-20). `stations.project.json` lists the 27 shared modules this game requires, one by one.
  A spec reads the requires and fails on a missing or an extra one. A local `rojo build` passed `check-place`.
- Card 72 (REL-15). `release/stations-staging-playtest.md`: thirteen checks, with the build stamp.
- Card 74, the runbooks (REL-2). Both give the rule for a store's name (set and suffix) and no bare names; erasure
  also covers partners' ledgers.
- Card 74, the decisions (REL-14). `docs/checkpoints/STATION-DECISIONS.md`: ten lines, each with a recommendation.
- Card 74, the notes (REL-16). The head of `src/stations/CLAUDE.md`, the design doc's pitch and "Not built yet", the
  polish plan (marked superseded) and the handoff's line about the test place. The other lines the finding named
  were already right.
- Card 74, the end of the beta (REL-18). `StationNotices.welcome(beta)` writes the welcome without the beta once
  `BETA_GIFT` is nil, and the two specs that read the gift skip then. Tried: with `BETA_GIFT = nil` the one failing
  test is the release switch's own line. The switch was not changed.

### Remote contract

No request, message or attribute was added, removed or given another argument.

### Changes to the numbers

No price, pay or odds changed.

| What | Before | After |
|---|---|---|
| Stations assets | 278 | 252 |
| Shared modules in the place | 54 | 27 |
| A ranch wall's foot below its ranch | 0 studs | 44 studs |

### Readings of a suggestion

- Card 54: "Wave 1/2" inside a battle and "Wave 2 comes on!" stay: a real second group of enemies. The Rift Dive tab
  keeps wave words, because it is the wave fights.
- Card 64: an animal that has not streamed in is skipped. Nothing asks whether an animal that has is on the screen.
- Card 65: "send only this game's rules files" is done in the project file, not by moving files, so no `require`
  changes.

### Reasoned, not tested

- Every HUD, client and server change of cards 54, 63 and 64 compiles (`Compile.spec`) and was read against the code
  round it. None can run under Lune, and no label's width was seen.
- Card 63: `SetNetworkOwner` and the wall were never run. In Studio: the hub's `GetNetworkOwner()` is nil, and
  nobody can swim under the wall.
- Card 64: nothing was measured on a live server. Nine players who join together may wait up to about 18 seconds
  for their land (the loading cover holds 20). On a new server the menus' pictures arrive later, up to 30 seconds.
- Card 65: the built place was checked for its tree and script counts, not played.

### Not done

- Until Rumble Turns is open, what every player shares keeps its wave words: the hub's "Wave Portal" sign and name,
  the Breach's lines and the welcome notice that name it, the hub board's "WAVES" line and "No best waves yet", and
  the player list's "Best wave".
- A sleeping Titan's open eyes (WLD-15): none of today's skinned models has eye parts listed in `StationAssets`, so
  there is nothing to close. Only its "z Z z" and health bar are mended.
- The clips' memory (WLD-16): the card says it can wait.
- REL-7, the image ids: the upload key lacks `legacy-asset:manage`.
- REL-3, marking tasks accepted: after the playtest, by someone who did not write them (row 3 of the checkpoint).
- The playtest itself: it needs real people and real phones.

Steps for the owner:

1. Add `legacy-asset:manage` to the `assets` environment's key, then re-run "write the assets module"; the image ids
   can then be filled in (REL-7).
2. The removed models' uploads stay on the account. The upload workflow's `archive` input takes their decal ids
   (rows in `docs/assets/register.md`); Roblox archives no models or images.
3. Save a dated copy of ForgeGUI's terms and of your plan's page into `docs/assets/`, for the register to point to
   (REL-24).
4. In `.github/workflows/publish.yml`'s head comment, "Max Players 3" should read 9 (REL-16). REL-22's other gaps
   were closed by decision 0169; `stations-staging` still publishes any branch.
5. Run the playtest, and save that run's manifest under `release/manifests/`.

Found on the way, for a later task: `BestBoard` and `TradeLedger` call `Saves.suffix()` with no production id, so
they would stay in `_staging` if the profiles were moved (SRV-7).

## Opened to everyone (STATION-296)

On 13 December 2026 the owner said to begin the new turn-based battles for everyone. `StationConfig.RUMBLE_OPEN`
is true. The signs, the welcome note, the Breach lines and the player list now say battle and War Portal.

Still to do before the game is published with this:

- A Studio Play check as a new player, at phone size too and with added network delay (batch 3's list).
- The battle's cards and planning box do not fit a phone (sweep card 38), and a gamepad cannot finish a battle's
  menus (card 41). Both now reach every player.
- The real-time waves are no longer offered in the campaign; retiring their code is sweep card 57.

## Sound (STATION-297, sweep card 25)

The owner picked nine ForgeGUI takes on 13 December 2026: a track for the ranch, one for the hub, one for battles
and one for bosses, and sounds for a boss arriving, an egg cracking, a training point, a power card and a blow.

- One looping track plays at a time, in the Music group, so the player's Music volume covers all four: a battle's
  while one is on, else the ranch's or the hub's by where the camera is.
- The turn-based battle had no music at all. It now has the battle or boss track, the win and lose stings the
  real-time fights already used, the power sound and the blow.
- The win and lose stings stay the licensed APM ones; none were generated.
- Volumes are set from the files' loudness, not by ear. Nothing here has been heard in Studio.


## The battle screen (STATION-298, sweep cards 38, 39, 41, 44 and the campaign's camera and lands cards)

The owner asked for a battle screen that is less still and that works on phones and gamepads, and for a stamina bar
that stays small however large the pool.

- **Phones:** the team is a column of chips up the left side, the bottom box is short and grows only for a menu, the
  moves stand in one row, and buttons are thumb-sized. A tap on a foe picks it.
- **Gamepads:** Select leaves, Y is x2, X is SKIP, each shown on its button; the hints name A.
- **Every screen:** after a move and its target (or Guard) the menu moves to the next animal, then to GO. The camera
  sways while nothing else moves it (off with reduced motion), looks from the other side when a tall animal would
  hide the foes, panels spring in, health bars drain, embers drift.
- **Regions:** a campaign battle is tinted with its land's War Map colour and names it in the top bar.
- **Stamina:** one gauge of a fixed width with the numbers on it.
- **Framing** (the owner: "much of the battle if framed very far to the left"): one home angle for every team, from
  the side of the line, the Legion on the left and the team on the right, in the screen's middle. It replaces the
  earlier special case for tall animals.
- **Projected damage** (the owner: "so players know when the enemies will be knocked out"): over each foe, and in a
  row under the top bar while the camera is on an animal. "KO!" when Good presses fell it, "KO if perfect" when only
  Perfect ones do. On a desk each foe also says what it will do and to whom.

The Legion's animations are unchanged, at the owner's word.
