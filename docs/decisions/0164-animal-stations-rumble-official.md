# 0164: Rumble Turns, the official version: team order, attack + item + card, ten ranks, a meter that falls

Date: 2026-12-06. Status: proposed (built for SHANNON's checkpoint; every number is a draft). Tasks: STATION-261 (rules
and server), STATION-262 (the score meter), STATION-263 (the menu pieces and art) and STATION-264 (HudRumble: flow,
camera, the target picker's fix).

## Context

SHANNON (2026-12-06), after playing the play-by-play build of decision 0163:

- "ok no more grey box, we're making the official version. ok can we do the menus to be much more like the command
  menu playbyplay concepts? and make the bar like a down to up bar that fills slowly and changes colour and burns
  brighter with each rank of score, dont stick to the ZZZ example exactly, do what seems right and holds true to those
  number rating systems"
- "oh and zoom out from the animals slightly and give them enough space between each other"
- "also the menu should flow, so each option should take you to the next very plainly, attack item card one after the
  other, also make it so animals attack in the order that they are in the team so you cant choose who goes first"
- "also the choosing what enemy to hit doesnt reliably swap between their models"
- "also get rid of the enemy team thing in the top for now as its just clutter"
- Answers: an animal may attack AND use an item AND carry a card in one turn ("Yes, all three"); the rank ladder is
  D C B A S SS SSS Z ZZ ZZZ.

"Those number rating systems" are style ranks as in action games: they climb on a clean run and fall on mistakes.

## Facts (the code at e4483c2d)

- The player chose who acts first (the menu's "who" step); `check` took the acts in any order.
- An act was a move, an item (`kind = "item"`, no presses: the item took the animal's turn) or Guard. The plan string's
  act letter was `m`, `i` or `g`. The War Horn counted only on an `item` act.
- The meter had eight ranks (D C B A S SSS Z ZZZ), only ever rose, and gained cards 15/25/35, Perfect press 2, combo 10
  a card, KO 4, Perfect dodge 3. Decision 0163's simulation: a good presser who banks reaches S on turn 2 and ZZZ on
  turn 6.
- An item event showed on its ally with the health at the end of the whole turn (a later Mend or Drain was shown early)
  and took only the 0.15 s lead-in.
- The models stood 10 studs apart across the field (the team) and 13 (the Legion), whatever their size; the Legion's
  second file stood straight behind its first, so from the camera behind the team its foes hid behind the front ones.
  The boss (1.8 times the ogre commander, 24 studs wide) overlapped its neighbours.

## Decision

**Order.** Every standing animal acts in team order: 1, 2, 3, then the Titan (`StationProgress.fighters` puts the
Titan last). There is no "who goes first" step. `check` refuses a plan whose acts are not in ascending unit order
(`"order"`); a fallen animal is simply left out.

**An act** is an attack (`kind = "move"` with `move` and `target`) or Guard (`kind = "guard"`), plus an optional item
(`item`: a slot; `ally` when the item needs one) and an optional card (`card`). Kind `"item"` is gone.

- In the turn an animal's item takes effect first (no presses), then its move's presses (or its Guard). The server
  shows the item on its ally, holds 0.5 s, then plays the move.
- **Cards are finishers** (SHANNON, 2026-12-06: "dont worry about that left to right rule as well, just make it as good
  as you can"): every power card fires after all the moves, in team order, each needing the chain built so far (the
  whole team's move presses, then the presses of the cards fired before it). A card is no longer wasted just because its
  animal goes first. Move cards (Sweep, Double, Drain) still ride on their move; combos still come after all the cards;
  RUMBLE! still comes first.
- **A finisher with no foe left is kept** (the lead's call, 2026-12-06): when the moves have felled the whole wave
  before a card comes up, the card stays in the hand and its stamina comes back (capped at the cap). It gets no card
  fill and joins no combo, but its presses still count toward the chain and the meter (the play-by-play says it went
  back to the hand). Without this, cards as finishers would often be spent on an empty field.
- The War Horn on any act lowers every card's need this turn by 2; the Smoke Gourd still widens the Legion's dodges
  this turn.
- Cards: an Attack card and every move card need a move (not Guard); Defence and Utility cards may ride on Guard; the
  Titan takes no card but may use an item. Each item slot is still used at most `left` times a level.

**The contract** (rule 8). The router's actions and arguments and the grades string are unchanged.

| where | change |
|---|---|
| plan string | an act is `m` or `g`; `i` is refused (`decode` returns nil, the router answers `payload`); `s<slot>` and `a<ally>` ride on `m` and `g` acts: `1mw4t2s2c5;2gs1a3;3mw1t1` |
| `check` | new reason `order`; an item alone is `kind` |
| `item` event | comes straight before its animal's `move` or `guard` event; new field `hp`, its ally's health once healed or revived |
| the battle's `rumble` | ten ranks; it can fall, and it is no longer a whole number |
| server timing | an item takes 0.65 s (the 0.15 s lead-in and a 0.5 s beat): the client's `TAKES.item` |

**Ranks** (`RANKS`, `TOP`):

| rank | D | C | B | A | S | SS | SSS | Z | ZZ | ZZZ |
|---|---|---|---|---|---|---|---|---|---|---|
| at | 0 | 25 | 50 | 75 | 100 | 125 | 150 | 200 | 250 | 300 (`TOP`) |
| RUMBLE! | - | - | - | - | x1 | x1.3 | x1.6 | x2.2 | x2.6 | x3 + the standing Titan's ★★★ |

RUMBLE! still needs S, fires at the rank armed and spends the whole meter.

**The meter rises on good play and falls on mistakes** (`FILL`, `LOSE`, `fill`, `lose`):

- Gains: a fired card 10/16/22 by its stars, a Perfect press 2, a Great press 1 (new), a combo 6 a card, a KO 2, a
  Perfect dodge 3.
- Past S it fills slower: each gain counts S / the meter (two thirds at SSS, half at Z, 0.4 at ZZ).
- A Miss press takes 7% of the meter off; a hit let through in the dodges 12% (a Good dodge, half the hit, 6%), on
  Guard too. The meter can fall a rank. RUMBLE!'s own mash press is not counted (it spends the meter anyway).

**The look** (STATION-262 to 267, display only). SHANNON, 2026-12-07: "i want a general menu that youre going to start
and end each turn on, this menu is going to include your team and their current stamina and chosen attacks and attached
items and such with the little menu bar down the side like in the lion choose a move it attack and items and guard and
cards asw well as your projected chain as a breakdown of each QTE and the predicted score and damage youll get, when
choosing attack it will move you to a new menu that houses the 2x2 block with the information about the attack, this is
where youll flip left and right to choose your animals and their attacks". So planning has a HOME screen and three
submenus:
- HOME, where every turn starts and GO is pressed: YOUR CHAIN top left (one row per press segment in play order, its
  press boxes with their kind icons, a card's need and whether it fires, and each row's forecast score and damage or
  healing; the footer's PREDICTED score in the next rank's colour, never its name, and the total damage and healing);
  YOUR TEAM bottom left (the team's one stamina pool, and per animal its health, attack and target, item and ally, and
  card with its stamina; the selected animal ringed in gold); the command panel bottom right, its side bar of ATTACK,
  ITEMS, GUARD and CARDS down its left side as in the play-by-play board "Tap the Lion, then a move", ‹ name › and the
  GO cluster (the GO coin once every standing animal has an attack or Guard, the presses and time, the combo chips,
  CHANGE PLAN).
- ATTACK opens the attack menu: the 2x2 block of the selected animal's moves (name, weight as press boxes, press kind,
  what it hits, its damage or healing), the foe picker inside the box for a one-foe move, ‹ › to flip between animals
  in the menu, BACK (DONE once every animal is planned) to HOME. ITEMS and CARDS open the same box with the item tiles
  and NO ITEM (and the ally picker), or the card fan with NO CARD and SELL A CARD (sell mode, UNSELL). GUARD toggles
  Guard on the selected animal.
- The forecast is `RumbleRules.forecast` (a resolve of a copy of the battle with every press Perfect: rows of score,
  damage, healing and KOs per scoring event); `RumbleRules.best` is its gain.
The ForgeGUI art of `RumbleArt` and the 22 ForgeGUI icons `rumble_ic_*` dress it. No ENEMY TEAM panel (a foe's details
are on the foe picker). The score meter is a tapered tube down the right side, thinner at the bottom and wider at the top, its rank letter in
a badge at the very bottom (SHANNON, 2026-12-07: "it should have the letter at the very bottom of the bar and it should
fill bottom to top as it does now except make it thinner at the bottom and a bit wider at the top"); it gives a score
for each attack ("the escore tracking bar should give you a score for each attack"): while planning, each forecast
row's score stacks on the tube above the fill in its animal's colour with its "+n"; in the turn, "Maul +6" floats off it
as each attack lands. It never shows a rank above the one reached
(SHANNON, 2026-12-06: "with the rating bar it shouldnt tell you the highest score and when it reaches like S it should
do a cool little animation and stuff of it breaking through the limit each time it goes past S and SS and so on"): under
S it reads D, C, B, A and S in four equal steps with S at the top as if it were the limit; each climb past S, SS, SSS, Z,
ZZ and ZZZ breaks through the cap (cracks, shards, a flash, the new letter slammed into the badge), each break bigger than
the last; past S the tube stays full of the reached rank's colour and fire while a charge in the next rank's colour
rises to the next break under a locked "?" (`RumbleRules.stage`). The fire grows at every rank; the capsule and its
shatter reveals are gone. The camera zooms out by its field of
view (40 to 48, 22%), not by moving back (the home's eye stands over the field's watchtower); the models stand by their
widths (`Rumble.PAD` 6, `SLANT` 4, `FILE` 14, `STAGGER` 7, `GAP` 24, `AHEAD` 66) and stream whole
(`ModelStreamingMode.Atomic`), and the target picker's camera waits for a foe not yet streamed in and keeps the rest of
the Legion in a foe's close-up (two foes of a kind alone looked the same), so it follows every swap.

## Assumptions (draft numbers, change any at the checkpoint)

- The ten thresholds and powers above; S stays at 100 (`FULL`).
- The gains, the slower fill past S, and the losses (7% a Miss press, 12% a hit let through).
- The War Horn counting for the whole turn wherever it is blown.
- An item's 0.5 s beat.

## Hypothesis (a scratch simulation, not in the repo)

A Lune script played 300 seeded stage attempts a row with the test team (Lion, Rhino, Flamingo, Elephant Titan; War
Horn and Acacia Pods). The bot plays every animal's heaviest move on the weakest foe (Mend when a teammate is under 40%,
Pods by the first animal when one is under 30%, the Horn when it makes one more card fire), the biggest card each can pay
for that fires if nothing is missed, and picks the two biggest cards after each level. Pressers (Perfect / Great / Good /
Miss): clean 85/12/2.5/0.5 (dodges 75/20/4/1), good 60/28/8/4 (55/30/10/5), medium 45/30/17/8 (40/30/20/10), sloppy
25/30/27/18 (20/30/30/20). "Old" is the code at e4483c2d; "new" is this decision.

Banked (RUMBLE! never spent, 30 turns): the median turn each rank is first reached from the stage's start (p90), the
share that reached ZZZ, the mean rank at planning; then spent at S over the whole stage.

| presser | rules | S | SS | SSS | Z | ZZ | ZZZ | mean rank, turns 1-12 / 13-30 | stages cleared, RUMBLE!s a stage |
|---|---|---|---|---|---|---|---|---|---|
| clean | old | 2 (3) | 3 (3) | 3 (4) | 4 (4) | 5 (5) | 6 (6), 100% | Z / ZZZ | 100%, 13.8 |
| clean | new | 3 (3) | 3 (4) | 4 (4) | 6 (6) | 8 (9) | 12 (14), 100% | SSS / ZZZ | 100%, 12.2 |
| good | old | 3 (3) | 3 (4) | 4 (4) | 5 (6) | 6 (7) | 7 (8), 100% | SSS / ZZZ | 100%, 12.3 |
| good | new | 3 (4) | 4 (5) | 5 (6) | 9 (12) | 17 (-) | -, 22% | SS / Z | 100%, 10.8 |
| medium | old | 3 (4) | 4 (4) | 4 (5) | 6 (7) | 7 (8) | 8 (10), 100% | SSS / ZZZ | 100%, 11.4 |
| medium | new | 4 (5) | 5 (7) | 8 (11) | - | - | -, 0% | S / SS | 100%, 8.5 |
| sloppy | old | 4 (5) | 5 (7) | 6 (8) | 8 (10) | 10 (12) | 12 (14), 100% | SS / ZZZ | 83%, 9.3 |
| sloppy | new | 10 (30) | - | - | - | - | -, 0% | B / A | 73%, 1.9 |

What this suggests (to be checked in play):

- A good presser sees S on turn 3 to 4 and SS, SSS soon after; Z takes about three more levels' worth of turns, and ZZZ
  comes to a clean run in about 12 turns (one in five good runs gets there in 30). The old meter put everyone, even the
  sloppy presser, at ZZZ for good after turn 12.
- A sloppy presser hovers at B to A and rarely reaches S, so RUMBLE! becomes a reward for clean play: 1.9 RUMBLE!s a
  stage instead of 9.3, and the bot clears 73% of stages instead of 83%. The stage is harder for a sloppy player.
- Flat losses instead (a Miss 6 points, a hit 8; cards 8/14/20, no slower fill) were tried and dropped: they do not
  pull a meter back towards a middle, so a sloppy presser sank to D (mean 1.4) while a good one still reached ZZZ by
  turn 10.
- The knobs: lower losses (5% and 9%) put the sloppy presser at A to S (3.7 RUMBLE!s, 81% cleared) and the good one at
  ZZ; higher (10% and 15%) hold the sloppy one at B (0.5 RUMBLE!s, 68% cleared).

## Questions for SHANNON (the checkpoint)

1. **Team order:** 1, 2, 3, then the Titan, no choosing. Recommended: keep. If rejected: the "who goes first" step comes
   back (the rules then take any order again).
2. **All three in one act, the item first:** Recommended: keep. If rejected: an item takes the attack's place again.
3. **The War Horn counts for every card that turn, even cards of animals before the one that blows it.** Recommended:
   keep (one rule, shown on the review). If rejected: only the cards after it.
4. **Ten ranks and their RUMBLE! powers** (table above). Recommended: play it and tune at the feel gate.
5. **The meter falls:** a Miss press 7% of the meter, a hit let through 12% (a Good dodge half). Recommended: keep. If
   rejected: no losses (the meter only rises, as before).
6. **It fills slower past S** (each gain times S / the meter). Recommended: keep, so ZZZ is earned.
7. **New gains:** cards 10/16/22, combo 6, KO 2, Great press +1. Recommended: as drafted.
8. **RUMBLE! for clean play:** a sloppy player rarely reaches S (see the hypothesis). Recommended: accept. If rejected:
   the lower losses (5%, 9%).
9. **An item's 0.5 s beat** before its animal's move. Recommended: keep.
10. **Spacing by size, and the zoom by the field of view:** big animals and the boss take more room, 6 studs between
    neighbours; the Legion's second file stands half a lane over; the camera widens to FOV 48 instead of moving back.
    Recommended: keep; the lead re-frames HOME_BACK/HOME_DROP in Studio. If rejected: a fixed spacing, or the camera
    moved back with the watchtower and the banner hidden while Rumble is open.

## Consequences

- STATION-261, rules and server: `src/shared/RumbleRules.luau` and `tests/RumbleRules.spec.luau` (order, the act's
  shape, the ranks, gains, slower fill and losses; the plan string refuses `i`), `src/stations/Rumble.luau` (the item's
  beat and health, slots spaced by the models' widths, models streamed whole, the player's character further off),
  this record, decisions 0161 and 0163's "Changed by" notes, `src/stations/CLAUDE.md` and
  `docs/checkpoints/STATION-RUMBLE.md`.
- STATION-262, the score meter: `src/stations-client/RumbleMeter.luau` (the tube, ten ranks' colours and fires, rises,
  rank-ups and losses), `src/stations-client/RumbleFx.luau` (the tall flames and bolts) and
  `src/stations-client/RumbleQte.luau` (the presses' stage clear of it).
- STATION-263, the menu pieces and art: `src/stations-client/RumbleArt.luau` (new: every ForgeGUI picture over a plain
  fallback), `src/stations-client/RumbleMenu.luau` (chips, target plaque, card fan, step bar, GO coin),
  `src/stations-client/RumblePlan.luau` (YOUR TEAM'S PLAN in team order; the ENEMY TEAM board gone),
  `src/stations-client/RumbleCards.luau`, the ten `assets/stations/icons/rumble_*.png` and `docs/assets/register.md`.
- STATION-264, HudRumble: `src/stations-client/HudRumble.luau` (the menu flow with no "who" step, acts appended in team
  order with items on the act, Back across animals, FOV 48, the target picker's `aim` waiting for its model,
  `TAKES.item`, the meter's new calls).
- Decision 0163's ranks and meter numbers and decision 0161's "an item takes the animal's turn" are changed by this one.
