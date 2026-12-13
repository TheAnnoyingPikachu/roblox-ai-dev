# 0168: Animal Stations: the QA sweep before the public beta, and its fixes

Date: 2026-12-12. Status: accepted (SHANNON's answers on the Workboard, 2026-12-09). Tasks: STATION-284 (batch 1),
STATION-286 (batch 2), STATION-287 (batch 3); later batches add their own sections here.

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
