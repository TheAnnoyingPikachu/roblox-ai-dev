# 0163: Rumble Turns' score meter (S, SSS, Z, ZZZ), move cards, and the play-by-play look

Date: 2026-12-06. Status: proposed (built for SHANNON's checkpoint; every number is a draft). Tasks: STATION-256 to
STATION-260.

Changed by 0164: ten ranks, the meter's numbers (it can fall), the act's shape.

## Context

SHANNON (2026-12-06), after the ForgeGUI play-by-play concepts of the battle menu: "ok caan you implement all of that
stuff into the game, but redo the score meter, it should change looks as you break through the supposed highest score
thing, so the meter should be full and all flaming and glowing purple when you hit S and then when you reach enough
score it should like shatter and reveal the SSS and then again for the Z and the same goes for the ZZZ".

"All of that stuff" is the concepts' battle menu, YOUR CARDS in place of Swap, move cards, the Forge look of the
presses, power-attack films over the attacking animal, and the known issues of STATION-255. "The supposed highest score
thing" is S, the old full meter.

## Facts (the code at 13887837)

- `fill` capped the Rumble meter at `FULL` (100): nothing past full counted.
- `RumbleRules.letter` (a level's press grade) tops out at S. It is a separate thing from the meter and is unchanged.
- Foes have no defence and no guard: `Foe` has no `def`, and `strike()` takes nothing off. A card that ignores guard
  would do nothing.
- There are no elements: `coat` is a stat buff. A card that changes your element has nothing to change.
- A softlock: when the hand held the whole deck, `onward` made an empty offer, `pick` refused 0 ids, and the won panel
  could only Leave. The router already accepted "" for `rumble_pick`.
- The plan string carries any card id in its `c<id>` field (`decode` reads multi-digit ids).

## Decision

**The score meter** (`RumbleRules.TOP`, `RANKS`, `rank`):

| rank | at the meter | RUMBLE! (x the old RUMBLE!) |
|---|---|---|
| D, C, B, A | 0, 25, 50, 75 | not ready |
| S | 100 (`FULL`, full) | x1 |
| SSS | 150 | x1.6 |
| Z | 200 | x2.2 |
| ZZZ | 300 (`TOP`, the cap) | x3, and the standing Titan joins with its ★★★ (as in a combo of three) |

- The meter fills from the same sources by the same amounts (cards 15/25/35, Perfect 2, combo 10 a card, KO 4, Perfect
  dodge 3), now up to `TOP`.
- RUMBLE! still needs S and spends the whole meter. It empties the meter before its own sweep, so its own KOs refill
  it 4 each (kept on purpose, pinned by a test).
- The meter is kept from level to level and empties when the stage is cleared or lost, as before.
- Every event the server sends carries `meter`, the meter once the event was done, so the client moves the meter at
  the moment the event lands instead of after the play-by-play.

**Move cards** (`MOVE_CARDS`, `MOVE_DECK`, `DRAIN_SHARE`, `cost`, `fits`, `reach`):

| card | cost | extra presses | what it does |
|---|---|---|---|
| Sweep | 2 | 1 | the move hits every enemy (at `ALL_SHARE`, as an all-foe move does) |
| Double | 2 | 2 | the move hits twice; a felled target passes the second blow to the nearest foe |
| Drain | 1 | 1 | the team heals by half the damage dealt, shared over the standing animals, up to full |

- A move card is a card of suit "move" with `stars = 1` (so it sells for 1 and every lookup by stars still works).
  One of each joins the deck (ids 13-15, a deck of 15) and comes through hands and offers like any card.
- It rides in the act's one card slot, in place of a power card. It needs a move that hits (not Guard, an item or
  Mend); Sweep does not go on a move that already hits every foe; the Titan carries none.
- Its extra presses are the class's own press, added to the move. They add chain and effort, not damage: the move's
  pay is averaged over all its presses. It makes no power segment and no combo.
- Not built: Pierce (foes have no guard) and Swap Coat (there are no elements). Both wait for those systems.

**The contract** (rule 8): the plan string, the grades, the router's arguments and `TAKES` (the server's time for
each event) are unchanged. The server's message only gains fields:

| where | new field |
|---|---|
| every event | `meter` |
| `rumble` event | `rank` (the rank spent), `titan` (the Titan's slot when it joined) |
| `move` event | `card` (the move card), `again` (Double's second hits), `drain` (`{ unit, amount }` heals) |
| a card | `move` (a move card's kind) |

- `pick` takes no ids when the offer is empty, and the won panel's Next level then sends "". With an offer it still
  wants one or two.
- The server plays Double's second swing and Drain's heals inside the move's old 0.7 s, and the Titan's ZZZ spell
  inside RUMBLE!'s old 1.8 s.

**The look** (STATION-257 to 260): the meter shows its rank with flames, glow and a shatter at each step past S; the
menu, cards, presses and panels take the play-by-play concepts' cream sand-and-ink look. That is a deviation from
0114's dark glass for the Rumble Turns screen only; wave fights stay glass. Gold still means "press this now". Back
goes one step back instead of dropping the animal being planned.

## Assumptions (draft numbers, change any at the checkpoint)

- The rank thresholds 25/50/75/100/150/200/300 and the powers x1, x1.6, x2.2, x3 plus the Titan.
- Spending the whole meter, rather than dropping one rank a RUMBLE!.
- Move-card costs 2/2/1, extra presses 1/2/1, `DRAIN_SHARE` 0.5, one of each in the deck.

## Hypothesis (a scratch simulation, not in the repo)

A Lune script ran 300 seeded stage attempts a setting with the test team (Lion, Rhino, Flamingo, Elephant Titan; War
Horn and Acacia Pods). The bot plans every animal's heaviest move on the weakest foe (Mend when a teammate is under
40%, Pods under 30%), puts on the biggest card that will fire and that it can pay for, then a move card, and picks
the two biggest cards after each level. Presses other than Perfect split Great 2 : Good 2 : Miss 1.

| presser | rules and RUMBLE! | stages cleared | turns a stage | RUMBLE!s a stage |
|---|---|---|---|---|
| 85% Perfect | old (13887837), at full | 100% | 33.3 | 14.4 |
| 85% Perfect | new, at S, with move cards | 100% | 34.5 | 14.0 |
| 85% Perfect | new, at S, no move cards | 100% | 33.5 | 14.4 |
| 85% Perfect | new, banked to ZZZ | 100% | 38.4 | 5.6 (all ZZZ) |
| 50% Perfect | old, at full | 100% | 38.3 | 12.4 |
| 50% Perfect | new, at S, with move cards | 100% | 39.7 | 11.8 |
| 30% Perfect | old, at full | 100% | 43.3 | 10.6 |
| 30% Perfect | new, at S, with move cards | 99% | 45.5 | 10.0 |

Turns from the stage's start to each rank when the meter is never spent (median, p90 in brackets):

| presser | S | SSS | Z | ZZZ |
|---|---|---|---|---|
| 85% Perfect | 2 (3) | 3 (4) | 4 (4) | 6 (6) |
| 50% Perfect | 3 (3) | 4 (5) | 5 (6) | 8 (9) |
| 30% Perfect | 3 (4) | 5 (6) | 7 (8) | 10 (12) |

What this suggests (to be checked in play):

- A good presser who banks sees a shatter about every turn and reaches ZZZ in the first two levels. That may be too
  soon for the moment to feel earned. Two knobs if so: raise the top ranks (for example SSS 200, Z 300, ZZZ 500), or
  let only cards and KOs fill past S.
- Banking costs tempo with this bot: about 4 more turns a stage than spending at S, because a ZZZ RUMBLE! overkills
  foes sized for 3 to 4 team hits. Banking is for the spectacle and for big waves and bosses, not the default.
- Move cards as the bot plays them (only when no power card fits, and picked over ★ power cards) make the stage about
  1 turn longer: they are weaker than power cards per card slot. That fits their low cost but is worth watching.
- This bot clears nearly every stage even at 30% Perfect, which does not match 0161's run simulation (85% clears
  every stage, 70% about a third past the boss). That bot is not in the repo; this one always plays the heaviest moves
  and fires a card most turns. The stage may be easier than 0161 assumed, so it needs a check at the feel gate.

## Questions for SHANNON (the checkpoint)

1. **Ladder:** D C B A, then S, SSS, Z and ZZZ as you named them; no SS or ZZ, though the concept bar shows ZZ.
   Recommended: keep. If you want them, SS at 125 and ZZ at 250 add two shatters.
2. **Numbers:** S 100, SSS 150, Z 200, ZZZ 300; RUMBLE! x1, x1.6, x2.2, then x3 plus the Titan's ★★★. Recommended: play
   it and tune at the feel gate (see the hypothesis: ZZZ may come too soon).
3. **RUMBLE! spends the whole meter** (its own KOs refill a little). Recommended: keep, so the choice is spend now or
   bank. If rejected: a RUMBLE! drops one rank.
4. **The meter is kept across levels and empties at the stage's end or on a loss.** Recommended: keep.
5. **Two letters:** the won panel's press grade ("Presses: A") and the meter's rank. Recommended: keep both. If
   rejected: the panel shows the meter's best rank that level.
6. **ZZZ:** an UNLEASH / LATER screen at the next plan, with the camera on the Titan. Recommended: keep.
7. **Move cards:** Sweep, Double and Drain are built. Pierce needs foes that guard; Swap Coat and the target picker's
   "Weakness" need an element system. Recommended: tell us whether you want elements at all before anyone designs them.
8. **One card per animal:** a move card takes the power card's place. Recommended: keep (no remote change). If rejected:
   a second slot, which changes the remote contract.
9. **Move-card numbers:** cost 2/2/1, extra presses 1/2/1, Drain heals 50% shared over the team, one of each in the
   deck, the Titan carries none. Recommended: as drafted.
10. **Card art** is the 3D portrait of the team's animal of that class, with its film's title (SUNFALL). Recommended:
    keep for now. Painted card art (ForgeGUI) would need image uploads to Roblox, which wait for your go.
11. **Card size shows its chain** (★ small, ★★★ big, move cards smallest). Recommended: keep.
12. **Pokemon flow:** who, then MOVES / ITEMS / YOUR CARDS / GUARD, then pick. A card can go on first through YOUR
    CARDS, and after the move you are asked only if a card fits. Recommended: keep.
13. **Back goes one step back,** and Back on the review reopens the last animal (STATION-255's open question).
    Recommended: yes.
14. **Selling** is through YOUR CARDS, then SELL A CARD, so keys and a pad can reach it. Recommended: yes.
15. **Cream panels in Rumble Turns** instead of 0114's dark glass; wave fights stay glass. Recommended: yes, for Rumble
    Turns only.
16. **The camera cuts to each animal's side shot while it presses** (the CHAIN x7 concept). Recommended: yes.
17. **★ and ★★ films play over the hidden animal from a side shot, with no blur;** ★★★ stays full screen. Recommended:
    try it. If rejected: keep the blur, or pin only the wide shots.
18. **BLOCK!** is a red ring with a shield on the old 1.1 s timing; Defence's Stop wears the HOLD bar but is still one
    press. Recommended: keep; a real Hold comes with new press kinds.
19. **Please try a real gamepad and a phone.** Studio stood in with `UiInput`/`UiSize`; the pad buttons now show on
    touch only.
20. **For your information:** a softlock is fixed. If the hand held every card, the won panel could not go on.

## Consequences

- `src/shared/RumbleRules.luau` and `tests/RumbleRules.spec.luau` (STATION-256): the ranks, the meter on every event,
  move cards, `reach` for the review, the empty-offer pick.
- `src/stations/Rumble.luau` (STATION-256): the Titan's spell in a ZZZ RUMBLE!, Double's second swing, Drain's heals.
- `src/stations-client/HudRumble.luau` and the new `Rumble*` client modules (STATION-256 to 260): the look above.
- Decision 0161's meter is changed by this one.
