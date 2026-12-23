# 0199: Animal Stations: Wheel Duel v5 becomes the campaign's combat

Status: proposed (SHANNON's answers of 19 December 2026 are recorded below as decisions; the plan, the numbers and the
assumptions are Claude's draft). Date: 2026-12-19. Tasks: STATION-352 (this record), STATION-353 (the QTE Lab). More
tasks follow one PR at a time (the sequence below).

## What the owner asked

On 19 December SHANNON asked to "get wheelspin version 5 in the game, make it the new base combat system for the 100 wave
campaign, make a plan and ask me all the things you need to be clear on". "Wheel Duel v5" is the browser prototype
"Jungle Rumble - Wheel Duel v5" (a 400x720 canvas page; every number in it says it is a draft). The owner answered four
rounds of questions on 19 December; the answers are the Decisions section.

## Facts (read in the repo and in the prototype on 19 December)

- "The 100 wave campaign" is Rumble Turns (decisions 0166, 0167): ten regions of ten battles, each level two to four waves
  of three to six foes, a boss and two guards on level 10. It has been open to every player since 13 December
  (`StationConfig.RUMBLE_OPEN = true`, STATION-296). Its combat is a card deck (stamina, items, selling, combos, the
  RUMBLE! meter, a score gauge); its presses are judged by the server (the `Press` event and a server walker, decision 0168).
- The older real-time wave fights (300 waves, decisions 0043, 0107, 0108) are still reachable from the War Map as Rift
  Dive and the `wave` request. They write `best` and `stars`, which gate regions, eggs and the Titan.
- Wheel Duel in the game today is PR #183 only (admin only, client only, pays and saves nothing). It follows an older
  browser sample (one animal acts at a time, plus a timed reel stop). It is not v5.
- v5: every animal on the team stops a move reel and an effect reel (any tap stops a reel and the card aimed at lands, no
  grade), the player drags the cards to set the play order, aims, then every animal does a QTE in the style of its class
  (attack: timed hits; defence: button prompts; utility: skill checks). The effect card adds QTEs (+0 to +3). Landed QTEs
  charge a three-level power bar (100 a level) that can be spent for a guaranteed special. Then each foe spins its own
  reels and the player parries. Twelve QTEs (four a class), a fight of three foes, a run of three fights, a reel upgrade
  pick after a fight. All of it is judged and random on the client.
- v5's QTE windows at their base are 105 to 133 ms either side; the narrowest (a thin move with Steady Hand off, and a
  Perfect-only Clutch) is about 50 ms.
- The server's press judge believes a time up to 0.36 s older than its arrival (`RumbleRules.allowance`, `TIMING.lag`).
  It refuses forged latency; it does not refuse a script that presses at the right moment (decision 0168 accepted
  that). The pay is capped by the campaign's tables, not by the judge.
- Decision 0176 removed slot reels, a coin shower and "JACKPOT" from the egg hatch because they read as gambling to
  Roblox's content questions; the owner chose to re-skin them before launch.
- Every animal that has power attacks has three, a star, a two-star and a three-star one (41 animals, 123 books,
  `PowerFlipbooks`). The three-star attack runs about 6 seconds.
- `RumbleRules` (about 2,700 lines) holds the combat and also data that about twelve other modules import (`unit`,
  `STAGES`, `NEEDS`, `SIZE`, the traits, the card kinds, `LEVELS`).

## Decisions (SHANNON, 19 December 2026)

1. The card combat is replaced in place (the end state). It is built next to the card combat on main behind a pinned
   switch and flipped in its own PR (below); the card code is deleted after a stable publish.
2. One level is one fight of up to three foes. Early levels are short (one or two foes, one or two rounds); later levels
   and every tenth are full fights, with the boss and two guards on level 10.
3. The player's own team fights: up to three animals plus the Titan. An animal's class decides its reels.
4. PR #183 is closed and Wheel Duel is rebuilt from main with new ids (349 and 0198 are taken by the Ocean Egg branch).
5. A reel stops as in v5: a plain aimed tap, no timing grade and no Focus stars.
6. Power-bar level 1, 2 and 3 plays that animal's own one-, two- and three-star attack. The effect (burn, mark, heal,
   stun, shield) comes from the animal's class and the level.
7. The fight is shown over the existing 3D stage from the start (models, camera, lunge and hit, the power films).
8. The reels are re-skinned as horizontal card strips under a gold frame: no slot frame, coins or JACKPOT words, and
   spins and redraws are never sold for Robux.
9. Boss chests give permanent reel cards. The picks between levels tune the current stage only. Selling and combos
   retire; items shrink to the healing items.
10. Cards players own are converted to reel cards (this needs SHANNON's approval of the mapping and the save change).
11. The first release has nine QTEs: strike, charge, flurry, block, chain and the dial family (skill, triple, reverse,
    echo). The bouncing-orb combo, break free and the pattern-memory QTE follow.
12. Desktop first. A real-phone test is required before anything is published.
13. The first build is client judged, admin only and pays nothing. The server judges every QTE before the switch opens.
14. The daily bounty and the weekly tower are rebuilt on v5 (the tower capped at ten floors). Rift Dive stays but no
    longer raises `best` or `stars`. Breach is left as it is.
15. The power bar resets every battle.
16. Players already in the campaign get a one-time scripted lesson battle, flagged in the save.
17. Every stat does one visible thing: health is hit points, strength damage, defence less damage taken and a stronger
    parry, speed wider QTE windows, mana faster power charge, stamina a second team redraw at high levels. The War
    Camp's War Drums becomes "the power bar starts partly charged".
18. Before the switch is flipped: gamepad play, a QTE assist setting (wider windows) and a reduce-flashing-and-shake
    setting. Fast mode follows the flip.
19. Main is published first with the switch off; Wheel is switched on in a later publish of its own.
20. v5 is built as the prototype plays; its numbers go into one tuning table and are retuned with bots and with the
    owner's notes after he plays it in the game.
21. The work is delivered as independent small PRs, each with Studio screenshots that record the build stamp. Nothing is
    published without the owner's go.
22. The first thing to play is an admin QTE Lab.
23. (SHANNON, 21 December, after P9) The power is picked with one SPECIAL button that, when pressed, uses the entire bar and
    replaces the spin that round, not with three level cards. It is a later HUD slice (the rules take it as they are:
    `{ t = "special", level = powerLevel }`; built in STATION-371, where the rules spend the whole bar, see "HUD slice 2").

## Assumptions (Claude's; each is open to the owner)

- Wheel Duel is solo, as Rumble Turns is.
- Foes are sized by battle number (decision 0188: training and levels matter), not from the team's own stats. The
  campaign multipliers fitted for the card combat are not inherited; they are fitted again with bots.
- A reel's result comes from a server-owned seed (start position and speed) and the stop time the server believes, the
  trust level the presses have today. A cheating client can choose among about two or three cards, and a script can always
  choose the best card. It is not anti-bot.
- The losing, leaving and kept-run rules of decisions 0166 and 0167 stay: a 25% health floor each level, a loss goes back to
  level 1 with one retry of a boss level, backing out keeps the banked pay, a run is kept for an hour. The turn clock of
  decision 0186 and the idle sweep of decision 0168 apply to every phase.
- The third star is earned by the share of QTEs landed (a target such as 85%), in place of the score gauge.
- Cards that need an ally or a utility animal (Cheer, Steady Pass, Mark, Revive, Opener) turn into plain bonuses when
  nobody on the team can use them.
- The Titan has its own reel (its shipped kit) and three class specials.
- Art is placeholder (shapes, text, emoji, existing icons). Paid image generation is not used.
- The new intro for new players is a scripted fight that cannot be lost; it is completed on the server.
- The save version is bumped last, in the PR that needs it, and `SAVE_SET` is never changed (it wipes every player).

## Hypotheses (to test)

- A round of v5 takes 60 to 100 seconds and a full fight three to five rounds, so a hundred full fights would be ten
  hours or more. Mixed-length levels (decision 2) and the QTE cap are the answer; to be measured in the Lab and in play.
- QTE windows below about 90 ms are not fair at normal Roblox latency; the server judge will use windows of at least
  about 90 ms.
- v5's numbers are too soft for the game's animals (the earlier Wheel Duel sample needed twice the enemy damage and 2.4
  times the foe health). v5's numbers will be re-fitted with bots.

## The plan (every PR is based on main; the switch is off until the flip)

| PR | What | Shows the owner |
|---|---|---|
| P0 (STATION-352) | this record, the stale "admin only" text, the ids | the doc |
| P1 (STATION-353) | `WheelQte`: nine QTE patterns, their judge and tests; the widgets; the admin QTE Lab | play the nine QTEs |
| P2 | `WheelDuelRules` v5 core: the round, the power bar, the tuning table, the bot spec (copied from #183, which then closes) | bot numbers |
| P3 | `RumbleRules` split: the data that other modules import moves to its own module, no behaviour change | nothing |
| P4 | a Wheel engine inside the `Rumble.luau` host, a stage module copied and trimmed from `HudRumble`, an admin stage preview | the arena with a team and three foes |
| P5 | a whole round on the stage (reels, order drag, aim, power bar, the Legion's turn and parry), unjudged, unable to reach the campaign | a round |
| P6 | the server judge (reel stops and the nine QTEs), a decision for the remote contract; two PRs: P6a the pure judge and its wire, P6b the stage, the request and the client's judged path (the P6 note says why it is a request and not the `Press` event) | nothing new |
| P7 | the specials: the power bar plays the star films; class effects; a fallback for animals without films | specials |
| P8 | the stat hooks (speed, mana, stamina, War Drums) | nothing |
| P9 | the hundred fights, foes' reels, sizing, pay, stars and the third star, in tables beside the live ones | bot table |
| P10a (STATION-367) | the campaign's pure half: the rules carry health into a fight (`Fighter.have`), the judge takes the campaign's sizing, `WheelRun` (the run's levels, health carried, healed and floored, stars, the boss's retry, clocks), the hit table refitted for carried health | bot table |
| P10b | the campaign's host and screens: `WHEEL_OPEN`, one admin request, `Rumble`'s campaign stage, keep, drop and sweep sites, the turn clock and round cap enforced, the mirror taking the sizing, a result panel; admin plays the real campaign | the campaign |
| P11 | reel cards in the save, chests, picks, conversion of old cards, the version bump (owner's approval); split: P11a the pure model (STATION-372), P11b the save and the bump (approval given, STATION-376), P11c the chest paying them (STATION-378), P11d the fit onto the team's fighters (STATION-379) | chests |
| P12 | bounty, tower (ten floors), Rift Dive made read-only for `best` and `stars`; split: P12a the pure modes (STATION-373), P12b Rift Dive read-only behind the flag (374), P12c the host and its two requests (375), P12d the client (377) | modes |
| P13 | the new intro, the one-time lesson, the register rows for sounds and art; split: P13a the lesson fight, pure (STATION-380), P13b the save's lesson flag (STATION-381, approved), P13c the host and the request (STATION-382), P13d the screens (STATION-383; no register row was needed) | the intro |
| P14 | gamepad play, QTE assist, reduce flashing; split: P14a gamepad (STATION-384), P14b the assist (P14b-1 the rules option, STATION-385; P14b-2 the save and the switches, STATION-386; P14b-3 the host, STATION-387) and P14c reduce flashing (what `calm` does on the stage), P14d the phone's swipe zone | settings |
| gate | the owner's phone test, his approval of the save change, the content-questionnaire check, a publish of main | |
| P15 | the flip: `WHEEL_OPEN = true`, pinned in `StationRelease.spec` | |
| P16 | deletions after a stable publish: the card combat on the server and the client, the combat half of `RumbleRules`, its tests, its docs | |
| P17 | the three later QTEs, Fast mode, phone polish | |

Independent PRs (P1, P2, P3) can be open together; the others follow what they need.

## Server judging, said plainly

A QTE is judged from the press times the client reports, against a pattern the server's seed fixed. The server's walker
checks that a time is plausible and that the whole turn took at least its minimum; it does not check that a human pressed.
Pay is capped by the campaign's tables. Nothing pays or saves from Wheel Duel until P6 and P10 are in, and the QTE Lab,
the stage preview and the round of P5 can never reach `RumbleCampaign`.

## P4: the stage preview and its one request (STATION-357)

P4 adds one admin request, `wheel_stage` (region, foes, boss or not), on the existing `Request` remote: no new remote and no new listener, so the `Press` event stays the one `OnServerEvent`. The server stands the player's own team (else the strongest test team) and a region's foes in a free arena through `Rumble.wheel`, from a sheet and no battle, and tells the client on the existing `Fx` event as kind "wheel" (`HudRumble` ignores kinds that are not "rumble"). It is admin-only, pays and saves nothing, holds an arena like a battle, ends with `rumble_leave` or the idle sweep, and cannot reach `RumbleCampaign`. `WheelDuelRules` is not required yet, so it is still not in `stations.project.json`; P5 puts a run in the same `Stage` and lists it.

## P5a: a round on the stage, played by a bot (STATION-360)

P5 is two pull requests, both on main. **P5a** (this one) puts a whole round of `WheelDuelRules` on the stage preview, played by a bot and watched: the reels are said in a caption, not drawn; the plays lunge and strike, the Legion's turn and the parry come, the power bars fill, the fight ends. **P5b** puts the player's own screens in the bot's place (the reels, the order drag, the aim and the QTEs over `WheelQteView`, the parry). Splitting it keeps each at about ten files and lets the owner judge the look of the round before any input is built.

What changes for the contract (rule 8):

- One new admin request, `wheel_beat` (no arguments), on the existing `Request` remote: it only refreshes the preview's idle clock, so the idle sweep spares a round that lasts longer than five minutes of server silence. The client sends it every 40 s while a round runs. No new remote and no new listener.
- The "wheel" message on the `Fx` event now also carries `show` (the fighters and the fight, `WheelShow.setup`) and `seed`. The round is the client's to judge for now, as decided (client-judged and admin-only first); P6 puts a judge over the same sheet and seed. It pays and saves nothing and cannot reach `RumbleCampaign`.
- (P5; P8 stands the animals at their real stats' health, not v5's flat numbers.) The stage is now stood at v5's own health (animals 100, 140 and 90 by class, foes 60, 90 and 260), not at the animals' real health as P4 said: a round at real health would need a normaliser, and the real numbers are P8's and P9's. The Titan counts as a fourth attacker, and two attackers take v5's tiger and wolf reels in turn.
- `WheelDuelRules` gains one event, `act` (the unit that plays, what it plays, and its first target), so a screen can lunge the right animal: the play-out had no such marker. Events are not in the replay log, so no replay changes.
- `WheelDuelRules` and `WheelShow` are now in `stations.project.json` (`WheelShow` requires the rules).

Not in P5a: a drawn reel, the order drag, aiming, the QTEs and the parry as the player's inputs (P5b), the power-bar level playing the animal's own N-star attack (P7), stat hooks (P8), the campaign's data (P9).

## P5b: the player's own screens (STATION-361)

**P5b** puts the player's own screens in the bot's place on the stage preview. PLAY ROUND now plays a round by hand and WATCH BOT keeps P5a's bot. Nothing in the contract changes (rule 8): no request, no remote, no rules event, no listener; the rules still judge every input on the client, as P5a decided, and P6 puts a judge over them.

What the player sees, along the bottom of the screen on a deck that scales like the QTE Lab's board (the stage keeps clear of it by the camera's rect):

- **Choose** (an animal with 100 power or more): the one SPECIAL button and SPIN INSTEAD (STATION-371: P5b had three special cards and UNLEASH LEVEL n).
- **Spin**: the move reel and the effect reel as two strips of cards (drawn as the HUD boards' cards, see the first slice of the boards below). A tap anywhere on the strips stops the move reel, a second tap the effect reel; a tap is `at` seconds on the reels' clock from when they were released, so the card it lands on is the rules' (`WheelShow.slide` settles it on the slot `landAt` names). A tap in the first 0.15 s does nothing.
- **Landed** (a redraw is left): REDRAW MOVE, REDRAW CARD, LOCK IN. A redraw restarts only the reel redrawn, on a fresh clock.
- **Order**: the rolled moves as columns, in v5's own start order (Utility, Defence, Attack); tap two to swap or drag one along, RESET, CONFIRM ORDER.
- **Aim**: a ring over each foe or ally the move may hit; the ring is as wide as the room between the foes allows, at least 44 pixels across.
- **QTE and parry**: `WheelQteView` over the stage, scaled to the screen, stepped here with `WheelQte`; only `hits` and `n` are sent.

**The v5 HUD boards, first slice (STATION-363).** The owner's HUD boards (the PC and phone boards of each state, the card kit and the UI kit) are drawn from their own numbers: the kit's pixels at the 1280 x 720 board, times 0.78125 at the deck's 1000-wide design, so the pieces look as the boards do when the screen is 1280 wide. In this slice:
- A card face (`WheelHudKit.card`): a plum body with an edge in the card's class colour, a picture window (a field shaded from the class colour's light to its dark, with a glyph; the boards' is radial), a name bar, a class pill, the middle card's one-line rule, and a badge top left (purple with a move's number of inputs, gold with an effect's +N QTEs). What each class and card looks like is `WheelCardLook` (pure and specced, colours as plain numbers so the spec runs under lune): attack red, defence blue, utility green, skull grey, the legion's rose, and the effect categories amplify gold, QTE blue, bonus green, team violet, dud grey, special purple.
- A reel's panel: nine cards a strip on the boards' curve (the middle card full size, the next ones at 75%, 58% and 46%, fading, and the rest folded away behind them), the panel's word (MOVE, EFFECT) on the left and the middle card's one-line head on the right ("Opening Slash: +50% vs a full-health foe", "3x: +3 QTEs, Move becomes its amplified form"), a gold frame with a pointer over and under it. The head and the rule lines are `WheelCardLook.RULES`, one line for each of the 19 moves and 19 cards (the first nine are the boards' own words; the rest are written to the rules' own tables).
- The round line along the top (FIGHT, ROUND, whose roll or the order, the aim, the QTE, the parry, the legion's turn, and the chain's bonus) and a chip for each animal along the foot of the deck (a portrait ring in its role colour, the name, health, three power pips, a gold edge on its turn, a flame while its power can be spent, DOWN). Both are fed by the round's own events as they play (`WheelRound`'s `status` hook), never by the run, which is already at the end of the batch.
- The deck is 1000 x 276 now (the 220 of the screens, then the chips), and the stage's rect, the QTE and the buttons keep clear of it; the deck's scale leaves 340 design units of the screen's height for the stage, as it did.
Placeholders: the card glyphs are emoji (a glyph for each move and card in `WheelCardLook.GLYPHS`; their look in Roblox is the system's emoji, and a card with no glyph falls back to one for its class), the portraits are the animals' own, and every number above is the boards'. The stage preview's title (`STAGE PREVIEW · n animals`) and its list of power rows are gone, the pill and the chips say it better.
Not in this slice: the SPECIAL and SPIN INSTEAD single-button power pick on the boards (the three level cards stay here, so a level can be picked as in P5b; STATION-371 replaced them with the one button), the foe name plates and status badges (burn, mark, bleed, sap, stun, shield, heal), the order board's and aim's looks, the banners, any card art (P7), and a phone's layout (P14). The deck's buttons were not moved to the boards' positions.

Keys, in one place (`WheelPlay`'s `onKey`, so the gamepad pass has one binder to move): Space, Enter or A is the main action of each screen (stop a reel, lock in, special or spin by default, confirm the order, take the first target, or a QTE tap), 1 to 4 pick a column or a target, R and C redraw, S spins instead, and the arrows and WASD are the QTE's block and chain.

Decisions: a screen reads the run only when it is asked for an input, never between (the run is already at the end of the batch the stage is still playing), so each keeps its own copy of what its reels or columns show; the QTE's seed is made in one place (`WheelShow.qteSeed`, different for every input of a run) and is the one the judge uses too, from the run, so the client and the server make the same one; the camera's rect leaves the HUD's level and coins alone (the title and power rows of P5b are gone with STATION-363: the round line and chips replace them).

Not in P5b: a gamepad's focus and a full-screen swipe zone for block and chain on a phone (P14); card art, the long card texts, the banners and the burn and fire effects (P7); the parry's red frame; the pick screen between fights (P9 to P11).

## P6: the server judge (STATION-362, P6a)

P6 is two pull requests, both on main. **P6a** (this one) is `WheelJudge`, a pure shared module with its spec: the judge and the wire. Nothing in the game calls it yet, so no remote, listener or request changes here; the contract it makes is decided below and changes in **P6b**, which puts a judge in the stage preview, adds the request, and makes the client's person path send each input and apply the judge's answer in place of its own. A round is still admin-only and pays and saves nothing.

**What the judge is.** It owns the authoritative `WheelDuelRules` run, made from the sheet and the seed the server already sends. The client keeps a mirror run from the same seed and applies what the judge returns, so the two stay equal (the spec plays whole runs with a mirror and compares them after every input). The client's opinion of a QTE is never taken.

**The channel (a change from the plan row, which said the `Press` event).** One new request, `wheel_input(seq, kind, number, text)`, on the existing `Request` remote, admin-only until P10, is how an input is sent. Not the `Press` event, for these reasons: the press channel is per key because the card combat's server opens each ring itself and walks it live, and a mash is faster than the router's four a second; a Wheel QTE is timed by the client's own show and can be replayed from one report, so its whole log is one request (a mash of forty taps is one message), and every other input is one request a phase. The client waits for each answer, so order needs no event and no second listener (the `Press` event stays the one `OnServerEvent`, no new remote). The router's burst of six and four a second fit the round's pace; no new `Payload` validator is needed, as `WheelJudge.encode` and `decode` turn every input into an enum, a number and a text (a QTE's presses and an order's list are the text).

**What it judges.**
- Order and count: each input carries `seq`; a skipped, repeated or old one is refused, and nothing is taken once the run is over.
- Meaning: every input goes through `WheelDuelRules.apply`, so a forged phase, order, aim, level or pick is refused as it is on the client, with the run untouched.
- Reel stops: `at` is seconds on the reel's own clock, so it cannot exceed the seconds the server has seen since it last asked the person for something new (the answer to the last input; a first stop leaves the other reel running on the same clock, so it does not restart it, and a redraw does). A stop is refused `early` past that, with 0.05 s for a clock's rounding. The client's clock only starts after it has heard the last answer, so latency never makes an honest stop late.
- QTEs: a QTE is reported as its presses, each on the QTE's own fixed clock, a whole tick of 1/120 s (`WheelQte.STEP`) and a press code (tap, release or an arrow), at most 160 of them and at most three on one tick, in order. The server replays them over the pattern the run's own QTE seed and spec fixed, and takes the hits that gives. The replay is the client host's loop, not `WheelQte.replay`: for each tick, the presses of that tick, then one `WheelQte.step` of a tick, so the two do the same float sums (a replay that sliced seconds disagreed with a live run on rare ties in the echo QTE). A press later than the seconds that have gone by is refused `early`: a QTE cannot be answered sooner than it takes to play. A report with no presses is a legal answer and scores no hits.
- The mirror and the judge agree on a QTE when the client plays on the same tick clock: the spec drives live QTEs a tick at a time, with a bot and with random presses (300 echo runs with mashing among them), and the judge's score of the log is the live run's every time. P6b moves the QTE host from `WheelQte.step` per frame to whole ticks for that reason: a frame step of another size differs in most kinds (worst in charge, triple and echo).
- The reels' clock restarts for whatever is asked next: a first stop (the other reel still running, the same roller) keeps it; a redraw, a lock, and a stop that completes a roll and hands the reels to the next roller restart it. The judge's `now` must be a number, or the input is refused `bad`.

**What it does not judge.** That a human pressed. A script that presses at the right moment gets the right result, as it does on the card combat's press channel (decision 0168); the pay is capped by the campaign's tables, not by the judge. Nothing is judged for the bot (WATCH BOT stays on the client), and the turn clock and idle sweep of decisions 0168 and 0186 are unchanged.

**How the answer gets back (for P6b).** The router's handler can say only accepted or refused (`Router.handle` returns `true, nil` and drops anything else), so the judge's answer, `{ seq, applied }` (a QTE's applied input holds the server's hits), travels on the existing "wheel" message on the `Fx` event, and the client waits for the message carrying its `seq` before it applies the input to its mirror. The request's own return says only that the input was taken or why not. A refusal by the router (its rate limit) consumes no `seq` and the same input may be sent again; a refusal by the judge ends the round.

**Open for P6b.** The cost of waiting for each answer is one round trip a phase (the client queues one tap pressed while an answer is in flight, so a quick second reel stop is not lost); a refusal ends the round with the reason on screen, as the client's own refusal does now. The author's mutation checks (the time bounds, `seq`, the tick scale, hits taken from the client, the reels' clock, the per-tick and length limits, the replay itself) each make the spec fail, and are recorded in the task's evidence.

## P6b: the judge in the stage (STATION-364)

P6b wires P6a's judge in, on the stage preview and for a person's round only (admin only, as the preview is). Nothing is paid or saved, and nothing changes for the card combat or the campaign.

- **Server.** `Rumble.wheel` makes the stage's `WheelJudge` from the same sheet and seed it sends (the seed is now `Rumble`'s own unguessable one, not `math.random`), and a stage is a `Preview` (a `Stage` with its judge). `Rumble.wheelInput(player, seq, kind, number, text)` decodes the wire, gives the judge the input at the server's clock (`Workspace:GetServerTimeNow()`), and on success sends `{ answer = { seq, applied } }` on the "wheel" message; on a refusal it returns the reason and the run is as it was. The router entry is `wheel_input(seq, kind, number, text)`: `Payload.int` seq, `Payload.enum(WheelJudge.KINDS)`, `Payload.number`, `Payload.string` of at most `TEXT_MAX`; admin only until P10, and no new remote or listener. `wheel_beat` takes an optional `begun`: a person's round makes that report first and waits for its answer before anything of the round plays, and it starts the reels' clock if no input has been taken (a stage can stand minutes before PLAY, so the first stop's time bound counts from the report, not from the stand; waiting for the answer keeps it causal, as every later bound is: the client's own clock starts after the server's).
- **Client.** `WheelRound` sends each input of a person's round (`WheelJudge.encode`), waits for the answer with its `seq` (the "wheel" message is routed by `HudWheelStage`; ten seconds, then the round ends "no answer"), and applies `applied` to its mirror run: a QTE counts the server's hits, and a refusal ends the round with the reason on the caption. WATCH BOT is the client's own run and never touches the judge.
- **The QTE host.** `WheelPlay` runs a QTE with `WheelJudge.host`: it steps `WheelQte` in whole ticks of 1/120 s whatever the frame's length, applies each press at once and stamps it with the tick it came in on, and sends the log (`press`, `advance`). A press the judge would refuse is dropped and not applied (a fourth on one tick, a 161st, one past a minute, a non-press), and so is one after the QTE is done (the judge ignores it, but it would use up the log): an honest hand on a slow frame loses the extra mash, not the round. The spec plays the QTEs of whole runs with this code at several frame lengths (30, 60, 144 and 240 Hz and an odd one) and checks the judge's score of the log is the host's own hits every time.
- **The tap in flight.** The second reel's stop can be pressed while the first stop's answer is on its way. `WheelPlay` keeps one such stop (its time clamped again to what the rules now take) and gives it to the next ask of the reels, so a quick second tap is not lost and the reel does not respin under the person's finger. Any other press made while an answer is in flight (a second LOCK IN, a redraw) changes nothing and is dropped, as one pressed during a batch's play-out already was.
- **Not done in P6b.** The judge for the bot (WATCH BOT is the client's own run), and the boards' SPECIAL and SPIN INSTEAD pair (a HUD piece; STATION-371).

## P8: the stat hooks (STATION-365)

Decision 17 says every stat does one visible thing. P8 makes that so in the rules and in `WheelShow.setup`, which now builds an animal's fighter from its real stats (`WheelStats.of`) in place of v5's fixed health. The foes stay at v5's own numbers (60, 90 and 260) until P9 sizes them by battle number, so the stage preview of a trained team is easy: that is P9's to fit, not a defect of this.

| Stat | One thing | How |
|---|---|---|
| health | hit points | the wave fights' own formula (`BattleRules.HP_BASE + HP_PER_HEALTH x health`) over that of a reference health (45; an uncommon's, near enough), times the class's v5 health (100, 140, 90) |
| strength | damage | the wave fights' formula (`DMG_BASE + DMG_PER_STRENGTH x strength`) over a reference strength's (25): a `Fighter.power` multiplier on every hit, move and special |
| defence | less damage taken, and a stronger parry | `guard = defence / (defence + 100)` (100 defence halves a hit, as in a wave fight), at most 0.8: a foe's hit is cut by it after the parry and the brace (Gore's bleed, a v5 quirk that ignores all of those, ignores it too), and a parry's cut is `min(0.95, cut x (1 + guard))`, so a Miss still cuts nothing |
| speed | wider QTE windows | `wide = 1 + 0.5 x speed / (speed + 100)` (the card combat's), at most 1.5 in practice and 3 in the rules: its own QTE windows and its parry's are that many times as wide (its own QTE's before that window's floor; the parry's has none) |
| mana | faster power charge | `gain = 1 + mana / (mana + 100)` (the card combat's), up to x2: every power it gains (a hit, a bonus, a parry) is that many times, rounded |
| stamina | a second team redraw | from stamina level 70 (`WheelStats.SPARE_LEVEL`, the end of the plain levels; the stars run on to 140): while the animal stands, the team has two redraws a round, not one, however many have it; one downed by the round's bleed does not count |
| War Camp | attack, health, War Drums | its attack and health percents multiply power and hp as in a wave fight; its charge percent over 100 starts the power bar partly charged (the card combat's `headStart`, times the bar's three levels) |

An animal with no stats (as a test sheet has) gets exactly v5's numbers, and so does a fighter that leaves the new fields out; a real animal never does (its defence, speed and mana are never 0, so it always has a little guard, width and charge, and its health and strength are measured from 45 and 25): every new `Fighter` field is optional and defaults to them, a spec plays the default team with the fields explicit and absent and compares the events, and `WheelDuelRules` refuses a field out of its limits (`K.stat`) as it does the others. The formulas are first numbers, chosen to match the wave fights and the card combat so a stat means the same thing in all three, and are to be refitted with the bots (decision 20). Nothing is saved or paid.

Not done in P8: showing a stat's effect on a screen (a chip's second-redraw mark, the widened ring), which belongs to the HUD pieces.

## P9: the hundred fights (STATION-366)

`WheelCampaign` (pure, in `src/shared`) holds the campaign's data beside the live one and does not touch it: nothing requires it from the game yet (P10 will), so it is not in `stations.project.json`. It reads `RumbleData` (ten regions, their pools, elites and bosses, `NEEDS`, the reference animals) and builds, for battle (`stage`, `level`), the fight `WheelDuelRules.new` takes. Everything below is Claude's draft for the owner to retune after playing; none of it is yet agreed.

| Part | The draft |
|---|---|
| One level | one fight (the card combat's several rounds of a level become one wheel fight) |
| Foes | battles 1 and 2 have one foe, 3 to 6 two, from battle 7 on three; level 10 is two guards and the region's boss (the second, `boss = true`); from level 4 the last foe is one of the region's elites (regions 1 to 5 have no elite list, as the card campaign's data says, so it is a pool foe, at the elite's health). Foes are drawn from the region's pools for levels 1 to 3, 4 to 6 and 7 to 10 by a fixed golden-ratio step on the battle number: the same battle is always the same, no fight repeats a foe, and neighbouring battles start the pool at a different place (a region whose pool is three foes has the same three in each of its first three levels, in a rotated order). Region 1 introduces `cavalry` at level 3, `heavy_knight` at 5 and `battle_priest` at 7 as the first foe |
| Foe health | v5's tiers times the kind's share (`KIND_HP`, copied from `RumbleRules` so the doomed card combat is not depended on): a grunt 60, a brute 110, a guard 90, a captain 260; then the battle's `foeHp` multiplier |
| Foe reels | five sets: ranks 1 to 3 are v5's three fights, 4 and 5 are harder; `rank = 1 + (region - 1) // 2 + (level >= 7)`, at least 3 for a boss, at most 5; the boss's fight is `index = 2` (v5's captain) |
| Pay | unchanged: by battle number, through the live `StationProgress.payout`. P9 changes no payout, so no economy change |
| Stars | one for the win, one more if no animal was knocked out, one more if the share of QTE beats landed (the player's own QTEs and its parries; a Safety Net's save is not counted) reaches `THIRD[region]` = 0.60, 0.65, 0.70, 0.75, 0.80, then 0.85 for the last five. A loss has none. The rules count `qtes`, `landed` and `fell` in the run's stats for this |
| Size | `HP[region][level]` and `DMG[region][level]` are the `foeHp` and `foeDmg` of each of the hundred, fitted by `tests/WheelFit.luau` against the reference team at the region's `NEEDS` level, from full health (the hp carry-over and its 25% floor are P10's). A foe's hit is `14 x` its power cap-limited `x` its multiplier, so a multiplier of 10 to 170 looks large: a Perfect parry cuts 85%, a Great 55%, and a short fight ends before the foes act at all |

How the sizes were fitted (all bots play the real rules through `WheelShow.bot`, with their own dice): a *good* bot presses 70% of its beats. Per battle, health is solved so that a won fight takes the target rounds (`WheelCampaign.TARGET`: 2, 2, 2.5, 3, 3, 3.5, 3.5, 4, 4 and 5 rounds over a region's levels; region 1's first six are shorter, 1.4 to 3); the hit is the share of the team's average health one unparried hit takes (0.30 at level 1 to 0.62 at level 9, 0.75 at the boss) times a per-region ease, bisected so the good bot wins 88% of the nine regular levels, and a boss ease so it wins the tenth 60% of the time.

The bots' table (reference team at the region's own level; made by `lune run tests/WheelFit table`, whose seeds lie among the fit's, so it shows what the fit reached and not how it holds up on other dice (the spec does that); win % over the nine regular levels / the boss, then the good bot's rounds and stars over all ten levels, the boss's included):

| Region | perfect | good | middling (40%) | poor (25%) | good: rounds, stars |
|---|---|---|---|---|---|
| 1 | 100 / 100 | 88 / 57 | 46 / 2 | 22 / 0 | 3.3, 2.22 |
| 2 | 100 / 100 | 90 / 57 | 34 / 2 | 13 / 0 | 3.7, 2.13 |
| 3 | 100 / 100 | 87 / 65 | 28 / 0 | 8 / 0 | 3.8, 1.67 |
| 4 | 100 / 100 | 88 / 60 | 30 / 0 | 11 / 0 | 3.8, 1.43 |
| 5 | 100 / 100 | 91 / 52 | 24 / 0 | 7 / 0 | 3.8, 1.24 |
| 6 | 100 / 100 | 87 / 52 | 23 / 0 | 7 / 0 | 3.7, 1.16 |
| 7 | 100 / 100 | 88 / 65 | 21 / 0 | 4 / 0 | 3.7, 1.15 |
| 8 | 100 / 100 | 89 / 52 | 21 / 0 | 4 / 0 | 3.7, 1.19 |
| 9 | 100 / 100 | 89 / 55 | 15 / 0 | 3 / 0 | 3.8, 1.10 |
| 10 | 100 / 100 | 87 / 57 | 14 / 0 | 3 / 0 | 3.8, 1.10 |

And the good bot with teams of other animal levels (win %, regular levels / boss; the region asks for the level in brackets):

| Region (asks) | level 0 | 4 | 8 | 16 | 24 | 36 | 42 | 70 |
|---|---|---|---|---|---|---|---|---|
| 1 (0) | 88 / 63 | 94 / 83 | 97 / 93 | 100 / 100 | 100 / 100 | 100 / 100 | 100 / 100 | 100 / 100 |
| 3 (8) | 65 / 17 | 80 / 53 | 88 / 70 | 98 / 90 | 100 / 97 | 100 / 100 | 100 / 100 | 100 / 100 |
| 5 (16) | 40 / 0 | 56 / 7 | 71 / 13 | 91 / 50 | 98 / 93 | 100 / 100 | 100 / 100 | 100 / 97 |
| 7 (25) | 24 / 0 | 34 / 0 | 48 / 3 | 70 / 17 | 87 / 63 | 97 / 93 | 97 / 93 | 99 / 100 |
| 10 (42) | 15 / 0 | 19 / 0 | 28 / 0 | 46 / 3 | 66 / 13 | 81 / 47 | 87 / 63 | 95 / 80 |

What this shows and does not: a perfect player never loses, a good one wins nearly nine in ten of the regular fights and half to two thirds of the bosses, a middling one cannot get far in the later regions, and a team under what the region asks fails it while one far over it walks it. The first three levels of a region are won nearly always, levels 4 to 6 mostly (the good bot's 65% to 100%, lowest at level 6 of the last regions) and levels 7 to 9 are the real fights (40% to 90%); the third star is rare for the good bot in the later regions (about one star in every fight but the early ones), which is the point of it. The fights run 10 to 25% longer than the target rounds at the later levels, because the win-rate ease slows them after health was solved. The spec holds these as bands (`tests/WheelCampaign.spec.luau`, wide ones, with seeds the fit did not use); the stored `HP` is the output of `lune run tests/WheelFit fit 1 10 150` (fewer seeds give slightly different tables) and the stored `DMG` is that table refitted by P10a (see the P10 section), to be made again the same way when a band is broken on purpose or a foe changes. The rates in this P9 section are P9's first fit; the P10 section's numbers replace them.

P10a refits the `DMG` table (below), because the P9 fit was made from full health at every level and a walk of a region does not have it. Not done in P9, and why it is not a defect: no hp carry-over, no 25% floor and no kept run between the ten fights (P10a and P10b); the real player's team is not the reference one (its stats come from `WheelStats` and its training, so a real region is easier or harder than the table by how it differs); the Titan of regions 3 to 10 inflates the team's average health, so those fits lean on it; no engine pass (no Studio of its own was free); and every target (88%, 60%, the rounds, the hit shares, the third-star shares) is a draft.

## P10: the campaign's pure half (STATION-367, P10a) and its host (P10b)

P10 was one plan row ("the campaign glue ... in a new module") and is two pull requests, both on main: a read of the code found that the glue cannot be only a new module. The rules cannot start an animal below its full health, the judge and the client's mirror cannot size the foes, and nothing in the host (`Rumble`, `StationsServer`) sees a Wheel run when it keeps, drops or sweeps a card run. **P10a** (this) is every pure part and changes no request, remote, message or save, so no contract changes (rule 8): nothing in the game requires `WheelRun` or `WheelCampaign` yet, so neither is in `stations.project.json`. **P10b** is the host and the screens, with its own record of the contract.

**What P10a adds.**
- `WheelDuelRules`: an optional `Fighter.have`, the health a fighter starts the fight with (more than 0, at most `hp`; `hp` stays its most, so a heal stops there). Absent or equal to `hp` the run is event for event what it was, it draws nothing from the dice, and a replay from the log rebuilds it. A bad `have` is refused `fighter`.
- `WheelJudge.new` takes an optional fifth argument `{ foeHp, foeDmg }`, the campaign's sizing, so the judge's run is the one `WheelCampaign.options` describes. The client's mirror (P10b) must be made with the same.
- `WheelRun` (pure, with a spec; `RumbleCampaign` is not required, so it outlives the card combat): a `Run` is `{ stage, level, hp, stars, retry?, at }`, the card campaign's snapshot without the seed, hand, points, sets and charge, so a later save bump (a `wrun` field, not part of P11b: the owner has not approved it) can put it in the save by adding the seed. `new`, `kept`, `start`, `keep` (a kept run is good for an hour from its last keep, for its region and a team of the same size, as the card campaign's), `level` (the fight of the run's level for a team: the fighters at their real stats, each starting on the health the run carries but at least a quarter of its most, and the campaign's fight and sizing), `shares` and `verdict` (read off the rules' run when a fight is over, or capped), `finish` (how a fight's end moves the run on) and `late`.
- `WheelFit` gains `campaign` (bots walk whole regions) and `refit`, and `WheelCampaign.TARGET.clear`.

**The rules of a walk (drafts, each for the owner to change).**
- A won level goes on to the next with the team healed as v5's own pick screen heals it (40% of its health, a fallen animal back at 30%), then the card campaign's 25% floor. The heal is new: the card combat's own healing (items, a pick's boon) does not exist here before P11, and without it a walk is not clearable (below).
- A lost level goes back to level 1, except the first loss on level 10, which is kept as that level with the team rested (health whole) and the stars of the nine levels, once (the card campaign's rule, decision 0167). The power bar starts every fight at the animal's own start (decision 15).
- A fight that passes 12 rounds is lost (the rules have no limit; the client already stops at 12). A person who has not answered for `TURN` = 180 s (the card turn's 120 s and 60 s for the client to play out the last answer) is late: P10b will close the stage and keep the run at the level's start, as the idle sweep does, in place of the card combat's "the team loses the turn", for which a wheel phase has no analogue.
- A level restarts from its beginning with a fresh seed whenever it is resumed or retried (the card campaign's rule): the seed is sent to the client, so the same one twice would be a fight played with full knowledge.
- Pay is not here. P10b calls `RumbleCampaign.bank` after each win and `settle` (with `finish`'s ten stars) after the boss, so a win of battle n pays exactly what a card win pays, the replay share is banked once a day per battle, and `settle` moves `best` and the saved stars and rolls the boss chest's cards; an admin who plays the Wheel campaign changes their real save. No payout changes.
- Where the kept run lives until a later save bump (P11b did not take it): server memory, per player, for an hour (so it survives leaving and rejoining the same server and not a restart), because the save's one `run` slot is the card campaign's, read by its War Map and cleared by its `settle`, and a discriminator is a schema change, which is P11's with the owner's approval.

**The finding that moved the numbers.** P9 fitted each level alone, from full health (a good bot won about 88% of the regular levels and 60% of the bosses). A walk has no full health and a loss goes back to level 1. Played through `WheelRun` with P9's sizes, a good bot (70% of its beats) cleared a region on 5% to 20% of its walks and a middling bot (40%) on none, so a region was a wall. A walk with only the 25% floor and no heal was worse (a scratch run: 0 to 6% for the good bot). `refit` scales each region's whole row of `DMG` (one factor a region) until the good bot clears 50% of its walks (`TARGET.clear`; about every second walk), seeds fixed: the factors are 0.54 to 0.66, nearly the same in every region, which is the carry-over's cost. `HP` is untouched. The stored `DMG` is `fit 1 10 150` then `refit 1 10 150`; `HP` is `fit 1 10 150`.

The bots' campaign table (`lune run tests/WheelFit campaign 150`; cleared % of walks of the region at its own animal level, and the mean fights a walk takes; a walk is level 1 to the boss, a loss starts it again; the seeds are 1 to 150, the ones the refit bisected on, so the good column's 50% is the target reproduced and in-sample):

| Region | perfect | good (70%) | middling (40%) |
|---|---|---|---|
| 1 | 100% (10.0) | 50% (9.3) | 0% (5.5) |
| 2 | 100% (10.0) | 51% (9.1) | 0% (4.0) |
| 3 | 100% (10.0) | 50% (9.2) | 0% (3.4) |
| 4 | 100% (10.0) | 51% (9.1) | 0% (3.2) |
| 5 | 100% (10.0) | 51% (9.2) | 0% (3.3) |
| 6 | 100% (10.0) | 51% (9.0) | 0% (3.2) |
| 7 | 100% (10.0) | 50% (9.1) | 0% (3.1) |
| 8 | 100% (10.0) | 50% (9.2) | 0% (3.2) |
| 9 | 100% (10.0) | 51% (9.1) | 0% (2.7) |
| 10 | 100% (10.0) | 50% (9.0) | 0% (2.7) |

On fresh seeds (5001 to 5040, the ones `WheelRun.spec` plays, 40 walks a region) the good bot clears 57, 52, 37, 37, 47, 45, 45, 40, 37 and 35% of regions 1 to 10 (mean 43.5%): a little under the target and within the noise of 40 walks (about 8 points a region); the spec holds it between 30% and 72%.

The good bot's walks cleared when the team's animal level is not the region's (`campaign 60 <level>`):

| Region (asks) | level 0 | 8 | 24 | 70 |
|---|---|---|---|---|
| 1 (0) | 47% | 95% | 100% | 100% |
| 3 (8) | 0% | 48% | 98% | 100% |
| 5 (16) | 0% | 2% | 87% | 100% |
| 8 (30) | 0% | 0% | 25% | 95% |
| 10 (42) | 0% | 0% | 2% | 85% |

Level by level from full health (`table 40`, the P9 table after the refit; win % over the nine regular levels / the boss): perfect 100 / 100 everywhere; good 96 to 99 / 82 to 95 (P9's: 87 to 91 / 52 to 65); middling 26 to 62 / 0 to 8; poor 7 to 37 / 0. A fight takes the same rounds (3.1 to 3.8 for the good bot) and the good bot's stars are 2.63 in region 1 down to 1.3 in regions 6 to 10.

What this does and does not say: a perfect player never loses; a good player loses about one walk in two, always late (a walk takes 9 fights on average), which a loss that restarts the region makes expensive; a middling player cannot clear a region at its own level and has to train or practise; a team far over the region's level walks it and one far under it never clears. Whether a good player should clear on half of the walks, and whether a loss should restart the region at all in a combat whose fights take a minute or more each, is the owner's to say after playing; both are drafts (`TARGET.clear`, `WheelRun.finish`). The real team is not the reference one, so a real region is easier or harder than the tables by how it differs; the Titan of regions 3 to 10 inflates the team's average health.

**What is open for P10b and later.** (1) A turn clock that only closes the stage and keeps the run is not v5's, and not the card combat's; the owner may prefer a missed phase to play a default input. (2) Settled in STATION-371: the one SPECIAL button (decision 23) spends the whole bar, the part under a whole level included. (3) The save (P11) and with it a kept run that survives a restart. (4) A heal between levels the player can choose (items, utility) in place of the fixed 40%.

Not run in the engine (no Studio of its own was free); nothing in P10a reaches a screen.

## P10b: the host and the screens (STATION-368)

The campaign now plays on the stage preview's stage, a level at a time, judged by the server and paid by the card campaign's own bank and settle. It stays shut: the new pinned flag `StationConfig.WHEEL_OPEN` is false, so only an admin can start it, and P15 flips it. This is the contract (rule 8); there is no save change, no schema or version change and no payout change.

**New requests** (both `StationConfig.WHEEL_OPEN or isAdmin`; `Payload` validators only):
- `wheel_campaign(stage 1..10, fresh 0|1 optional)`: starts region `stage` with the player's own team, or the run kept for it (`fresh` 1 starts it over). Refused `in_run` (a party), `loading` (no save yet), `tutorial` (decision 0170), `closed` or `no_team` (`RumbleCampaign.canStart`; an admin is let past both: with no team they get the strongest test team, and what they bank is what the save has opened, so a region the save has not opened pays nothing), `busy` (no free arena). It checks before it leaves anything: a refused start keeps the stage and the run as they were.
- `wheel_next()`: the level after the one just fought, once its fight is over (refused `phase` while one is on, `none` with no campaign stage): the run goes on, or a lost or cleared region starts again at level 1.
- `wheel_beat` and `wheel_input` are open to the same people; `wheel_stage` (the bot preview) stays admin-only.

**Messages** on the existing "wheel" Fx event: the stage message gains `campaign = { stage, level, levels, resumed, stars, retry }` (`resumed` only when `wheel_campaign` picked a kept run up); the `show` sheet gains `foeHp` and `foeDmg` (the client's mirror is made with them, and its chips start on each animal's carried health, `Fighter.have`); the judge's `answer` gains `done = { kind, level, stars, list, note, next }` on the input that ends a fight (`kind` is `WheelRun.finish`'s: next, cleared, retry or lost; `note` is what `WheelPay` paid); a `closed` message has why `late` besides `idle`.

**What each exit does to the run** (the kept run is server memory, `kept[UserId]`, an hour; a server restart loses it until a later save bump puts it in the save):
| | the run |
|---|---|
| the level's fight ends | as `WheelRun.finish` left it: the next level (carried health), the boss's rested retry, or gone (lost, cleared) |
| LEAVE, another battle or a wave fight, between two levels | kept as it is |
| LEAVE, another battle or a wave fight, mid-fight (`rumbleOut` calls `Rumble.wheelOut`) | dropped: the next start is level 1, what the won levels banked stays |
| idle for five minutes, disconnect, or the turn clock | kept as the level began (the idle sweep and `PlayerRemoving` stop the stage, never `wheelOut`) |

**The server judges the end.** Each accepted input is checked against `WheelRun.verdict`: the rules' own end, or a fight past 12 rounds (lost, the judge closed). `WheelRun.finish` moves the run on and the owner's `step` pays, once, inside the same input's handling. The turn clock (`arm`, one `task.delay` chain a stage) compares `WheelRun.late` with the judge's `askedAt`; late stops the stage with why `late`, walks the player back to the portal as the idle sweep does, and the HUD says so.

**Pay** (`WheelPay`, pure, with a spec; called from `StationsServer`'s `wheelStep` inside `saves.apply`, with `campaignStep`'s dice dance and `Analytics.because(player, "rumble_pay")`): a won level is `RumbleCampaign.bank` (so the replay share is once a day a battle, and a closed region pays nothing); the boss falling adds `RumbleCampaign.settle` with the ten stars (best, the saved stars, the chest's card kinds: the chest holds reel cards since P11c). A lost fight or the boss's first loss pays and saves nothing. Equal to the card campaign's pay by test but for the chest (`WheelPay.spec`: bank and settle compared with the card path's, a whole perfect walk saves ten stars). `settle` also clears `Profile.run` (the card campaign's slot): an admin who plays the Wheel campaign moves their real save, and a card run they had kept is lost.

**Screens.** The stage's header reads REGION n, LEVEL k OF 10; after the fight a result panel shows the verdict, the stars and what it paid, and AGAIN becomes NEXT LEVEL, PLAY AGAIN (after a clear), TRY THE BOSS AGAIN or START AGAIN. No bot is offered in a campaign level: the bot never sends its inputs to the judge, so it could not finish one. The Spawn tab gains "Wheel Campaign" buttons (regions 1, 5 and 10; region 1 from a new run).

**Caveats.** The seed is sent to the client (the judge, not secrecy, is what keeps a fight honest). All the numbers are the drafts of P10a. A level left to expire (the turn clock, idle, a disconnect) keeps the run as it began and resumes on a fresh seed, so a fight that is going badly can be rerolled at the cost of the wait; the card campaign's idle keep is the same. A round whose judge stops answering (a refused input, no reply in 10 s) leaves the client with LEAVE only, which gives the level and run up, and a line saying so. The admin fallback team and the `canStart` bypass exist for tests only. `StationsServer` is near Luau's 200-local limit, so the logic lives in `Rumble` and `WheelPay`.

**Not yet** (later PRs): reel cards, chests and the conversion in the save (P11), the bounty and tower (P12), the intro (P13), gamepad and reduced flashing (P14), the flip (P15).

## HUD slice 2: the one SPECIAL button (STATION-371)

Decision 23 built. In the choose phase (an animal with 100 power or more) the deck shows the boards' pc-05 pair: a gold SPECIAL button (the word, a star for each whole level the bar holds, "spends the whole bar") and SPIN INSTEAD. The three level cards, UNLEASH and the digit keys are gone from that phase; Space, Enter or A is the special, S or B spins, and the 0.25 s guard against a stray press stays. The button sends `{ t = "special", level = powerLevel }`, as the bots always did. The headline names the animal and the special it would play ("SUN LION CAN SPEND POWER", "FLAME POUNCE: a guaranteed special, or spin as usual").

**The rules change (the one).** `onSpecial` now spends the whole bar: `pw` goes to 0 and the `special` event's `spent` and the `power` event's `amount` are the bar as it was (250, not 200). v5 spent `level` levels and kept the rest, and the rest bought nothing: a special's strength is the level the bar held. So this is the owner's "uses your entire bar" read as written, closing P10's open item (2). The `level` input stays (a bar of 300 asked for level 1 empties itself for the level 1 special; only the button's level is sensible, and a modified client can only hurt itself). Balance: the bots always send the highest level, so the fitted tables are what they were fitted on, except that about 5% fewer specials are cast in a walk (the part of a bar kept under a level was spent later, on average 30 power a special). Measured by emulation before the change (800 fresh seeds a region, the good bot, `WheelRun` walks) the clear rate moved by -1 to +3 points a region, inside the noise and the spec's band, so `DMG` is not refitted; the numbers on the real rules are in the task's evidence.

**Draft choices.** The pair stands in the room the hidden strips leave (the board floats it above the deck, over the stage), at 340 x 76 and 200 x 52 deck units (the board's are 258 x 44 and 156 x 44: a phone's scale makes 44 units about 28 px). The strips stay hidden in the choose phase as before (they would show the previous roll). The look is the boards' (gradient #ffd23c to #f2b632, edge #6b4a0a, shadow), the star glyph and the type are placeholders. The phone layout is P14's.

## P12b: Rift Dive stops raising `best` and the stars (STATION-374)

Decision 14 ("Rift Dive stays but no longer raises `best` or `stars`"), built behind the flag. Today a wave won in Rift Dive writes the same two fields the campaign's `settle` writes (`StationProgress.clear` raises `best`, `setStars` raises that wave's stars; wave n and battle n are one slot), so a published main with the Wheel open would still let a dive open campaign regions. With `StationConfig.WHEEL_OPEN` true:

- `waveFight` calls `StationProgress.clear(q, level, true, friend, true)`, the new `dive` argument: the pay is a replay's share (`StationProgress.replayed(p, level)` is `p` as if the wave were already cleared, so `payout` gives the replay rate) and `best` stays where it is; and it does not call `setStars`. The pay shown at the start of the fight is the same share, and the "First clear!" flag is off (nothing is a first clear in a dive any more).
- **The client says the same** (found by the review: the menu and the result screen still told the old story). The Rift Dive wave panel shows "A REPLAY PAYS" and the replay share for every wave; a won dive's result says "A dive saves no stars: the campaign does." in place of the star goals and shows no stars (the server sends `stars = 0` and `dive`); and the retry button after a loss, or after the last wave, starts no higher than one past the campaign's `best` (the server sends `retry`), because a dive that continues runs past that and a fresh start there would be refused by `canFight`. Two new fields and one changed on the existing `wavedone` message (`dive`, `retry`, and `stars` sent as 0) and no new request, so the request table is unchanged.
- With the flag off (published main today) every call is as it was: the new argument is `false`, the pay and the writes are unchanged. `StationRelease.spec` reads the server's source and holds that both `clear` calls carry the flag and that the one `setStars` sits under it.
- The start gate is still `canFight` (a wave up to one past `best`), so a dive starts no higher than the campaign has opened, and a dive that continues goes on to wave 300 as before. Anyone whose `best` is already past the campaign's (from the old waves) keeps it: nothing lowers `best` or a star. No save field, no `VERSION`, no remote changes.

**Draft, open to the owner:** Rift Dive pays **a replay's share on every wave, every time** (about 40% of a first clear's coins, XP and samples, `LevelRules`' own rate), because nothing is a first clear in a dive once `best` is the campaign's. Today a wave above the best pays in full once. The boss chest still comes once for each boss wave won, but what follows the replay share and the campaign's `best` now changes with it: the run's pot adds a share of each win's pay (so it fills slower), the chest's egg tier is read from `best` (`bestEgg`), which a dive no longer raises (a dive of wave 10 with `best` 9 gets the egg the campaign has opened, not the wave 10 one), and the sample drops of the low waves floor to nothing (waves 5 to 9 give none at the replay rate). Not changed here: the War Map's "Best: wave" chip and the cleared marks now show the campaign's progress; a Rift Dive record of its own (a new save field) is the owner's to ask for.

## P11a: the permanent reel cards' model, pure (STATION-372)

What P11 found before any code (read-only scouting of the save, the card combat and these docs):

- **A Wheel boss clear already stores cards, as old kinds.** `WheelPay.step` calls `RumbleCampaign.settle`, which rolls the chest and adds old kinds (a1 to drain) to `Profile.cards`. The Wheel cannot use them, and the stage panel shows only a count. P11c replaces it.
- **`VERSION` is a content version, not a schema version,** and is 23 now. A save with a new field must raise it so a server on the old version never loads and strips it (it is kicked with "A new update is out" instead); the next is 24. `SAVE_SET` is a different thing (it names the DataStores; raising it wipes everyone) and is not touched by any of this. The golden saves the plan promised (v11, v21) did not exist yet: P11b builds them from the old commits.
- **Items and picks need no save field.** Items are two per-battle slots of the card combat with no inventory; the Wheel's between-level heal stays a fixed 40%. A pick changes only the run's reels, in memory.

What is built (all pure, nothing saved, paid, sent or shown):

- `Fighter.bot` in `WheelDuelRules`: an effect reel instead of the kit's (only the pool's cards and the two duds, one to `K.reel.EFFECT_MAX` slots, else `fighter`). Absent, the run is event for event what it was; the judge and the client mirror need no change, since the sheet's fighters carry it.
- `ReelCards`, a leaf: the model below, `fromCards` (what the old cards are worth) and `fit` (owned cards onto a team's fighters). 13 + 5 specs; the hook's and the leaf's mutants are killed.

The model (every number a draft):

- A **reel card** is one of the rules' 14 upgrade-pool effect cards, so its rules, its name and its look (`WheelCardLook`) already exist. A person **owns a count** of each, as they own the old cards (at most 99). Moves are not reel cards: they are class-specific, and the conversion gives effect cards only.
- **Equipping is derived, not saved**, as `RumbleCampaign.deck` derives the card deck. In team order each animal takes the best card still in stock (`ORDER`: the amplifiers, then the bonuses, then the aids and the team cards), `BUDGET` = 1 times, appended to its kit's nine-slot effect reel; a card is on one animal. The cap of 11 slots leaves room for a stage pick. There is no collection screen (0167 built none).
- **Picks stay the run's.** They tune the stage only and die with the run, as decided.
- **The old cards convert through a draft table, at the flip:** a1 hunter, a2 opener, a3 amp3, d1 steady, d2 slow, d3 net, u1 cheer, u2 pass, u3 ppay, sweep half, double dbl, drain vulture. One to one by what a card was for (attack to growing bonuses, defence to the QTE aids, utility to team and pay cards, a move card to the nearest amplifier or bonus); clutch and under are chest-only. It is a non-destructive view over `cards` until the card combat goes (P16): the card combat is live and reads `cards`, so zeroing them early would empty every deck. The owner approves this table before the flip.

Not measured: the fitted tables (`DMG`, the bands) were fitted on base reels. A card is one more slot on a reel the player stops with an aimed tap, so its pull on the clear rate is unmeasured; `WheelFit` has no collection argument yet. P11c either measures it or bounds it (done in P11d, below).

**Open for the owner (the default taken in the draft is in brackets):** (1) are cards counts of copies, one animal each, or an unlock per id [copies]; (2) one slot an animal [1, appended]; (3) does a chest also give moves [no]; (4) the conversion table above; (5) what surplus does, since a team of four takes at most four cards while chests give about 30 over ten regions [nothing yet]; (6) should the kept Wheel run be saved in the same version bump (a `wrun` field) rather than live for an hour in server memory [yes, same bump: a second bump later kicks stale servers again]; (7) before the flip, do admin boss clears pay reel cards or keep paying the old kinds [old kinds until P11c].

**What follows:** P11b (a `reels` count map in `StationProgress`, `VERSION` 24, the sanitize path and the golden saves; **needs the owner's approval, rule 7**: given, STATION-376) and P11c (the boss chest pays reel cards through `ReelCards`, `WheelShow.sheet` fits the player's, analytics parity), each with the next free task id, each from main.

## P12a: the bounty and the tower on the Wheel, pure (STATION-373)

What P12 found before any code (four read-only scouts: the bounty, the tower, Rift Dive, the Wheel host):

- **Both modes are card combat only today** (`rumble_bounty`, `rumble_tower`, their `bountyStep` and `towerStep`); no Wheel code touches them. Their pay is `RumbleCampaign.claim` (the day, 3 times a level's first-clear coins, its first-clear XP, one power card, a shorter training) and `climbed` (the week's best, coins every fifth floor), which write nothing else.
- **`WheelPay.step` is the wrong pay for them**: it banks (`won`, the day's replay share) and settles (`best`, stars, the chest, the kept card run). Decisions 0174 and 0179 (and the host's `bountyStep` and `towerStep`) keep both modes off `best`, the stars, the banked share and the kept run, so the host must call `claim` and `climbed` and never `step`.
- **The Wheel host keeps one run a player** (`kept`, server memory). A bounty or a tower floor must not read or write it: P12c carries a kind on the host's own `Campaign` and keeps `Run` campaign-only, which stays so while the run is not saved (P11b added `reels` only; a `wrun` field is a later, separately approved bump).
- **Rift Dive writes `best` and `stars` in `waveFight`** (`StationProgress.clear`, `setStars`), the same two fields the campaign's `settle` writes. Read-only has to wait for the flag, or a published main would stop Rift Dive's progress while the card campaign still pays `best`: P12b, behind `WHEEL_OPEN`.

What is built (pure; nothing is saved, paid, sent or shown, and nothing in the game calls it yet):

- `WheelDuelRules.Options.redraws`: the team's redraws at the start of each round, 0 to `K.reel.REDRAWS`; default and absent are what they were, so no run changes. It is the Drought twist's hook (the card combat's stamina does not exist in v5).
- `WheelMode` (a leaf over `RumbleCampaign`, `WheelRun`, `RumbleData`): `bounty(p, day)` is the card combat's (the highest region the save may start, level `4 + day % 5`, the twist by the day); `bountyLevel(p, day, team, titan)` is that one fight as `WheelRun.level` makes a campaign level (full health, the campaign's sizing) with the twist applied: **Iron Legion** foe health times 1.5, **Fury** foe hit times 1.4 (the card combat's own numbers, from `RumbleData.TWISTS`), **Drought** no redraws and no stamina second redraw; `towerStage`, `towerRun`, `floor` and `finish` are the tower's: a run at level 1 of the region under the highest the save may start, a floor's number its battle's number, and a result as `WheelRun.finish` has it except that a loss on the last floor is a loss, with no boss retry. 18 + 4 specs.

Defaults taken (each open to the owner):

1. **Ten floors are the ten fights of one region**, the one under the highest the save may start (the card tower started there too, so nobody replays the easy floors). A floor keeps its battle's number, so `climbed`, the week's best, `p.tower` and the leaderboard are unchanged: no economy change, no save change, no new data store.
2. **The tower's pay is unchanged**: twice a battle's first-clear coins at every fifth floor, once a week. In a ten-floor window that is two floors (levels 5 and 10). `climbed` also pays the fifth floors *below* the window a climb reaches (a climb to floor 25 pays 5 to 25), as the card tower did when it started past floor 1; kept as is. The owner may want the window's floors only (an `climbed` that counts from the climb's first floor).
3. **A loss ends the climb, leaving ends it, and the floors already won count** (they are paid as they are won), as the card tower. Health is carried and healed as in the campaign (a quarter floor, 40% heal between floors).
4. **The bounty's pay is unchanged** (`claim`): one old-kind power card, which the Wheel cannot use until the flip converts it (P15).

Measured (`lune run tests/WheelFit modes 60`, the reference team of the region's own level, 60 seeds, in-sample; the bots are the P9 bots):

| region | bounty, good bot: none | Iron | Fury | Drought |
|---|---|---|---|---|
| 1 | 96% | 91% | 93% | 96% |
| 2 | 94% | 86% | 90% | 93% |
| 3 | 96% | 91% | 89% | 96% |
| 4 | 96% | 87% | 86% | 95% |
| 5 | 98% | 89% | 92% | 97% |
| 6 | 96% | 89% | 91% | 96% |
| 7 | 97% | 90% | 94% | 96% |
| 8 | 98% | 91% | 94% | 97% |
| 9 | 98% | 87% | 92% | 96% |
| 10 | 97% | 89% | 91% | 96% |

(Levels 4 to 8 averaged, from full health.) The tower, a climb of ten floors with no retry: the perfect bot clears 100% in every region (ten floors); the good bot clears 33 to 43% for a team of the region's own level and 55 to 75% for the next region's (8.1 to 9.5 floors won on average); the middling bot clears none (1.6 to 5.6 floors). Regions 1 to 9 only: the tower's region is the one under the highest, so it is never the tenth.

Not measured, and the caveats: the bots redraw only a roll that lands a dud, so **Drought costs them about a point and costs a person more** (a person redraws for a better card); it is untested with people. A good bot clears a bounty 86 to 98% of the time, which may be too easy for a daily; the multipliers are the card combat's and were never refitted. A person's tower is untested.

**A cost of default 1 to say plainly:** the card tower could climb to floor 100, and the pay at floors 95 and 100 is its largest. The ten-floor tower of the region under the highest is never in region 10 (floors 91 to 100), so its ceiling is floor 90 and those two rewards are gone; the highest region as the window (question 1) brings them back.

**Open for the owner (the default taken in the draft is in brackets):** (1) the tower's region: the one under the highest, the highest, or the player's pick [under the highest]; (2) whether the tower pays the fifth floors under the window [yes, as before]; (3) Drought's strength [no redraws]; (4) harder twists [no change].

**What follows (P12b and P12c are built, see below):** P12b (Rift Dive's `waveFight` pays through a twin of `StationProgress.clear` that never raises `best` and a `setStars` that is not called, when `WHEEL_OPEN`); P12c (the host: two requests, `wheel_bounty` and `wheel_tower`, a kind on the host's `Campaign`, `redraws` carried by `WheelJudge`, `WheelShow`'s sheet, the host's `showOf` and the client mirror, none of which carries it today (a judge built from a Drought level would give the team its redraw while the rules built here do not), with a spec that a judge built from a Drought level has no redraws; the host gates with `towerOpen`, `claimed` and `canStart` as `campaignStart` does; **a remote contract change, so a record**); P12d (the client: the stage's header and result panels, the War Map's two cards pointed at them when `WHEEL_OPEN`). Each from main with the next free task id.

## P12c: the host for the bounty and the tower (STATION-375)

**A remote contract change (rule 8).** The host stands the P12a modes. Behind `StationConfig.WHEEL_OPEN` (false): until the flip only an admin can reach any of it.

**Two new requests**, both `args = {}`, both answering `(ok, why)` like the rest:

- `wheel_bounty`: today's bounty on the Wheel (`WheelMode.bountyLevel`): one fight of the highest region the player may start, level `4 + day % 5`, under the day's twist, once a day. Winning it claims the card bounty's prize (`RumbleCampaign.claim`: 3 times the first-clear coins, the first-clear XP, one old-kind power card, training hurry).
- `wheel_tower`: the climb on the Wheel (`WheelMode.towerRun`): the ten floors of the region under the highest, from floor 1, `wheel_next` going up a floor and a loss ending it. Each floor won pays what the card tower's floors do (`RumbleCampaign.climbed`, every fifth floor, once a week).
- The refusals (`why`): `admin` (not open yet and not an admin), `in_run`, `loading`, `tutorial`, `tower` (not open: region 1 not cleared), `claimed` (today's bounty is won), `in_battle`, `stage`, `closed` and `no_team` (`RumbleCampaign.canStart`), `busy` (no free arena) and `arena` (the stage could not be stood), and `judge`, `kind` and `level` (the fight could not be made: not reachable from a request). They are the gates of `campaignStart` (the card campaign's start), in the same order, then the arena.
- **Existing requests:** `wheel_next` takes a tower's next floor and now answers `over` after a bounty or a climb that has ended; `wheel_input`, `wheel_beat` and `rumble_leave` are unchanged.
- **Existing messages, additive:** the "wheel" message's `campaign` gains `kind` ("campaign", "bounty" or "tower"), `twist` (the bounty's) and `floor` (the climb's, its battle's number), and its `show` gains `redraws`. The client and the server ship together, so the client of the same build reads them (`WheelRound` makes its mirror from `show.redraws`); an older client would build a mirror with the default redraws against a Drought judge, which is one more reason the flag stays shut until the flip. The answer's `done` keeps its shape: a bounty ends "cleared" or "lost" with `note = { bounty = prize, friend }`, a floor ends "next", "cleared" or "lost" with `note = { tower = { best, coins } }`, as the card combat's notes were.

**What it does and does not touch.** A bounty or a climb reads and writes **no** campaign progress and **no** kept run. The host's `Campaign` gains a `kind`; the `Run` (which a later `wrun` bump may copy into the save: P11b did not) stays campaign-only. `remember` (a local of `Rumble.luau`) is the one place that writes the kept run besides the campaign's own start, and it ignores a bounty or a climb, so `rumbleOut`, a LEAVE or a late close of one cannot drop a run left to try it. The two requests refuse `in_battle` while a level of the campaign itself is on (and while a card campaign battle is), so starting one never backs out of a run: the player LEAVEs first, as the card bounty and tower already required. What pays is `wheelStep`'s, by `info.kind`, through `claim` and `climbed` and never `WheelPay.step`, which would move `best`, the stars and `won`; a spec holds that the two branches name none of the campaign's bank, and `WheelMode.spec` that `claim` and `climbed` leave `best`, `stars`, `won` and the run alone.

**Drought now reaches the fight.** P12a recorded that the judge and the mirror did not carry `redraws`. They do: `WheelShow.options(fight, sizing)` makes the rules' options from a fight and its sizing, the judge (`WheelJudge.new`) and the client's mirror (`WheelRound.begin`) are both made from it, and `WheelRun.sheet(level)` makes the sheet the client is sent from the level (the host's own `showOf` is gone). `WheelMode.spec` holds that a judge and a mirror made from a Drought level have no redraws (the stamina stat's second too) and stay equal through a whole fight, and that Iron Legion and Fury leave them as they were.

**Defaults taken, open to the owner:**

1. An admin with no team gets **no** test team for the bounty or the tower (the campaign's `wheel_campaign` gives one): a bounty a test team won would claim the real day. It is refused `no_team`.
2. A win on the climb is reported to the tower board only once `WHEEL_OPEN` is true (the card tower's is, for everyone): an admin's tests on the published game stay off the players' board.
3. The tower's floors show the stars `WheelRun.finish` works out, but nothing saves them (the card tower's floors showed none); the bounty's win has none (`stars = 0`). The result screen is P12d's to word (**reversed in P12d: the result shows no stars**).
4. Leaving a climb, or a late close, ends it: the card tower had no kept run either.

**Not seen:** no screen yet shows either mode (P12d), so nothing here is on a player's screen. `Rumble.luau` and the server script were **not run in the engine**: Lune cannot, and a Studio pass was not possible on the machine this was built on (about 1 GB of its 15 GB was free with two other Studio windows open, and a third hangs). What holds the host is the pure parts' specs (`WheelMode.outcome`, `nextRun`, `sheet`, `options`, `claim` and `climbed` leaving the campaign alone), source-text specs on the lines that matter, and the review; it needs a Studio look before P15.

## P11b: the reel cards in the save, and the version bump (STATION-376)

**A save change (rules 7 and 8), approved by the owner** for exactly this: a `reels` count map in the player save, `VERSION` 23 to 24, golden saves. Nothing else is saved, and `SAVE_SET` stays 2 (a spec holds it).

**The field.** `Profile.reels` is a count of each permanent reel card, dense (all 14 ids present, 0 when none), each at most `MAX_CARDS` (99), as `cards` is. `sanitize` reads the known ids only: a text, a negative, a fraction, a NaN or a number over the cap is repaired as `cards` is, an unknown id or a non-table `reels` leaves zeros, and a save from before the field has none. **Nothing is granted for the old cards**: unlike `cards` (whose starter cards a pre-cards save got on reading), a missing `reels` stays empty, because the conversion table is a draft the owner has not approved and it is the flip's (P15). `public` and `snapshot` carry it with no change, so the client can read it when P11c needs it.

**The ids are the save's own list,** `StationProgress.REEL_IDS`, not a `require` of `ReelCards`: `StationProgress` is required by the server, the main HUD script and most of its parts, and a `require` would load the 1,987-line rules into all of them (and need a new row in `stations.project.json`). `ReelCards.spec` holds the list to the rules' pool and `ReelCards.ORDER`, and the content check's list now includes the 14 ids (`r:`, 124 ids in all), so a card the pool gains or loses fails a spec until `VERSION` is raised again.

**The bump.** `VERSION` is 24: a server on 23 meets a save stamped 24, answers "newer" and sends that player to a newer server with "A new update is out" rather than load it and strip `reels`. The first server on 24 to load a save re-stamps it 24, so after the first publish **a rollback below 24 locks those players out** (roll forward only; the rollback runbook already says so). Nothing publishes in this PR.

**The golden saves** (`tests/fakes/golden/StationsProfileV11.json` and `V21.json`, REL-19): each was made by running a short session on the commit that first set that `VERSION` (9b0d33e8 and c4c4d1a7), with that commit's own `StationProgress` (its default save, animals given and bought, cards, stars), and written as JSON. Their coins, XP, best wave and finished tutorial (`intro`, `tour = 0`) are set by hand. They hold no player's data (no names, receipts, codes or notices); their animals are all of one trained level, their upgrades, samples and played times are the defaults, and their ids have no gaps (a fuller save would catch more). `tests/StationSaves.spec.luau` loads each through today's `sanitize` (every animal, the team, the eggs, the old cards, the best and the stars kept; the version 24; `reels` empty; the same read twice) and through `SaveStore` with the server's own functions (online, written back as 24), and holds that a save stamped newer than the build is never loaded or written. The server's own `tooNew` (its whole predicate and its pass-through in `Saves`) is pinned by its text, since a spec cannot run the real one.

**Not done here, still the owner's:** the kept Wheel run is **not** saved (a `wrun` field was offered and not approved, so the run still lives an hour in server memory; adding it later is a second bump that kicks stale servers once more), nothing pays `reels` yet (P11c), and the draft numbers of P11a stand.

**Not checked:** a save of a real player (the goldens are synthetic: the old code's own, with a few fields set by hand), and the first load of a v24 save by a v23 server in Studio or on Roblox (specs hold the `tooNew` rule with the fake store and the server's predicate by its text; the kick and its message are as for every earlier bump).

## P12d: the screens for the bounty and the tower (STATION-377)

The host (P12c) stands both modes and sends their `kind`; this is what a person sees. Client only: **no remote request, save field or payout changes**, and the card combat's bounty and tower are as they were while `StationConfig.WHEEL_OPEN` is false.

**The stage's header** (`HudWheelStage`) says which mode it is: the bounty `DAILY BOUNTY · <twist>` with the twist in words under it, the tower `WEEKLY TOWER · FLOOR n` (the battle's number) with the region, its place out of ten in it and that a loss ends the climb. The campaign's header is as it was.

**The result** has no stars and no banked share for either mode (neither counts: P12a). A won bounty says what it paid (coins, XP, the training hurry, a power card) and has no button: it is claimed for the day and LEAVE is the way out. A lost bounty says nothing is lost and offers TRY AGAIN (`wheel_bounty`). A floor won says its best this week and the coins of the climb so far and offers NEXT FLOOR (`wheel_next`); the top floor and a loss end the climb and offer CLIMB AGAIN (`wheel_tower`, a new climb at once, as the card tower's CLIMB AGAIN was). The button asks for whatever its result says (`againAsk`), and a new stage puts it back to `wheel_next`. A late close and a server that stopped answering are worded for a mode that keeps no run (only the campaign's is kept an hour): a bounty's stays open, a climb's floors still count.

**The War Map's two cards** send `wheel_bounty` and `wheel_tower` once `WHEEL_OPEN` is true and `rumble_bounty` and `rumble_tower` until then; the bounty card's twist line and the tower card's line read as the Wheel's modes. `WheelMode.about(twist)` words a twist for the Wheel (Drought took stamina away from the cards and takes the redraws away here; Iron Legion and Fury are the card combat's words). Until the flip an admin reaches both from the admin menu's Spawn tab ("Wheel Bounty (today's)", "Wheel Tower (a climb)"), as the campaign's tests are reached.

**Defaults taken, open to the owner:**

1. **No stars on the tower's floors either.** P12c's default 3 said the floors would show the stars `WheelRun.finish` works out; a count that nothing keeps would mislead, so the result leaves it out.
2. A lost bounty can be tried again at once (it claims nothing; today's bounty stays open until it is won).
3. The won bounty's card is named only as "a power card" (its kind is an old card, which the flip converts), and the friend bonus is not named (the coins shown already include it).
4. `CLIMB AGAIN` has no limit: the tower's pay is once a week from the week's best, so a climb that does not beat it pays nothing more.

**Not seen:** none of it has run in the engine or been looked at: the HUD scripts need a Roblox place Lune does not have, so source-text specs (`StationRelease.spec`) hold, line by line, the request names, which header and which result each kind gets and the branch each result takes, that the button asks the request its result names, that no star or banked share is worded for a mode, and that the client reads the fields the server's note, the prize and the stage message carry (not that it reads no others); `WheelMode.about` has a behavioural spec. How the text fits the stage's 520 px labels (the won bounty's line, about 60 characters with every part, will probably overflow its label: the visual overhaul of these screens is the place to wrap or shorten it), where the cards sit, and both modes' whole flow through a Studio session are owed before the flip (P15).


## P11c: the boss's chest pays reel cards (STATION-378)

P11c was one step in the plan (the chest, the fit and the analytics); it is split in two so each stays reviewable: this PR is the chest and what is logged, and P11d is the fit onto the team's fighters, with the measurement that bounds its pull on the clear rate. This one changes **no fight**: a reel card is stored and nothing yet puts it on an animal (P11d, below, does).

What is built (every number a draft):

- **The Wheel's boss chest holds reel cards.** `WheelPay.step` settles the region as before (the rest of the first-clear pay, the stars, `best`) but passes `RumbleCampaign.settle` a chest of its own, so the cards go into `Profile.reels` (`StationProgress.addReels`: one for each id rolled, kept at 99, cloned before writing as `addCards` does) and the card combat's `Profile.cards` are not touched. The count is the card combat's (`RumbleCampaign.CHEST`: 3 the first time a region falls, 1 on a replay). `settle`'s new last argument is optional and the card combat passes none, so its pay is byte for byte what it was (a spec holds it).
- **What a chest holds** (`ReelCards.TIER`, `FROM`, `WEIGHT`, `holds`, `chest`): numbers that start from the card combat's chest (its ★, ★★ and ★★★ open at region 1, 2 and 5 by 6, 3 and 1; its chest has three cards a tier and moves from region 3, this one five, five and four cards, so the shares differ). Tier 1 (the QTE aids and the team cards: steady, slow, net, cheer, pass) from region 1 by weight 6; tier 2 (under, opener, ppay, hunter, vulture) from region 2 by 3; tier 3 (the top four of the fit's order: amp3, dbl, half, clutch) from region 5 by 1. Every card of the pool is reachable by region 5, and clutch and under, which no old card converts to, are reachable only here. The dice are the server's: the same state gives the same cards, so `saves.apply` running the change twice pays the same.
- **The result names the cards.** The stage's result line says `region pay +N coins, cards: Steady Hand, Safety Net, 3x` (`ReelCards.name`: the rules' names with each word's first letter up), not a count.
- **Analytics parity.** `wheelStep` logs what `campaignStep` does, under the same names, so one dashboard reads both: `RumbleLost` on a lost fight (region and level), the funnel step `BATTLE + level` on a win of a region 1 level that is not the boss, and `RegionCleared` with the stars when the boss falls. A bounty and a climb log none of it (they are not the campaign), and neither does a fight that paid nothing (an admin may play a region the save has not opened or with no team: `bank` and `settle` refuse it, so only the loss is logged). An admin's other test fights log as a player's do, since the module has no admin skip.

Defaults taken for the owner's open questions of P11a (the others stay open there): **(5) surplus** does nothing (a count past what a team can wear just sits, up to 99); **(7) before the flip, an admin's Wheel boss clear pays reel cards**, no longer the old kinds, so an admin who tests the Wheel campaign now moves `reels` in their real save instead of `cards` (a card region they play still pays old cards).

How scarce the draft makes the top cards: a first clear is three cards. Region 1 gives three tier-1 cards; regions 2 to 4 give about two in three of tier 1 and one in three of tier 2; regions 5 to 10 add one card in twelve of tier 3. So the ten first clears give about 30 cards, of which about one and a half are in tier 3, and a replay is one card with the same odds: a team of four wearing four top-tier cards would take a few dozen boss clears. That is a number for the owner to move (`WEIGHT`, `FROM`, the count), not a rule.

**Not done:** the fit (done in P11d, below); the conversion of old cards, which is the flip's (P15) and needs the owner's approval of the table; the bounty's prize card, which stays an old kind (the flip converts it); a collection screen (0167 built none); the admin Stage Preview and Boss Preview, which pay nothing. No save field, `VERSION`, remote request or flag value changes: the field is P11b's.

**Not seen:** none of it has run in the engine. The result line's width in the stage's 520 px labels is unseen (three card names after the coins is the longest it gets: `region pay +9999 coins, cards: Perfect Pay, Safety Net, Steady Hand` is the worst, about 65 characters, and will probably overflow), and the funnel and loss events are pinned by source-text specs (`StationRelease.spec`), as the server cannot run in Lune; the chest, the pay and the save have behavioural specs.

## P11d: the saved cards are worn (STATION-379)

The second half of what the plan called P11c. P11a made `ReelCards.fit` (what each animal wears), P11b the save, P11c the chest; this puts the three together: **every Wheel fight a person plays is made from the cards they own.** Behind `StationConfig.WHEEL_OPEN` as everything of the Wheel is, so only an admin plays it. No save field, `VERSION`, remote request or flag value changes.

What is built:

- **`WheelRun.level(run, team, titan, reels?)`** fits the saved cards onto the fighters (`ReelCards.fit`: in team order each animal takes the best card still in stock by `ORDER`, one card each, onto the end of its kit's effect reel, so a reel of nine slots has ten) before the health the run carries is set. With no `reels` (the tests and the tuning harness) the fighters are plain as before; the admin's Stage and Boss Previews pay nothing and are shown at the rules' own strength, and never call `level` at all (`WheelShow.setup`). A person with no cards gets the very same fighters, by test. The reel is a field of the fighter, so it rides the sheet the client is sent (`WheelRun.sheet`): the judge and the client's mirror are made from the same table and cannot differ (a spec makes both from one level and compares every unit's reel; the rules take a reel of up to 11).
- **The server reads the cards, the client never sends them.** `wheel_campaign` passes the save's `reels` (sanitised, as the other checks read it), `wheelAside` hands its profile to `Rumble.wheelMode`, which fits the bounty (`WheelMode.bountyLevel` reads `p.reels`) and the climb's first floor, and `wheel_next` reads the save again for every later level: so the cards a boss's chest has just paid are worn at once when the same region is started over, and a climb's floors are all made from one save. No remote gained an argument (pinned).
- **What is not fitted:** the admin previews; a level already on (the cards do not change during a fight).

What the cards do to the clear rate (a measurement, not a retune): a subagent played 4000 fights a cell (regions 1, 3, 5, 8 and 10; levels 3, 7 and 10) and 2000 whole walks with the harness's good bot, with the best four cards (amp3, dbl, half, clutch) on a team of four. A boss clear moved by -1.0 to +0.1 percentage points and a walk by -2.4 to +0.7 (noise about 1): **no detectable pull on the clear rate, so HP and damage are not retuned.** Two limits: the bot aims every tap at one card (amp3) and ignores the QTE aids, so it understates what a person does with them; and with an aimed bot clutch is a worse card than amp3 (-8 on a boss), so "the top tier" is not the same as "the strongest". The worst plausible bound is the QTE aids (steady x1.5, slow x1.3, pass x1.25 on the QTE): +3.6 on a boss and +10 to +14 on a walk if all four animals wore them and they were used perfectly. They are three of the five tier-1 cards (with net and cheer, each as likely as the others: weight 6), which is what a first clear most often pays, so before the flip (P15) a person should play steady and slow once; the cheap bound if they pull too hard is to move those three to a later tier (`ReelCards.TIER`, whose `FROM` is per tier), not to retune the fights. Left to the owner. The measurement's driver was a throwaway outside the repo (`WheelFit` has no collection argument), so it is not re-runnable from here; the independent reviewer repeated three cells (regions 5 and 8 at level 10 and region 3 at level 7, 2000 fights each) and got the same few tenths of a point.

**Not done:** a screen that shows which card each animal wears (the wheel itself shows the extra slot, and the collection and the pick screens are P13 and later); the choice of which animal wears which card (the fit hands out by team order; the plan's P14 and later may let a person pick); the conversion of old cards (the flip's, P15). A bounty's prize card stays an old kind.

**Not seen:** none of it has run in the engine. The reel's tenth slot on the wheel is drawn by the client from the unit's reel, which it already did for the rules' own pick cards, but the stage has not been looked at with it; the server's reads are pinned by source-text specs (`StationRelease.spec`) since the server cannot run in Lune; the fit, the level, the bounty and the judge-and-mirror have behavioural specs, and every one of the 14 cards is walked on every animal of a region (a walk where all four wear it) by a perfect player with the rules taking every input; an independent sweep of 2268 fights and 420 judge-and-mirror rounds with 10267 QTEs replayed found no refused input and no difference.

## P13a: the lesson fight (STATION-380)

The intro's one scripted fight (decisions 16 and the assumption "a scripted fight that cannot be lost"), as pure rules and data. Nothing calls it yet: no host, request, save field, flag value or screen changes, so it is behind everything and shows nothing.

- **The rules' `lesson` option.** `WheelDuelRules.Options.lesson` (a boolean, default false; anything else is refused `options`): a hit on the team leaves an animal at 1 health at least, so nobody falls, `stats.fell` stays 0 and the fight can only be won. The foes are hurt as ever. It is the one place health is taken from the team (`hurt`), and a spec holds that the same fight with the Legion hitting at x80 loses without the option and cannot with it.
- **It travels as the Drought's `redraws` does:** `level.opts` to `WheelRun.sheet` to `WheelShow.options`, which the judge and the client's mirror are both made from, so the two cannot differ (a spec plays both from one level, with the Legion at x80 so that an animal would fall if either dropped it, and compares every animal's health after every input).
- **`WheelLesson`** (new, shared, pure): `fight()` and `options()` (three Shadow Knights at 600 health each, the Legion's claws, bite and gore on reels with no Skull and cards that do little, sizing 1), `level(team, titan)` (a `WheelRun.Level` for any team, plain: no reel cards, every animal whole, the same for everyone), `verdict(rules)` ("won" or nil: **no round cap and never "lost"**, since a player who lands nothing only takes longer and the host will let a stuck player past), and `STEPS` and `step(phase, seen)`: what the screen teaches and when, by the phase of the rules (reels, lock, order, aim, qte, parry, special), each the first time its phase comes. The words and the look are the screens' (P13c).
- **The numbers, fitted with bots** (the Professor's four at level 1, 200 seeds a row): a perfect player takes 2 rounds always, so the Legion always gets its turn and the parry is always met (at 450 each a perfect player won in one round and never met it); one landing 70% of the beats and aiming 70% takes 2 rounds (79%) or 3 (20%); one landing 30% and aiming 20% takes 3 to 9 (mostly 5, about five or six minutes); one that lands nothing takes 7 to 13 and more. Nobody fell in 800 fights. The lesson's length for a person is **not measured**; the HP is a draft.
- **Every step is taught in every fight except the special's:** the power bar must fill first, and it did not in 34% of the 70% player's fights and 22% of the 30% player's (a perfect player always gets it). A player who wins before it fills meets the special in the campaign, untaught. The cheap fix, if the owner wants it guaranteed, is to start the Titan's bar at level 1 (`charge` on its fighter), which offers the special on its first turn in round 1.

**Next (P13b to P13d, not built):** the host (a lesson stage beside `wheelMode`, paying nothing and saving no run, its win calling the intro's `finish`; `introRumble` stays for the card combat until the flip, P15, and the intro's request picks by `StationConfig.WHEEL_OPEN`), the one-time lesson for a player already in the campaign, and the screens. **The one-time lesson needs a save field** (decision 16: "flagged in the save"): a boolean `lesson`, true when the Wheel's lesson has been won (a new player's intro sets it with `intro`; an old save has it false, so it is owed once), which is a `StationProgress.VERSION` bump (25) and the golden saves, and so needed the owner's approval (repo rule 7), given on 23 December: P13b below. The host is P13c; P13d adds the prompts to the Wheel stage and the register rows (sounds and art).

**Not seen:** nothing here has run in the engine or been played by a person. The fit is the bots'.

## P13b: the save's lesson flag (STATION-381)

The save field the one-time lesson needs (decision 16: "flagged in the save"), **approved by the owner on 23 December** (repo rule 7). Nothing in the game reads it yet: the host (P13c) and the screens (P13d) are next.

- **`Profile.lesson`**, a boolean, false by default. `sanitize` reads only a `true` and only for a save that has `intro` (a record with the lesson won and no intro is repaired to false); a text, a number or a table is not a win. A save from before the field has it false, and **nothing is granted for the want of it** (the lesson pays nothing). `public` and `snapshot` carry it, so the client can read it when P13d needs it.
- **`StationProgress.VERSION` 24 to 25**, so an older server never loads a save with the flag and strips it (`tooNew`). The content list (`contentIds`) is unchanged: it holds ids a save names, and a flag is not one, so only the version number moves in that spec. `SAVE_SET` is not touched. The two golden saves (VERSION 11 and 21) still load, are read as owed the lesson, and are written back as 25.
- **`StationIntro.lessonOwed(p)`**: the save has the intro and its tour done and has not won the lesson. A save mid-tutorial is not owed yet. **The card intro's `finish` does not set the flag**, so a player who played the card intro before the flip is owed the lesson once.
- **`StationIntro.finishLesson(p)`**: for a new player the lesson is the intro's battle, so it does what `finish` does (the 300 coins, the nine starter cards, the tour begins) and sets the flag; for a player who has the intro it sets the flag and gives nothing; with the flag already set it is refused `lesson_done` and changes nothing, so a replay pays nothing.

**Open for the owner:** the lesson pays an old player nothing, as the replay pays nothing. A small gift for finishing it (coins, a reel card) is a payout and so his to say.

**Not done:** the host and the request (P13c), the screens and the register rows (P13d). **Not seen:** nothing here has run in the engine; a server that reads or writes the field is not changed in this PR (the save store passes any field `sanitize` returns through).

## P13c: the lesson's host and the intro's request (STATION-382)

The server half of the lesson. **No screen yet** (P13d), so only an admin can reach it, by a request a person cannot press: nothing a player sees changes, and the card intro stays what the intro's request starts until the flip.

- **`Rumble.wheelLesson`** stands the Professor's four on the Wheel stage as a level is stood (`WheelLesson.level`: plain, no reel cards), with its own judge, the turn clock and a `Campaign` of kind "lesson". It reads and writes no run (`remember` only writes a campaign's own), takes no cards and has no next level (`wheelNext` refuses it "over").
- **The fight ends on `WheelLesson.verdict`** (a win, no round cap, never a loss) and `WheelMode.outcome("lesson", ...)` makes the win its own outcome (`kind` "lesson", no stars, no list, no run); a lesson cannot be lost, so a loss makes none. The answer's `done` carries `note = { lesson = true, saved, intro }`.
- **Where the win is saved: `wheelStep`'s "lesson" branch**, and nowhere else. Only once `StationConfig.WHEEL_OPEN` (before it only an admin reaches the lesson, as a test, and **nothing is saved**, so the owed flag cannot be spent by a test); and only if the save has not won it (a replay saves nothing). It saves through `StationIntro.finishLesson`: a new player's intro (300 coins, nine starter cards, the tour begins, the Professor's four met) and the flag; an owed player's flag alone. It pays through nothing else (no bank, settle, claim or reel card). A new player's win logs the funnel's "intro battle won" as the card intro's does.
- **The intro's request chooses by the flag.** `intro("fight")` starts the card battle as before while `WHEEL_OPEN` is false and the Wheel lesson (`introWheel`) once it is true, for a new player, for one who is owed the lesson and for a replay alike. Its gates are the card intro's (`in_run`, `busy`, `intro_done` mid-tutorial) and `in_battle` while a level of the Wheel campaign is on (the lesson would drop its run). A battle that cannot start for 30 seconds still counts as won for a new player (`passOver`), by `finishLesson` once the Wheel is open.
- **One new request, `wheel_lesson`** (rule 8: remote contract), no argument, admin only, which starts the lesson through `introWheel`. The intro request's own arguments are unchanged. A test play before the flip saves nothing; after the flip an admin's win counts like anyone's.
- **`finishLesson` also meets the borrowed legends** (as the card intro's win does), so the server's branch has nothing but the call.
- **The client's mirror has no cap for the lesson either** (`WheelRound` stopped a fight past `ROUND_CAP` rounds, 12, which the lesson's server does not: a player who lands almost nothing would have been left waiting on a judge that was still asking). It now skips the cap when the sheet says `lesson`. This is the one client line in this PR.
- **`lessonOwed` asks `step`** (the server's own word for finished: no step left), not `tour == 0`, so a tour past the last step counts as finished.
- **Specs:** `WheelMode.outcome` for the lesson (a win, no loss, no next); the lesson played whole through the real judge, QTE by QTE, with the person's mirror equal after every input and nobody down, also with the Legion at x80; source-text pins (the host's lines, the verdict line, the branch's whole gate and what it does not touch, the intro request's choice, the admin request, the place's list). The server cannot run in Lune.

**What an idle lesson does.** The stage is a preview, not a card battle, so the idle sweep does not spare it as it spares the card intro: the turn clock (180 s of waiting for an input) or the sweep (300 s) closes it and the player stands at the portal with the lesson's progress lost; the intro's request starts it again. Closing it is better than leaving a new player on a stage nobody is playing, but the screens (P13d) should say so. **After the win the stage stays up** (the card path's HUD sends the player home): P13d must send `rumble_leave` (and `home`) once the win is shown, or the stage blocks the ranch's swap, train and team actions until the sweep.

**Left as it is:** `introWheel` does not refuse while a card campaign battle is on (the card intro's replay did not either: the kept card run is dropped; once the Wheel is open the card campaign is retired); `wheel_lesson` has no tutorial gate (admin only); `saves.apply`'s result is not read (as the card intro's win did not).

**Not done (P13d):** the screens: the stage's header and result for kind "lesson" (a hand-made `wheel_lesson` would show the climb's words and a CLIMB AGAIN button), the prompts for the seven steps (`WheelLesson.step`), the hand-over to the tutorial after the win (the card path's "intro" message tells the HUD the battle is over; the lesson's `done.note.lesson` is what the screens will read), the prompt that offers the lesson to a player who is owed it, an admin button for it, and the register rows (sounds and art). A player who lands nothing takes 7 to 13 rounds or more with no cap (the turn clock closes an idle stage and the intro's request starts it again); whether the lesson should end sooner for them is the screens' and the owner's to see.

**Not seen:** nothing here has run in the engine; the server's branches are held by text and by the pure parts' specs.

## P13d: the lesson on the screen (STATION-383)

The client half of the lesson, behind the same switch: with `StationConfig.WHEEL_OPEN` false (today) a player sees nothing new, and the admin menu's Spawn tab gains one test button.

- **The stage** (`HudWheelStage`) for a campaign of kind `"lesson"`: the header (THE PROFESSOR'S LESSON), no PLAY ROUND button (the round starts itself, the lesson being the person's), a prompt box under the header, and a result that says LESSON WON, with no stars, no pay line and no next button, then hands over to the Professor (`Hud.lessonWon`).
- **The prompts.** `WheelRound` gains one optional hook, `asking(phase)`, called just before the person is asked for an input; the stage asks `WheelLesson.step(phase, taught)` and shows that step's words the first time its phase comes, keeping them up while the phase goes on (several taps on the reels) and putting up the next phase's, or none. The seven sentences are the stage's own (`LESSON_WORDS`, plain words with no key names, so they fit the gamepad pass of P14); a spec holds them to `WheelLesson.STEPS` (one for each, and no other). A bot's watched round passes no hook, so nothing shows on it.
- **The hand-over** (`HudIntro`). `Hud.lessonWon` is the card battle's `introWon` without the legends' fade (the stage is closed by `home`, which the server answers by closing it): the win's music and sound, 2.5 seconds, `home`, then the tutorial for a new player (`Hud.tour`) or a toast for a replay. It does nothing unless the intro started the lesson, so an admin's test (`wheel_lesson`) stays on the stage until LEAVE. `Hud.lessonClosed` is for a stage that closes before the win (LEAVE, the turn clock, the idle sweep): the Professor asks again from his last bubble, which the card path never needed (its battle has no LEAVE). `begin()` no longer sets `S.teach` once the Wheel is open: the card battle's teaching is HudRumble's and the lesson has none of it.
- **The owed lesson.** A player who finished the intro and tour on the card combat and has not won the lesson (`StationIntro.lessonOwed(S.profile)`) is offered it once a session once the Wheel is open: the Professor's last bubble with a line of its own, taken as a replay (so "Leave replay" backs out; the server's `intro("fight")` hands the owed player the flag alone on a win). The refusal is not remembered: a player who leaves the offer is asked again next session until the lesson is won. A toast thanks them when it is done.
- **Closing at the win.** The server judges the winning input, saves it and sends the answer while the client is still playing the last moves (about 3 seconds); a LEAVE then stops the round before it `finished`. The stage's close therefore counts a lesson with a `done` as won (`Hud.lessonWon`), and the Professor's `lessonClosed` re-reads the save (`Hud.intro`) so a win the server saved with the stage closed before it was told takes a new player on to the tutorial instead of back to a bubble the server refuses (`intro_done`). `begin()` sets `S.lesson` before the request, since the stage's message (and its close) come while the request is still answered, and gives it back if the request is refused.
- **One admin button**, "Wheel Lesson (the intro's)", for `wheel_lesson`.
- **The register rows: none.** The lesson uses the sounds and music the card intro's win uses (`claim`, `win`), already registered, and the art is the stage's placeholder models; no new outside asset comes in with it. If the owner picks lesson sounds or art later, each gets its row then.

**Specs:** source-text pins (the client cannot run in Lune): the words are one for each step; the hook is called before the input is asked and the stage shows a step only on the lesson; the result, the start, the admin button and the closing hand-over; the card teaching is skipped once the Wheel is open and the hand-over order (the lesson's flag cleared before `home`, so the closing stage does not ask again); the offer's whole condition. One older pin (the admin tests' list) now reads the list entry by entry.

**Left as it is:** a refused or timed-out input ends the round with no retry (the stage says the lesson stopped; LEAVE and the Professor starts it again); "Leave replay" (150 px, in the HUD below the stage) shows a sliver beside the stage's LEAVE (120 px) during a replayed or owed lesson; the stage's header is overwritten by the fight's own name (the same words) once the round begins; the owed offer waits for no menu, fishing or hatch scene to be on (a later save message asks again), but not for a dig or other scenes that set no flag.

**Left open for the Studio pass (P15 is owed it):** whether the prompt box (520 by 64) fits the longest sentence on a phone's width and does not cover the reels; the lesson's length for a person (the health is bots' numbers); the special step is not always taught (it needs a charged bar, found in about two lessons of three); the ask for a player owed the lesson comes with the loading cover and the welcome-back card, which may stack; the Professor's last bubble shows his castle shot for the owed offer.

**Not seen:** nothing here has run in the engine or Studio.

## P14a: the Wheel on a gamepad (STATION-384)

The first third of P14 (decision 18: "before the switch is flipped: gamepad play, a QTE assist setting and a reduce-flashing-and-shake setting"). It needs no save change: the assist and the reduce-flashing settings are P14b and P14c below, which do.

**What a pad could already do:** the reels (A stops a reel and locks in, X and Y redraw the move and the card, B spins instead of using a special) and a QTE (A taps and releases, the D-pad is the arrows). **What it could not:** choose a card on the order board, move it, or choose a target (only the first), and press the stage's own buttons (PLAY ROUND, the button after a level, LEAVE), which a pad reaches only through the engine's GUI selection.

- **The deck's key table** (`WheelPlay`'s `KEY_ACTION`, still the one place keys are bound) gains `DPadLeft` and `DPadRight` ("left" and "right", as the arrows) and the bumpers `ButtonL1` and `ButtonR1` ("prev" and "next"). In a QTE the D-pad is still the arrows' directions (the QTE branch of `onKey` is first), so nothing there moves.
- **The order board:** L1 and R1 (or the D-pad with nothing chosen) walk the choice from card to card, round the ends; with a card chosen the D-pad moves it, as the arrows did; A confirms and X resets, as before. **The aim:** the D-pad or the bumpers walk a highlighted ring (thicker, white, a little fuller), and A takes the highlighted one, which starts on the first as A always took it. The keyboard's arrows walk it too. The walking is `WheelShow.cycle` (pure, round the ends, nothing chosen going on picks the first and going back the last), under spec.
- **The words** on those two screens say the pad's keys when `UserInputService.PreferredInput` is the gamepad (the best-practice call for prompts), and the old words otherwise.
- **The stage:** A starts the round or takes the button on offer after it (NEXT LEVEL, PLAY AGAIN, a new climb) and Select leaves, as the Professor's bubbles do; a hint in the top right says so for a pad. The deck's binding sinks A and the rest during a round, and the handler holds A to `not processed` and to 0.6 seconds after the button came up (a mashed A at the end of a QTE must not skip the verdict). Select is not held to `processed` (the deck does not bind it, and it must always get a player out). **LEAVE, the button and Select alike, now asks once** for a campaign level that is still on and for the intro's lesson (it reads SURE? and the next press leaves, with a toast saying what is lost), as the card battle's LEAVE does (QA sweep, PLAY-42): the Wheel had no confirm, so a stray Select or click would have sent a run back to level 1. A result on the screen (the run is kept between levels), a bounty, a climb and an admin's preview leave at once, as in the card path. The four stage buttons are not `Selectable`, so the engine's own pad selection cannot fire one as well as A (or instead of it), and `HudIntro`'s Select ("Leave replay") yields to the stage while the Wheel's lesson is on, so one press is not two.
- **The aim's highlight walks the rings that can be seen** (a target whose model has no `Hit`, or whose ring is off to the side, has none), so A never takes a target the player cannot see.
- **Not here:** the move to the Input Action System (the best-practices page asks for it for new gameplay input and says `ContextActionService` is being sunset). It needs the owner's place setting (`Workspace.PlayerScriptsUseInputActionSystem`, which a script cannot set) and a Studio pass with a pad, so the binding stays where it is, in one function, for that pass to move; nothing here makes the move harder. The QTE's directions by thumbstick (only the D-pad now), the reel's hints by device, and a full-screen swipe zone for the QTE on a phone (P14d with the phone test, which decision 12 makes the owner's gate).

**Specs:** `WheelShow.cycle`; source-text pins (the client cannot run in Lune): every action name the views wait for is one the key table makes (a drift guard), the pad's keys are in the table, the plan view's walking and highlight, and the stage's handler (`processed`, Select, A) and its hint.

**P14b and P14c need the owner** (rule 7: a save change): the QTE assist and the reduce-flashing-and-shake settings are the player's choices and have to be kept, which today means two booleans in the save beside `sound` (the volumes are kept there: decision 0122) and `StationProgress.VERSION` 26. The assist also changes what the server judges (wider windows), so the judge has to read it from the save, never from the client. Proposed: the assist widens every QTE window by half again (`wm` x 1.5; the speed stat already widens them, `WheelQte` takes `wm`), pays and counts exactly as without it (an accessibility choice is not a penalty), and the reduce-flashing setting turns off the camera shake, the screen flashes and the pulsing of the Wheel stage (nothing in the rules changes). Neither is built until the owner says.

**Not seen:** nothing here has run in the engine or with a pad.

## P14b-1: the QTE assist as a rules option (STATION-385)

The part of the assist that needs no save: the rules' own option, carried to the judge and the client's mirror. **Nothing sets it yet** (no save field, no setting, no host), so no player sees a change; it is built first because it is where the judge's half of the feature has to be right, and the save half (the owner's yes, rule 7) is then one field and one line.

- **`WheelDuelRules.Options.assist`** (a boolean, default false, anything else refused as `options`, kept as `run.assist`). With it, every QTE window of the person's is **`K.qte.ASSIST_WM` (1.5) times wider**: a play's QTE (after the floor, so a window the floor holds is widened from the floor: 0.42 becomes 0.63) and the parry. Nothing else changes (the count, the kind, the slowness, the foes' own windows, the reels, the pay); the same inputs give the same run up to the first window judged. The constant is half again as the proposal in P14a says, a number for the owner to change in one place.
- **Carried** the way `lesson` is: `WheelShow.Sizing`/`Sheet` and `WheelShow.options` (so the judge and the client's mirror are the same run: both read `run.qte.wm`, which the rules make), and `WheelRun.sheet` from the level's `opts`. **Where the host sets it:** the one place a level's `opts` meet the judge and the sheet (`judgeOf` and `sheetOf` in `Rumble`), from the save's setting, on every kind of level (a campaign level, a bounty, a climb, the lesson), never from anything the client sends.
- **Specs:** off by default and refused unless a boolean; the first QTE's `wm` is 1.5 times the plain run's and nothing else of it differs (six seeds); the floor first; the parry's; `WheelShow.options` and `WheelRun.sheet` carry it (and nothing when it is not given); the judge's run and the mirror are both assisted from the same options and agree to the end of whole fights played QTE by QTE with noisy presses.

**Still waiting for the owner:** the save's `assist` and `calm` (VERSION 26) and the Sound panel's two switches; the host line; P14c's use of `calm`. Whether assist should leave a mark (a tower or bounty result that says it was assisted) is not proposed: the proposal is that it pays and counts the same.

**Not seen:** nothing here has run in the engine.

## Not decided here

Breach stays as it is. The conversion table of old cards is for P11. The weekly tower's pay and the bounty's twists are P12a's defaults above, open to the owner. Any change to the monetisation (none is planned) needs its own record.

## P14c: the Wheel's stage is calm when asked (STATION-388)

What the save's `calm` (STATION-386, approved by the owner on 23 December) does. Nothing in the rules reads it and no save or request changes: only what is drawn.

- **`WheelShow.calm(profile, reduced)`** (pure): true for the player's own setting or the system's reduced-motion setting (which the stage's camera already honoured). `HudWheelStage` sets the stage's calm from it as a stage opens (`WheelStage.setCalm`, from `S.profile`; the setting cannot change while a stage is up, the Sound panel being hidden then); every effect asks `WheelStage.calm()`.
- **Off with it:** the camera's slow sway (`WheelStage.step`) and the bob of the arrow over the aim's rings (`WheelPlanView`, 5 pixels at 8 radians a second).
- **What the stage has today is little of what the setting is for.** There is no camera shake, no screen flash and no pulsing light on the Wheel stage in this build: the art and the effects are placeholders (the visual overhaul comes later). So `calm` removes the sway and the bob now, and the setting is the rule every effect of the overhaul has to follow: a spec counts each Wheel client file's time-driven marks (a sine of the clock, a tween, a started tween, a per-frame connection) and fails when one is added, which says to read `WheelStage.calm()` in the new effect and change the count.
- **Not changed:** the camera still sweeps to a new shot (a cut instead is one line in `WheelStage.home`: the owner's to say), a model's lunge and the floating words (movement, not shaking or flashing), the QTE's needle and rings (the game itself) and the reels' spin.

**Not seen:** nothing here has run in the engine.

## P14b-2: the access settings in the save (STATION-386)

**Approved by the owner on 23 December** (repo rule 7): two booleans in the save beside `sound`, `StationProgress.VERSION` 26, and the assist paying and counting exactly as without it. This is the save half of the QTE assist and the reduce-flashing setting; what each does is P14b-3 and P14c.

- **The save.** `Profile.assist` and `Profile.calm`, both booleans, off in a new save, read by `sanitize` as on only for a true (a text, a number or a table is off, a save from before them has neither: nothing is granted for the want of them). `StationProgress.VERSION` goes 25 to 26 so that an older server never loads and strips a newer save; the content list is unchanged (its length and checksum are as they were). `SAVE_SET` is not touched. Both golden saves (VERSION 11 and 21) load with both off and are written back as 26.
- **One new request, `access`** (rule 8: remote contract): two booleans, `assist` then `calm`, set together by `StationProgress.setAccess` through the save's `apply` like `sound` is. Anything the payload check lets through that is not a true is off. It touches nothing else of the save: not the sound, not the coins.
- **The two switches** are on the Sound panel (the Go to… panel's Sound button; a phone's More opens it): "Wide QTE timing" and "Calm Wheel", each a button that says ON or off and saves at once, as the volumes do (the profile on the client is changed straight away, before the save answers). The panel's list scrolls now, as the Visit panel's does: a desk's panel is taller (376) and a phone's keeps its 268, with the two switches below the fold of the volumes.
- **Nothing reads them yet.** The judge's half (the host sets `assist` on every level it stands from the save, never from the client; WheelDuelRules' `assist` option is STATION-385's) is P14b-3, which has to wait for that PR to merge (no stacked PRs): it reads the save's `assist` once, when a level is stood, so a switch flipped mid-level does not change the windows of that level (the request has no battle guard, as `sound` has none); the stage's use of `calm` is P14c.

**Not done and not seen:** the switches are not for a gamepad (the Sound panel is not on the pad's way); nothing here has run in the engine, so the panel's fit on a phone (a scrolling list of six rows in 268 pixels) is unseen; the words ("Wide QTE timing", "Calm Wheel") are the first draft.

## P14b-3: the host reads the assist (STATION-387)

The judge's half of the QTE assist, which makes the setting count. No save change and no new request: it reads what STATION-385 (the rules' `assist` option) and STATION-386 (the save's `assist`) built.

- **`WheelRun.assisted(level, assist)`** (pure): with a true it sets `level.opts.assist`, which the judge (`WheelJudge.new(..., lv.opts)`) and the client's sheet (`WheelRun.sheet`, and so the client's mirror through `WheelShow.options`) both carry, so the two are one run. Anything but a true leaves the level as it was. Every level's `opts` is a table made for it (`WheelCampaign.options`, `WheelLesson.options`), so setting it in place cannot reach another person's level (a spec makes two levels and checks).
- **The host sets it on every level it stands, from the save:** `levelOf` (a campaign level, the first and each `wheelNext` after it), `wheelMode` (a bounty and a climb: `p` is the sanitized save) and `wheelLesson` (the intro's lesson). `Rumble.wheelCampaign`, `wheelNext` and `wheelLesson` take a trailing `assist`; the server passes `copy.assist` of the sanitized save in the first two and reads the save in `introWheel`. **Nothing comes from the client:** no Wheel request takes an argument for it (pinned).
- **Once per level.** The setting is read when a level is stood and kept in that level's sizing, so a switch flipped during a level (the `access` request has no battle guard, as `sound` has none) changes the next level and not the one being fought. A kept run stores no setting: its level is made again from the save.
- **Pays the same, with one effect the owner may want to rule on.** Nothing of what is paid, counted or starred *reads* `assist`: it makes a window wider and nothing else (STATION-385). But the third star is the share of QTE beats landed reaching the region's `THIRD` (0.6 to 0.85, `WheelCampaign.stars`), and wider windows raise that share, so with the assist a third star (and the clears that need stars, and the coins the stars pay) is easier to reach. That is what an assist is for and nothing was changed for it; capping a assisted fight's stars at two, or scaling the share asked, is the owner's to say.
- **The admin's stage preview stays plain** (`Rumble.wheel`: no level and no save), as it is not a person's fight; a test of the assist is a campaign level or the lesson.

**Not seen:** nothing here has run in the engine; the width itself (half again) is unplayed.

## P14d: a swipe anywhere on a touch screen (STATION-389)

The phone's swipe zone (the plan's P14d, and P5b's "a full-screen swipe zone for block and chain on a phone"). The QTE's box has always taken a tap and a swipe, but only inside its box (up to nine tenths of the width and half the height of the screen); a thumb had to find it. No save change, no new request, no rules change: the same presses reach the same judge.

- **`WheelShow.swipe(dx, dy, min)`** (pure) is the direction rule the box had inline, now one function under spec: the bigger axis wins, a tie goes to the vertical, a move of `min` pixels or fewer on both axes is a tap (nil).
- **`WheelQteView.bind(area, input)`** is what the box did with a touch or a click (a tap on the way down, a release on the way up, a swipe as a direction), now shared: the box uses it and so does the zone.
- **The zone** (`WheelPlay`): a transparent button over the whole screen at `ZIndex` -5, so every button and the box lie over it and take their own touches first, shown only while a QTE or a parry is up and only on a touch screen (`Style.touch()`). It is not `Selectable` (a pad does not walk to it). **A tap anywhere on the screen outside the box and the buttons is now a QTE tap** (the tap patterns, the holds and the releases), not only a tap in the box: that is the point of it, and a stray touch off the box counts as a press in the QTE as one inside it does.
- **Not here:** a desk's mouse and a pad are unchanged (the zone is touch only); the box's size and place are unchanged.

**Not seen:** this was written for a phone and not played on one, which is the owner's test (the plan's gate): whether a swipe anywhere is read the way a swipe in the box was, whether a thumb that rests on the screen between QTEs presses by mistake (the zone is shown only while a QTE is up), and whether the 26-pixel distance suits a thumb. Nothing here has run in the engine.

## P15a: the War Map starts the Wheel's region once the Wheel is open (STATION-390)

Found by a read-only trace of the campaign's flows from the player's click (two reviewers, 23 December): **nothing a non-admin can press started the Wheel's campaign.** The War Map's region panel ("Start Region n" and "Resume level k") always sent `rumble_campaign`, the card combat; only the bounty and tower cards had been switched (P12d), and `wheel_campaign` was reachable only from the admin's Spawn tab. Flipping `WHEEL_OPEN` as it stood would have sent every player to the card combat after the Wheel's lesson. This is the part of the flip that can be built and checked before it, behind the flag: with `WHEEL_OPEN` false nothing a player sees changes.

- **The launch button** sends `wheel_campaign` (the region only) when `WHEEL_OPEN`, `rumble_campaign` (the region and the items) as before. The Wheel has no items (decision 9 and the P11 note), so the two-item picker is not shown. The panel's words say Wheel Duel instead of Rumble Turns.
- **"Resume" is "Start" on the Wheel.** The Wheel's kept run lives in the server's memory (an hour, `Rumble.kept`), not in the save, so the panel cannot know it; it says Start, and the server resumes the run kept for the region (the stage's header says so). Saving the run (a `wrun` field) is the owner's to ask for and would give the panel its Resume.
- **The tutorial's map step.** `wheel_campaign` let the tutorial's "map" step through but never ended it, as `campaignStart` does after a card start (`StationIntro.advance`, the intro's analytics reason and the funnel's battle step). A new player who pressed the Wheel's start would have kept the tutorial overlay and never been counted. It does both now, once the stage has started.

**Not done (the flip's, P15b):** `WHEEL_OPEN` true; the old cards read through the conversion table (the owner's approval); the card campaign's start refused once the Wheel is open (`rumble_campaign` has no check on it, so an old client could still start it until P16 deletes it).

**Not seen:** nothing here has run in the engine; the launch panel's look with the items gone is unseen.

## P15b: the old cards are worn on the Wheel, and the card combat starts no more once it is open (STATION-391)

**The owner approved the conversion table on 23 December** (a1 hunter, a2 opener, a3 amp3, d1 steady, d2 slow, d3 net, u1 cheer, u2 pass, u3 ppay, sweep half, double dbl, drain vulture; `ReelCards.CONVERT`, unchanged), and the flip's two other parts: the old cards read through it without changing any save, and the card campaign's start refused once the Wheel is open. This PR is both, behind the flag; the flip itself (P15c) is one line and its own change.

- **A view, never a save.** `ReelCards.owned(reels, cards)` is what a person wears from: the reel cards they hold (`Profile.reels`) and what their old cards (`Profile.cards`) are worth through the table, added per card and kept at 99. The old cards stay where they are (the card combat reads them until P16 deletes it, so zeroing them early would empty every deck, as decided in P11a). The save, its VERSION and its golden saves do not change.
- **Where it is read.** The server builds it from the sanitized save at the four starts of a Wheel level: a region (`wheel_campaign`), the next level (`wheel_next`, so a card a boss just paid, or a bounty's prize card, is worn at once), a bounty and a tower (on the copy `wheelAside` hands the host, which the host only reads). No request takes it from the client. The admin's stage preview and lesson stay plain, as before. It applies to an admin's tests before the flip as well, so what they see is what players will.
- **What a person wears.** A new save's three starter cards (a1, d1, u1, three each) are worth three hunters, three steadies and three cheers, and the fit hands the best card first (`ORDER`: hunter before steady before cheer), so a new player's first three animals each wear a hunter after the lesson and a fourth animal a steady (a spec holds it; a hunter is a tier-2 chest card, so these are not the weakest the chest gives); a veteran's old hand is worn best card first (amp3, dbl, half, ...), one card an animal, and the surplus does nothing (the draft's defaults for the owner's P11 questions 1, 2, 3 and 5 stand: counts of copies, one slot an animal appended, no moves, no use for a surplus; question 7: a bounty keeps paying an old-kind card, which this view converts; question 6: no `wrun` was approved, so the kept run is still server memory). How much a card moves the clear rate is P11d's measurement (a ceiling of the best four cards on every animal moved a boss clear by about a point); a hunter's pull is not measured alone.
- **The card combat's start is refused.** `campaignStart` is the one way into the card campaign, bounty and tower (their three requests and `rumble_again`); once `WHEEL_OPEN` it refuses everyone with `"wheel"`, the admin too, and the client says "The campaign has moved to the Wheel: open the War Map again" (an old client, or one a publish found mid-battle). The intro's card battle is already chosen by the flag (P13c) and the admin's `rumble_start` test battle stays, so an admin can still try the old combat until P16. A spec counts the card combat's starts in the server (three) so a new one has to come through the gate.

**Not done:** the flip (P15c: `WHEEL_OPEN` true, pinned); P16's deletions; the Studio pass.

**Not seen:** none of it has run in the engine. A new player's three converted starter cards on the first fights are a design consequence of the approved table, not a measured one.

## P17a: the three later QTEs, pure (STATION-393)

Decision 11 shipped nine of the prototype's twelve QTEs and left three for after the flip: the bouncing-orb combo, break free and the pattern-memory QTE. The prototype names them `combo`, `breakfree` and `simon`; in it each class has four QTEs, so the attack bag gets `combo` (strike, charge, combo, flurry) and the defence bag `breakfree` and `simon` (block, chain, breakfree, simon). A QTE is chosen by the animal's class and a shuffled bag, never by the move. This PR builds the three in `WheelQte` as the other nine are: a small state machine on the same fixed clock, seeded, judged by the same replay, no new press code. **Nothing deals them and nothing draws them yet**: they are in `WheelQte.LATER`, not in `WheelQte.KINDS` (which the admin QTE Lab and the class bags read), so no fight and no screen changes. P17b draws them and P17c deals them.

- **combo** (attack): an orb lands on `n` pads one after another, the first after 0.62 s, then 0.40 s apart and 0.60 s on every third hop (times `sl`). A tap within `w` = 0.115 s x `wm` of a landing hits; a tap up to 0.35 s before it that is outside `w` is EARLY and uses the landing; a tap earlier than that is ignored (no miss); a landing nobody tapped by `w` after it is LATE. `w` is never under `MIN_HALF` (0.09 s), the owner's floor for phone lag (the prototype's narrowest was 0.048 s).
- **breakfree** (defence): the left-right mash, the way flurry's tap mash fills a gauge. The two sides are the press codes `L` and `R` (the existing arrows: no new code, so the judge, the wire and the 160-press log take it as it is). `need` = 8 x (1 + 0.3 (S - 1)) / `wm`^0.3 rounded, at least 4 (S = n / 3, at least 1), in `D` = 1.7 x `sl` x (1 + 0.35 (S - 1)) seconds; the same side twice stumbles (0.6 of a tap lost, never under none); the gauge's tiers are the beats (`floor(fill x n)` hit); no first tap in 1.3 s is STUCK, and running out is SLOW. Only the tap count and order matter, not their timing, apart from the two cut-offs.
- **simon** (defence): a pattern of up to three arrows plays (`step` = 0.30 s x sqrt(`wm`) x `sl` each, so a narrower window plays it faster), then the person presses them back in order, each answered step a beat; a longer QTE is more waves (n 4 is 3 and 1, n 7 is 3, 3 and 1). A wrong arrow is a miss that uses the step, with no second try; a step not answered in 1.15 s is LATE; input while the pattern plays is ignored. The patterns come from the run's seed (the prototype used an unseeded random), so the server's replay and the client's mirror see the same ones.
- **Counts.** All three have a base of 3 beats (`BASE_N`, kept equal in `WheelDuelRules`, which a spec holds), so a move's own inputs never matter for them, and a QTE of them is 3 beats plus the card's QTE value, at most 9 (the prototype reached 7).

**Differences from the prototype, on purpose:** the seeded patterns (above); the `MIN_HALF` floor on combo's window; the replay's fixed 1/120 s clock in place of the frame step (the prototype's tap judged against the last frame's time, which a fixed clock does not do); Space and Enter on break free are the screen's to map (the prototype made them always the right side, so they stumbled every second press).

**What P17b and P17c must do.** P17b: draw each (the QTE view draws only known kinds, and anything else would fall through to the dial), map a tap's side to `L` and `R` for break free (the left and right half of the box and of the full-screen swipe zone, and the arrow keys) and the four pads to the four arrows for simon, and show the Lab's three. P17c: move the three from `LATER` into `KINDS` and the bags, which changes every seeded fight's QTE draws (the bag is shuffled with the run's own Rng), the judge's and the bots' specs that play every kind, and the clear-rate numbers (a bot measurement, as P11d did). It stays a draft until the Studio pass.

**Not seen:** nothing here has run in the engine or on a screen; the specs are the pure rules, a perfect-play bot for each (every size, window width and slowness), no input at all, the flood scripts, and the replay of the sent inputs to the same result.
