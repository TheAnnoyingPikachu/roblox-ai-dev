# 0167: Rumble Turns: the campaign and the intro, built from SHANNON's answers

Date: 2026-12-08. Status: accepted (SHANNON's answers on the Workboard, 2026-12-08, and "go ahead and built the new
intro and the ten stages as youve presented them to me here"); every number is a draft. Tasks: STATION-281 (the
campaign), STATION-282 (the intro). Builds decision 0166's plan.

## SHANNON's answers (Workboard, 2026-12-08)

| Question | Answer |
|---|---|
| What sets a battle's strength | the battle's number against the team's power |
| The ten regions' foes and bosses | as listed |
| A trick in each region | none at launch: enemies and numbers only |
| The two bosses with no model | swap them for bosses that exist |
| A run that ends early | nothing counts until the boss falls |
| Losing the connection mid-run | the run is kept for an hour and resumes on that level |
| Pay | today's wave pay for the same number, and a card chest at each boss |
| Stars | win, nobody knocked out, S or better |
| Region 1 for a new player | softer: Good presses and Good dodges finish it |
| Before the first Titan | fight with three |
| The unlock ladder | as listed |
| The intro | three battles as planned |
| First cards | nine starter cards with the starter eggs |
| The 300 real-time waves | retire them |
| Boss Rush | turn-based (later) |

Earlier answers that still bind (2026-12-05): a loss or backing out goes back to level 1; "backing out ... gives you
the rewards"; health carries with a 25% floor; the hand carries; cards only from chests; duplicates sell for coins
(not built here).

## The design

### A. Who may play it: one switch

`StationConfig.RUMBLE_OPEN = false`. While it is false only admins start a campaign stage in Rumble Turns or see the
new intro; everyone else keeps today's real-time waves and today's intro, untouched. Reason (repo rule 4): a turn's
grades still come from the client, and here they decide wins that pay. The switch turns on in the task that makes the
server judge the presses (not this one); the real-time waves retire then. Mark it with a `shortcut:` comment.

### B. Bosses

No stand-ins and no `title`: region 5's boss is the Ogre Commander and region 10's the Ancient Alpha Dragon, both
under their own names. Nine bosses cover ten regions, so the Ogre Commander leads regions 5 and 8.

### C. Strength by battle number

Battle `n` = (stage - 1) x 10 + level. Its foes are sized as if the player's team had exactly the power of today's
wave `n` (`LevelRules.power(n)` against `BattleRules.teamPower(team)`): a team at that power gets the fight the admin
test has always given, a stronger team an easier one, a weaker team a harder one. So a foe's health and hit depend on
`n` and not on who fights it. The admin test (`rumble_start`) keeps sizing from the team, so any test team can try
any region.

### D. Region 1 is softer

`RumbleRules.STAGES[1].ease`: one number on region 1's foes' health and hit, set with a bot so that a team of three
at the battle's power, pressing Good and dodging Good with plain moves and no cards, finishes the region in at least
18 of 20 runs. Region 2 is checked with three animals too (the first Titan comes at the second boss).

### E. What opens when (by the player's best battle)

- Cards: from the first battle. The deck is every card the player owns.
- Sell, combos and items: once region 1's boss has fallen (best battle 10 or more). Before that the rules refuse them
  (`locked`) and the HUD hides them.
- Chests hold ★ cards in region 1, ★★ too from region 2, ★★★ too from region 5, and move cards from region 3.
- The Titan: whoever owns one fields it; until then the team is three.

### F. Cards a player owns

The save keeps `cards`: a count for each kind (`a1` to `a3`, `d1` to `d3`, `u1` to `u3`, `sweep`, `double`, `drain`).
Nine starter cards (three ★ of each suit) come with the starter eggs; a save that finished the intro before this gets
them when it is read. A boss's chest gives 3 cards the first time its region is cleared and 1 on a replay, rolled on
the server. No collection screen, no selling duplicates and no packs here.

### G. Pay, and "nothing counts until the boss falls"

- Each level won banks the replay share (40%) of today's wave `n` pay at once: coins, player XP, samples. That is the
  reward backing out keeps.
- When the region's boss falls for the first time: the rest of the ten levels' first-clear pay, the stars of all ten
  levels, the player's best battle moves to the region's last, and the chest opens. Until then no star, no unlock and
  no first-clear pay is given. This reading of the two answers is Claude's.
- Stars a level: one for the win, one with nobody knocked out in it, one for a level rating of S or better. They are
  kept in today's `stars` string at the battle's number, never lowered.

### H. A run: losing, backing out, losing the connection

- A loss or backing out (`rumble_leave`) ends the run: the next start is level 1.
- Leaving the game without backing out keeps the run: the save holds a snapshot taken as each level begins (stage,
  level, seed, each animal's health share, the hand, the points, RUMBLE!'s charge, each level's stars so far, the
  time). Starting that region again within an hour resumes that level from its start; after an hour, or with a team of
  a different size, the run is gone.

### I. The way in

The War Map's launch panel starts the region's stage (or resumes it) when the player may play it (A); its ten nodes
show how far the best run got. Solo only. The picker under the admin menu stays as the test.

### J. The intro (three Rumble battles, cannot be lost)

As decision 0166 planned: the Professor's four, who cannot fall; one wave a battle; each lesson waits until it is done;
Skip throughout; then the starter eggs hatch as today and the nine starter cards are given.

1. Three Shadow Knights: moves and presses. No cards, no stamina shown, no dodges (the team blocks by itself).
2. Two Shadow Knights and a Heavy Knight: a fixed hand of ★ cards, stamina and the chain; then a ★★ card.
3. The Dark Drake and two guards: dodges, Guard, then RUMBLE! from a charge that starts nearly full.

Each battle ends within a few turns whatever is pressed. Today's intro stays in the code for everyone the switch (A)
keeps out.

## Not in this build

The server judging the presses (so the switch stays off), the regions' tricks, squads, easy and auto modes, a card
collection screen, selling duplicates, card packs, Boss Rush, and retiring the real-time waves.

## Built: the rules and the save (STATION-281, 282)

2026-12-08. The pure rules, the save and their specs are built; the server and the HUD do not call them yet, so
nothing a player can see has changed. Checked with `lune run tests/run`, stylua and selene only: nothing was run in
Roblox Studio.

### Names and signatures

`src/shared/RumbleRules.luau`

- `RumbleRules.new(team, titan, items, seed, opts: Options?): Battle?` (was `new(team, titan, items, seed, at)`). Nil
  only when `opts.resume` is given with a team of another size. No options: the admin test at stage 1.
- `Options = { stage: number?, campaign: boolean?, deck: { string }?, locked: boolean?, resume: Snapshot?,
  scripted: Script? }`
  - `stage`: 1 to 10 (1 when not given, the last when past it).
  - `campaign`: foes sized by the battle's number (C). Left out, they are sized from the team, as the admin test does.
  - `deck`: the kinds of the cards owned; an unknown kind is dropped. Left out: the test deck of fifteen.
  - `locked`: `check` refuses a sale and an item with the code `"locked"`, and no combo forms (`combos` returns none).
  - `resume`: a `Snapshot`. The battle takes the snapshot's stage and seed (not `opts.stage` or `seed`) and begins at
    its level's start: the same foes, each animal's health share, the hand (a card no longer owned is left out), the
    points, the sets, the charge and the stars. Items are filled, as at any level's start.
  - `scripted`: a `Script` (the intro's battles).
- `Snapshot = { stage, level, seed, hp: { number }, hand: { string }, points, sets, charge, stars: { number } }`:
  numbers, strings and lists of them only. `hp` is each animal's health share (0 to 1), `hand` card kinds, `stars`
  one for each level already won.
- `RumbleRules.snapshot(b): Snapshot`: the level being played as it began (`b.began`). The same table whenever it is
  asked during the level.
- `Script = { foes: { string }, hand: { string }, charge: number?, ready: number?, immortal: boolean?,
  block: boolean?, health: number?, hp: number?, dmg: number?, floor: number? }`: one wave of `foes` ("*" before a
  boss's id, "!" before an elite's), then "cleared". `hand` is the whole deck, dealt in order. `charge`: RUMBLE!'s
  charge at the start. `ready`: from this turn on the charge is full whatever was scored. `immortal`: no hit takes
  an animal's last point of health. `block`: no dodge phase, the team blocks every hit by itself (the "hit" events,
  marked `auto = true`, come in the same list as the turn's). `health`: the team's health times this (the foes are
  sized without it). `hp`, `dmg`: the foes' health and hits times these. `floor`: a Miss press of a move still pays
  this share of its damage (it adds nothing to the chain or the score). Region 1's `ease` does not apply.
- `RumbleRules.number(stage, level): number`: the battle's number, (stage - 1) x 10 + level.
- `RumbleRules.sized(n): (number, number)`: the average health and damage of an animal of a team of three as strong
  as today's wave `n`. A campaign battle's foes are sized from these in place of the team's own averages.
- `RumbleRules.CARD_KINDS`: `a1 a2 a3 d1 d2 d3 u1 u2 u3 sweep double drain`. `RumbleRules.kindOf(card): string`.
- `Stage` lost `title` and gained `ease: number?`. Stage 5's boss is `ogre_commander`, stage 10's
  `ancient_alpha_dragon`; a foe's name is always its own.
- New battle fields: `campaign: boolean?`, `locked: boolean?`, `scripted: Script?`, `base: { hp, dmg }` (the team's
  averages), `fell: boolean` (an animal was knocked out in the level being played), `stars: { number }` (by level,
  this run), `began: Snapshot`. The "won" event carries `stars`.
- `RumbleRules.dodge(b, grades, auto: boolean?)`: `auto` is for the rules' own blocks. The server never passes it.

`src/shared/RumbleCampaign.luau` (new; pure, a profile in and out like StationProgress)

- `canStart(p, stage): (boolean, string?)`. Codes: `"stage"` (not a whole number from 1 to 10), `"closed"` (the best
  battle is under the region before's last), `"no_team"`.
- `unlocks(best): { sell: boolean, combos: boolean, items: boolean }`: all three from best battle 10.
- `deck(p): { string }`: every card owned, as kinds.
- `options(p, stage, size, now): RumbleRules.Options`: `stage`, `campaign = true`, the deck, `locked` until best
  battle 10, and `resume` when a run is kept. `size` is the team's, the Titan counted.
- `kept(p, stage, size, now): RumbleRules.Snapshot?`: the save's run when it is this stage's, for a team of this size,
  and not older than an hour.
- `keep(p, snap, now): Profile` and `drop(p): Profile`: store the run with the time, or clear it.
- `bank(p, stage, level): (Profile, boolean, string?, Pay?)`: a won level's replay share of wave `n`'s pay (through
  `StationProgress.payout`, so the Trophy Lodge and the Gilded coat count), at once. `Pay = { coins, xp, samples }`.
  Codes: `canStart`'s, and `"level"`.
- `settle(p, stage, stars, rng): (Profile, boolean, string?, Settled?, Rng.State)`: the boss has fallen. `stars` must
  be ten numbers (`b.stars`), else `"stars"`. `Settled = { first, coins, xp, samples, cards: { string } }`. First
  clear (the best battle was under the region's last): for every level above the best battle, its full pay less the
  replay share already banked; the best battle moves to the region's last; 3 cards. Replay: 1 card. Both: each
  level's stars written at its battle's number, never lowered; the cards added; the run cleared.
- `holds(stage): { [string]: number }` (each kind's weight in that region's chest, 0 when it does not hold it) and
  `chest(stage, n, rng): ({ string }, Rng.State)`.

`src/shared/StationProgress.luau`

- `addCards(p, cards: { [string]: number }): Profile`: adds counts by kind, each kind capped, unknown kinds left out.
- `export type Run = RumbleRules.Snapshot & { at: number }`.

`src/shared/StationIntro.luau`

- `StationIntro.RUMBLE`: three of `{ teaches: string, lessons: { string }, scripted: RumbleRules.Script }`.
- `StationIntro.rumble(k, seed): RumbleRules.Battle?`: battle `k` for the Professor's four (locked); nil past the
  third.
- `StationIntro.finish` also gives the nine starter cards. `StationIntro.FIGHTS` and everything that plays it are
  untouched.

`src/shared/StationConfig.luau`: `StationConfig.RUMBLE_OPEN = false`, with its `shortcut:` comment. Nothing reads it
yet.

`src/stations/Rumble.luau`: the admin test calls `new(..., { stage = stage })`: as before, foes sized from the team,
the test deck, nothing locked.

### New fields of the save

`StationProgress.VERSION` is 9.

- `cards: { [string]: number }`: a count for each of the twelve kinds, every one present (0 in a new save).
  `sanitize` keeps known kinds as whole numbers from 0 to `MAX_CARDS` and drops the rest. A record with no `cards`
  whose `intro` is done gets the starter cards there, once: after that write the record holds `cards`.
- `run: Run?`: the snapshot and `at` (os.time when kept). `sanitize` never repairs it: it is dropped unless `stage`
  is 1 to 10, `level` 1 to 10, `seed` 1 to 2147483646, `at` a whole time, `points` 0 to 1e7, `sets` a whole 0 to 1e5,
  `charge` 0 to 500, `hp` a list of 1 to 4 shares from 0 to 1, `hand` a list of at most 22 known kinds, and `stars`
  a list of exactly `level - 1` numbers from 1 to 3; and it is dropped once older than an hour. Unknown keys are not
  kept and `at` is never ahead of the clock.

`StationProgress.public` passes both to the client as they are.

### Constants

| Constant | Value | Note |
|---|---|---|
| `RumbleRules.SIZE` | `hp = { 1.77, 0.57 }`, `dmg = { 0.2, 0.58 }` | health 1.77 x P^0.57, damage 0.2 x P^0.58, P the wave's power; fitted, below |
| `RumbleRules.STAGES[1].ease` | 0.5 | set with the bot, below |
| `RumbleCampaign.OPEN_AT` | 10 | Sell, combos, items (E) |
| `RumbleCampaign.CHEST` | `first = 3`, `replay = 1` | (F) |
| `RumbleCampaign.STARS_FROM`, `MOVES_FROM` | `{ 1, 2, 5 }`, 3 | the region a chest first holds ★, ★★, ★★★ and move cards (E) |
| `RumbleCampaign.STARS_WEIGHT`, `MOVE_WEIGHT` | `{ 6, 3, 1 }`, 2 | how likely each kind is; not in the design, Claude's draft |
| `StationProgress.STARTER_CARDS` | `a1 = 3, d1 = 3, u1 = 3` | (F) |
| `StationProgress.MAX_CARDS` | 99 | not in the design, Claude's draft |
| `StationProgress.RUN_SECONDS` | 3600 | (H) |
| `StationProgress.MAX_HAND` | 22 | 4 at the start and 2 picked after each of 9 levels |
| The intro, all three | `health = 4`, `floor = 0.4`, `immortal` | |
| The intro, battles 1 and 2 | `hp = 0.45`, `block` | knights of 61 health |
| The intro, battle 3 | `hp = 0.3`, `charge = 90`, `ready = 2` | knight 40, drake 227, ogre 61 health |

What `sized(n)` gives (health, damage): battle 1: 65.6, 7.9. 2: 67.4, 8.1. 9: 74.6, 9.0. 10: 97.0, 11.8.
11: 77.8, 9.4. 20: 119.2, 14.5. 50: 239.1, 29.4. 100: 905.0, 114.1. A boss battle's numbers are above the next
region's first because the wave's power is (x1.5 on a boss wave).

### Measured

**The fit behind `SIZE`.** A team's power grows faster than its health and damage (Defence, Speed, Stamina and Mana
count in it), so the starter teams and trios of one of each class at every stat level were fitted, by bands of
power. Against five plain trios at stat levels 0 to 140 the fit gives 0.93 to 1.10 of the team's own average health
and 0.72 to 1.16 of its own damage. The spec holds it inside 0.7 to 1.4. It was fitted on teams of three: a team with
a Titan is stronger than the fit says for its power.

**The bot.** Decision 0166's: each turn every standing animal uses its heaviest move on the first standing foe;
every press gets the same grade and every dodge the same grade; it plays no card (it takes the first one offered
after a level and never plays it), no item, no Guard and no RUMBLE!. 20 runs a row, seeds `seed x 7717`, three
animals, no Titan. "Cleared" is the boss down.

**Region 1's ease (D).** "A team of three at the battle's power" was read as an even match in every battle, which is
the admin test's sizing (C: "a team at that power gets the fight the admin test has always given"). Good presses and
Good dodges, runs cleared of 20:

| ease | Lion, Rhino, Flamingo | Jackal, Tortoise, Meerkat | Cheetah, Rhino, Giraffe | Lion, Tortoise, Meerkat (level 10) |
|---|---|---|---|---|
| 1 | 0 (falls at levels 5 and 6) | | | |
| 0.8, 0.7, 0.6 | 0 (falls at levels 8 to 10) | | | |
| 0.55 | 8 | 9 | 20 | 14 |
| **0.5** | **19** | **18** | **20** | **20** |
| 0.45, 0.4 | 20 | 20 | 20 | 20 |

Great presses and Great dodges clear it 20 of 20 at any ease. The spec replays the first column at the ease in the
code and fails under 18.

**Region 1 with real teams** (campaign sizing, ease 0.5, Good and Good unless said). 20 starter teams (average power 1800, the weakest 1192, against battles of power 566 to 1124): 20 of 20, 36 turns
on average; with every dodge missed, 19 of 20. The weakest trio there is (Jackal, Tortoise, Meerkat, power 833): 6 of 20 at stat level 0, 19 at
level 3, 20 at level 6. At ease 1 the starter teams clear it 3 of 20. Every press missed never clears it.

**Region 2 with three** (no ease: the design softens region 1 alone). An even match: Good and Good 0 of 20 (falls
at levels 5 to 7), Great and Great 20 of 20. Campaign sizing, Lion, Rhino and Flamingo, Good and Good: stat level 0
(power 1538) 0 of 20, level 5 (2014) 1, level 10 (2603) 17, level 15 (3146) 20; the 20 starter teams 1 of 20. Great
and Great: 20 of 20 from level 0. An ease of 0.5 on region 2 would take the even match to 18 to 20 of 20 (0.6: 3
to 7).

**Later regions** (campaign sizing, Lion, Rhino, Flamingo and an Elephant Titan, Great and Great, 5 runs each). Stat
level 30 (power 14,190) cleared regions 3, 5, 7, 8, 9 and 10 five times of five (27 to 87 turns); so did levels 70
and 140, faster. A Great dodge lets nothing through (`RumbleRules.LET`), so for a player who dodges Great a battle's
strength sets how long it takes and not whether it can be won.

**The intro** (20 seeds a row; the Professor's four at stat level 1 with four times their health: Jackal 836 health
and 35 damage, Tortoise 776 and 17, Flamingo 932 and 11, Elephant 2612 and 99; "lightest" is every animal's first
move on the first standing foe, "heaviest" its fourth). Turns to the end:

| | Every press missed, lightest | All Good, lightest | All Perfect, lightest | Every press missed, heaviest | All Good, heaviest | Lightest on turn 1, heaviest after (any grade) |
|---|---|---|---|---|---|---|
| Battle 1 | 6 | 3 | 3 | 1 | 1 | 2 |
| Battle 2 | 6 | 3 | 3 | 1 | 1 | 2 |
| Battle 3, RUMBLE! never pressed | 10 | 6 | 2 to 4 | 3 | 2 | 2 |
| Battle 3, RUMBLE! on turn 2 | 2 | 2 | | | | |

No animal fell in any run (the lowest health share seen was 0.37, in battle 3's ten-turn row). RUMBLE! with no mash
at all fells all three of battle 3's foes from full health in every seed tried (about 243 a foe against the drake's
227: a thin margin, which the spec holds). In battle 3 the first Legion turn was three arrows and a Stop and the
drake showed its Doom Slam on turn 2 in every seed. The spec plays all three with every press missed (6 turns at
most), all Good (2 or 3), and battle 3's RUMBLE! on turn 2 after a turn of Guards.

### Readings of the design, and where the build differs

- **A Miss press had to be given some damage in the intro.** In the rules a Miss pays nothing, so "ends whatever is
  pressed" could not hold. `floor = 0.4` is the smallest rule found: in a scripted battle only, a missed press of a
  move lands at 40%. Campaign battles are unchanged.
- **Battle 3's RUMBLE! is made ready, not earned.** Good and Miss presses score no points, so a charge that "starts
  nearly full" would never fill for them. `ready = 2` fills it at the start of turn 2.
- **Battle 3 without RUMBLE!** takes ten turns with every press missed and only the lightest moves: over "a few".
  It is the battle whose last lesson is to press RUMBLE!, which ends it.
- **A heavy first turn ends battles 1 and 2 at once** (the Elephant's fourth move alone fells a knight). The lessons
  are meant to come in order, so the HUD has to offer only the move a lesson is about; the rules do not hold a
  player to the lesson.
- **Stars are written on a replay too** (never lowered), so a region can be replayed for three stars. G speaks only
  of the first clear.
- **A save part-way through a region** (best battle 14, from the real-time waves) is paid the first clear only of
  the battles above its best; its first boss kill there still counts as a first clear for the chest.
- **`ease` softens region 1 in the admin test too**, so the admin test of region 1 is the campaign's region 1 for an
  even team.
- **`new` can return nil** (a resume with a team of another size), so its callers cast or check.
- **`unlocks` returns three flags that are always equal**: one rule today, three names for the HUD.
- **The hour runs from the last `keep`.** See the order of calls below.
- Not built here, as the design says: the server and HUD wiring, the regions' tricks, squads, selling duplicates.

### For the server and the HUD

Rule 4: every amount below is worked out on the server from the save and the server's own battle. A client sends a
stage number, a plan, grades and picks; never a level, stars, pay or cards. Each save change goes through
`saves.apply` with its inputs captured by value (the stage, the level, a copy of the stars, the rng state, the
time), because the change runs again at write time.

**Start or resume** (the War Map's launch panel; a new remote, or `rumble_start` with a campaign flag):

1. Refuse unless `StationConfig.RUMBLE_OPEN or isAdmin(player)`, and as `rumble_start` does when in a party.
2. `p` = the sanitized save. `RumbleCampaign.canStart(p, stage)`; send its code when refused.
3. `team = StationProgress.fighters(p)`; `titan` = the index whose `StationRules.role` is "titan", as `rumble_start`
   finds it.
4. `opts = RumbleCampaign.options(p, stage, #team, os.time())`. `opts.resume ~= nil` means it resumes.
5. `b = RumbleRules.new(team, titan, items, seed, opts)`. `items` is `{}` while `opts.locked`. Never nil here, since
   `options` only resumes for a team of the same size; treat nil as a fresh start anyway.
6. `saves.apply`: `RumbleCampaign.keep(p, RumbleRules.snapshot(b), now)`. This also replaces a run kept for another
   region: the save holds one run.

**A won level** (after `resolve` or `dodge`, when the events hold "won" and `b.phase == "pick"`):

1. `saves.apply`: `RumbleCampaign.bank(p, b.stage, level)` with the "won" event's `level`; show its `Pay`.
2. The player picks (`RumbleRules.pick`; with an empty offer the HUD sends an empty pick). Then, at the next level's
   start, `saves.apply`: `RumbleCampaign.keep(p, RumbleRules.snapshot(b), now)`.

**The boss** (the events hold "won" and `b.phase == "cleared"`):

1. `saves.apply`: `RumbleCampaign.bank(p, b.stage, 10)`, then `RumbleCampaign.settle(p, b.stage, stars, rng)` with
   `stars` a copy of `b.stars` and `rng` the server's state taken before the call; keep the state `settle` returns
   as the server's next. `settle` clears the run.
2. Show `Settled`: `first`, the rest of the pay, the cards by kind. Then the usual refresh of the save to the client.
3. Do not offer `rumble_again` on a campaign battle after "cleared" without going through Start again: a restart
   keeps the old options (the deck, `locked`) and nothing would be kept or gated.

**A loss** (`b.phase == "lost"`): `saves.apply`: `RumbleCampaign.drop(p)`. "Again" is Start again from level 1 (or
`RumbleRules.restart(b)` followed by `keep`, which is the same run from level 1 with a new seed).

**Backing out** (`rumble_leave`): `saves.apply`: `RumbleCampaign.drop(p)`, then `Rumble.stop` as today. What was
banked stays.

**A disconnect** (PlayerRemoving, or the place closing, with a campaign battle live): if `b.phase == "pick"`, first
`RumbleRules.pick(b, { b.offer[1].id })` (or `{}` when the offer is empty) so that the level just banked is not
played and banked again. If the phase is "plan" or "dodge" (or was "pick"): `saves.apply`:
`RumbleCampaign.keep(p, RumbleRules.snapshot(b), os.time())`, which starts the hour. If it is "lost": `drop`. This
must run before the save's last write.

**The intro's three battles** (for whoever step 1 of Start lets in, in place of `StationIntro.FIGHTS`):

1. `b = StationIntro.rumble(k, seed)` for `k` = 1, 2, 3; play it as any Rumble battle (the same `resolve`, `dodge`
   and events). Nothing is saved or paid in them and there is no `pick`.
2. `b.phase == "cleared"` ends battle `k`; after the third, the end of today's intro (`StationIntro.finish`, which
   gives the eggs, the coins and now the nine cards). Skip is as today.
3. The HUD walks `StationIntro.RUMBLE[k].lessons` in order (ids: `moves tap stop combo mash heavy`, then
   `hand stamina card chain stars wasted`, then `dodge dodge_stop guard charge rumble`) and offers only what the
   lesson is about. Battle 2's hand is dealt in the order `a1 d1 u1 a2`: the first card is the Attack ★ for the
   Jackal, the fourth the ★★.
4. In battles 1 and 2 there is never a "dodge" phase: the Legion's hits are "hit" events with `auto = true` at the end
   of the turn's own events. Battle 3 has the "dodge" phase; its first Legion turn is three arrows and a Stop, and
   on turn 2 the drake shows its Doom Slam.

**What the HUD reads on the battle**: `locked` (hide Sell, the items and the combo hints), `scripted` (the intro:
no level counter, no card offer; `scripted.block` means no dodges will come), `campaign`, `stage`, `level`, `stars`
(by level, this run) and the "won" event's `stars`, `rumble` against `RumbleRules.FULL`. `began`, `base` and `fell`
are the rules' own. On the save: `cards` (counts by kind), `run` (`stage`, `level`, `at`: the launch panel can offer
"Resume level N" when `run.stage` is its region; the server decides with `kept`), `best` and `stars` for the ten
nodes.

**Open for SHANNON** (nothing here was changed on Claude's own):

- Region 2 has no ease, and a trio that presses Good and plays no cards does not clear it before about stat level
  10. An ease of about 0.5 there would match region 1.
- Leaving the game mid-level resumes that level from its start, so quitting before a loss is a free retry of the
  level.
- The chest's odds (★ 6, ★★ 3, ★★★ 1, each move card 2) and the cap of 99 of a kind.

## Built: the campaign on the server and in the HUD (STATION-281)

The server calls the rules in the order given under "For the server and the HUD", and the War Map's launch panel
starts or resumes a region for whoever the switch lets in. The new intro (section J) is not in this part.

### The remote contract

A client sends a stage number, two item ids, a plan, grades and picks. The level, the stars, the pay and the cards
are the server's, from the save and its own battle (rule 4).

| Request | Arguments | What the server does |
| --- | --- | --- |
| `rumble_campaign` | `stage` (1 to 10), `items` (optional, "pods,horn") | Start or resume region `stage` with the player's own team. Refused: `admin` (not an admin while `RUMBLE_OPEN` is false), `in_run` (in a wave run), `loading`, `stage`, `closed` (the region before is not cleared), `no_team`, `busy` (no free arena), `arena`. The items are dropped while the save's battles are `locked`. A battle the player is already in is backed out of first. |
| `rumble_turn`, `rumble_dodge` | as before | As before. On a campaign battle the server then banks a won level, settles a fallen boss or drops a lost run, before the turn plays out. |
| `rumble_pick` | as before | As before, then the next level's start is kept in the save. |
| `rumble_again` | none | A campaign battle: only once it is lost or cleared (`phase` otherwise), and through Start again: the same region, the same items, the save's cards and locks as they are now. Any other battle: as before. |
| `rumble_leave` | none | A campaign battle: the run is dropped first. What was banked stays. |
| `rumble_start` | as before | The admin test, unchanged: it pays and saves nothing. Starting it from a campaign battle backs out of that battle. |

Starting a wave fight from a campaign battle also backs out of it.

The "rumble" message gains `note` beside `battle`, `events`, `busy`, `folder` and `centre`:

- `note.resumed`: the level a kept run goes on at, on the battle's first message.
- `note.banked`: `{ coins, xp, samples }`, what the level just won paid. Sent from the turn that won it until the
  pick is made.
- `note.settled`: `{ first, coins, xp, samples, cards }` with `cards` a list of card kinds ("d1", "sweep"), when the
  boss has fallen.

On the server, `Rumble.start` takes three more arguments: the options for `RumbleRules.new`, a function called
after each resolved turn and dodge (its result is the `note`), and the first `note`. `Rumble.battle(player)` gives
the live battle. In `StationsServer`: `campaignStart`, `campaignStep` (bank, settle, drop), `campaignKeep` (the kept
snapshot) and `rumbleOut` (backing out). Two names were added to the rules for this: `RumbleCampaign.left(b)` makes
an open pick (the first card offered) and returns the snapshot to keep, or nil after a loss or the boss, and
`RumbleRules.ofKind(kind)` gives a card of a kind for showing a chest.

A player leaving: `campaignKeep` runs in the save's `beforeFinish` and in the server's own `PlayerRemoving`, so it
runs before the last write whichever comes first; the second call finds no battle and does nothing.

### What the HUD shows where

- **Wave Portal, Campaign tab, the launch panel** (`HudWaveMenu.stagePanel`), for a player with the `Admin`
  attribute or with `RUMBLE_OPEN`: the region's name, "Rumble Turns · turn by turn, your own team", the region's
  foes and its boss, "Ten levels back to back. Lose or leave and the run starts again.", and what pays when. On
  the right: the team's size and power, the four items as toggles once items are open (two are picked), and one
  button: "Resume level N" when a run is kept for the region, "Start Region N" otherwise, "Locked" with "Clear
  Region N-1: (its name) first." when the region before is not cleared. The region view's bar reads "Level N of
  10" and names the Rumble boss. Everyone else sees the panel as it was.
- **A locked battle** (best battle under 10): the side bar has no ITEMS, the CARDS tab has no SELL A CARD, and the
  rules form no combo.
- **A won level**: the pick panel has a line under its text, "★★☆ · Banked: 16 coins · 5 XP".
- **The boss has fallen**: "REGION N CLEARED!" with the last level's banked pay, "First clear: +311 coins · 196 XP
  · 8 samples" (or the replay's line), the ten levels' stars, "The boss's chest: Defence ★, Attack ★, Defence ★",
  and one button, WAR MAP, which closes the battle and opens that region's War Map.
- **A loss**: "Lost at level N. The run starts again from level 1." and "What your won levels banked is yours to
  keep.", with AGAIN and LEAVE.
- **Leaving** a campaign battle that is neither lost nor cleared asks once: LEAVE (the corner's and the panel's)
  reads SURE? and the line "You keep what you have won. The run goes back to level 1." shows; the second press
  leaves. This is the house's second-press confirm (as releasing an animal), not a new panel.
- **A resumed run**: the line "Your run goes on at level N" as the battle opens.

### Seen in Roblox Studio

2026-12-08, the place file `stations.rbxl` (build stamp 52725c0) with every script synced from this branch and
compared equal (for item 5 the Studio copy of the server also held the test lines named there; they were taken out
after), in Play as an admin. The place was not saved or published. Buttons were pressed on the screen (Start,
Resume, a card, NEXT LEVEL, LEAVE, AGAIN, WAR MAP, the admin picker). Turns were sent through the game's own Request
remote from the client (`rumble_turn`, `rumble_dodge`, `rumble_pick`) with every press graded Perfect, or missed
for the loss. Every line of the HUD quoted below was read on a screenshot; the save's numbers were read from the
"profile" message the client gets, and a turn's events from its "rumble" message.

1. **Start, with the player's own team.** Campaign tab, Region 1, Next: the launch panel as above with "3 animals ·
   power 1,277" and "Start Region 1"; it started "Level 1/10 · Wave 1/2 · Turn 1" with the Rhino, the Tortoise and
   the Jackal. Foes by the battle's number: region 1's level 1 fielded foes of 9 and 13 health for that trio and for
   a team of four of power 3,445; level 2's had 10 and 15; region 2's level 1 had 22 to 34; the admin test sized
   them from the same trio instead (17, 17, 24). Locked: the side bar read ATTACK, GUARD, CARDS, the CARDS tab had
   no sale, `rumble_campaign(1, "pods,horn")` fielded no items, and two ★ cards fired in one turn gave no combo
   (the turn's events ended `card card`), where the same play in the admin test gave `card card combo`. With the
   boss beaten the launch
   panel showed the four items and region 2's battle had ITEMS and both items.
2. **A won level.** "LEVEL 1 WON!" with "★★☆ · Banked: 16 coins · 5 XP" and the coins went from 680 to 696. Levels 2
   to 9 banked 16, 17, 18, 19, 20, 22, 23 and 24 coins and the save rose by exactly that each time. A card and NEXT
   LEVEL began "Level 2/10", and the save's `run` then held level 2's start (the health shares, the hand's kinds,
   the stars so far, the charge).
3. **The boss.** "REGION 1 CLEARED!", "Level 10 banked: 25 coins · 20 XP · 1 samples", "First clear: +311 coins ·
   196 XP · 8 samples", ten ★★☆, "The boss's chest: Defence ★, Attack ★, Defence ★". The save: coins 871 to 1,207,
   best battle 0 to 10, stars "2222222222", Defence ★ 3 to 5 and Attack ★ 3 to 4, no run. WAR MAP opened region 1's
   map with ten cleared nodes and ★★☆ under each, "Best: wave 10". ("1 samples" was then corrected to "1 sample";
   the corrected line was not seen again.)
4. **A loss, and backing out.** Region 2's level 2, lost by guarding and missing every dodge (48 turns): "THE
   LEGION WON", "Lost at level 2. The run starts again from level 1.", the save's run gone and its coins kept (level
   1's 27 among them). AGAIN began region 2's level 1 at full health with the two items. Backing out at region 1's
   level 2: SURE? and its line on the first press, and on the second the battle closed, the 16 banked coins
   stayed, the run was gone and the launch panel read "Start Region 1".
5. **A kept run.** DataStores are not available in the place file (every session is offline and begins from a new
   save), so a real rejoin cannot be made here. What was done instead:
   - In the Studio copy only, a BindableFunction called what `PlayerRemoving` calls (`campaignKeep`, `Rumble.stop`)
     while the pick after level 1 was open. The save's run was then level 2, with the first card offered in its
     hand and level 1's stars; level 1 had been banked once. The launch panel read "Resume level 2" and "Your run
     was kept when you left the game: it goes on from this level's start."; pressing it began "Level 2/10 · Wave
     1/2 · Turn 1" with the line "Your run goes on at level 2", the hand of five and the charge carried, and the
     coins unchanged.
   - Play was stopped twice with a campaign battle live and a print added to `beforeFinish` in the Studio copy: on
     an open pick it printed "run kept: stage 2 level 2 stars 1", and in the middle of a level "run kept: stage 1
     level 2 stars 1 hand 5 coins 776".
   Not checked in Studio: the save loading back after a rejoin, the hour running out, and a team of another size
   at the resume (the specs cover the last two).
6. **Three animals and no Titan.** The trio above: three cards in YOUR TEAM, three rows in YOUR CHAIN, three animals
   on the field, and ten levels and the boss planned and played with plans of three acts. With an Elephant added:
   four cards and four rows, the Titan fourth.
7. **The admin test.** Admin, Spawn, Rumble Turns: the picker ("Nothing is saved or paid."), Start: a battle that
   is not a campaign's, with ITEMS and two items, and no run in the save. Started by its request (`rumble_start`)
   from the client as well: foes sized from the team, a won level with no banked line, the coins unchanged and no
   run kept.

Also not seen: the launch panel's "Locked" line and its empty-team line (the War Map never offers a region whose
neighbour before it is not cleared, so only the server's refusal was seen: `rumble_campaign(3)` gave `closed` at
best battle 10; pressing that Locked button sends the request so that the refusal's own line shows, a line of code
changed after the Studio check); the screen of a player who is not an admin (the Studio player is one; for them `launch` runs the
code it ran before); a phone's layout.

### Found on the way

- The battle's opening camera sat on the ground until the first action, for the admin test as for the campaign:
  the home shot is fitted to the models, and they reach a client after the battle's first message. The HUD now
  takes the home shot again once everyone standing has arrived (start, next level, next wave). Seen fixed at a
  start from the ranch (the campaign and the admin test) and at a next level.
- The War Map's bar under a region still shows a battle's first-win pay from the old campaign (battle 1: 40 coins
  and 14 XP), where Rumble banks 16 coins and 5 XP for level 1 and the rest when the boss falls. The launch panel
  says how it pays; the bar was left as it is.
- Claude's own choices, open to change: the items are picked on the launch panel and sent with `rumble_campaign`
  (section E says when items open, not where they are picked), and leaving asks with a second press.
